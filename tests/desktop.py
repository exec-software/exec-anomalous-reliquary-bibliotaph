# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

"""After building, run only on a disposable Xvfb display.

xvfb-run -a sh -c 'BIBLIOTAPH_TEST_DISPLAY="$DISPLAY" python3 tests/desktop.py'
"""

from contextlib import contextmanager
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[1]


def check_display():
    display = os.environ.get("BIBLIOTAPH_TEST_DISPLAY", "")
    local = re.fullmatch(r":([0-9]+)(?:\.0)?", display)
    if not local or display != os.environ.get("DISPLAY"):
        raise SystemExit("Set BIBLIOTAPH_TEST_DISPLAY to the private Xvfb DISPLAY.\n" + __doc__)
    try:
        pid = int(Path(f"/tmp/.X{local[1]}-lock").read_text())
        server = Path(f"/proc/{pid}/comm").read_text().strip()
    except (OSError, ValueError):
        server = ""
    if server != "Xvfb":
        raise SystemExit(f"Refusing to send keys. Could not confirm Xvfb on {display}.")


def xdo(*args):
    return subprocess.check_output(["xdotool", *args], text=True, timeout=6).strip()


def key(chord):
    xdo("key", "--clearmodifiers", chord)


def type_text(text):
    xdo("type", "--delay", "35", "--clearmodifiers", text)


def require_open(app, seconds):
    try:
        code = app.wait(timeout=seconds)
    except subprocess.TimeoutExpired:
        return
    raise AssertionError(f"Bibliotaph closed unexpectedly with status {code}")


def require_closed(app):
    code = app.wait(timeout=10)
    if code != 0:
        raise AssertionError(f"Bibliotaph exited with status {code}")


def click_body(window, fraction):
    geometry = dict(row.split("=", 1) for row in xdo("getwindowgeometry", "--shell", window).splitlines())
    xdo("mousemove", "--window", window, str(round(int(geometry["WIDTH"]) * fraction)),
        str(int(geometry["HEIGHT"]) // 2), "click", "1")


def save_and_check(app, path, expected):
    key("ctrl+s")
    deadline = time.monotonic() + 10
    while path.read_bytes() != expected:
        if time.monotonic() >= deadline:
            raise AssertionError(f"Save of {path.name} produced {path.read_bytes()!r}, expected {expected!r}")
        require_open(app, 0.1)
    require_open(app, 0.3)


@contextmanager
def editor(path, *others, reading=False, plugin_dir=None):
    env = dict(os.environ, GDK_BACKEND="x11", GDK_SCALE="1", GSK_RENDERER="cairo",
               GTK_A11Y="none", GSETTINGS_BACKEND="memory", HOME=str(path.parent),
               XDG_CACHE_HOME=str(path.parent / "cache"), XDG_CONFIG_HOME=str(path.parent / "config"),
               XDG_DATA_HOME=str(path.parent / "data"), XDG_STATE_HOME=str(path.parent / "state"))
    for name in ("WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "BIBLIOTAPH_MODEL", "BIBLIOTAPH_PLUGIN_DIR"):
        env.pop(name, None)
    if plugin_dir is not None:
        env["BIBLIOTAPH_PLUGIN_DIR"] = str(plugin_dir)
    args = [ROOT / "bibliotaph", "--read" if reading else "--", path, *others]
    app = subprocess.Popen(args, cwd=ROOT, env=env)
    try:
        window = subprocess.check_output(
            ["xdotool", "search", "--sync", "--onlyvisible", "--all",
             "--pid", str(app.pid), "--name", "Bibliotaph"], timeout=20, text=True,
        ).splitlines()[0]
        xdo("windowfocus", "--sync", window)
        # GTK maps the window before WebKit loads the local editor controls.
        require_open(app, 2)
        click_body(window, 0.5)
        key("ctrl+End")
        yield app, window
    finally:
        if app.poll() is None:
            app.terminate()
            try:
                app.wait(timeout=4)
            except subprocess.TimeoutExpired:
                app.kill()
                app.wait()


def exercise(path):
    original = "# Café\nSee [[Field notes]].\n".encode()
    path.write_bytes(original)
    with editor(path) as (app, _):
        type_text("first edit")
        key("ctrl+q")
        require_open(app, 0.6)
        # If the dialog never took focus, these characters would reach disk.
        type_text("unexpected")
        key("Escape")
        require_open(app, 0.3)
        save_and_check(app, path, original + b"first edit")
        key("ctrl+q")
        require_closed(app)

    with editor(path) as (app, _):
        type_text(" pending")
        external = b"Revised outside Bibliotaph.\n"
        path.write_bytes(external)
        key("ctrl+s")
        require_open(app, 1)
        if path.read_bytes() != external:
            raise AssertionError("Save overwrote the external change")
        key("ctrl+q")
        require_open(app, 0.6)
        # The conflict must leave the buffer dirty. Keep editing has focus.
        key("Tab")
        key("Return")
        require_closed(app)
        if path.read_bytes() != external:
            raise AssertionError("Discard overwrote the external change")


def notebook(folder):
    first, second = folder / "Field notes.md", folder / "Signal.md"
    left = b"# Field notes\nSee [[Signal]].\n"
    right = b"# Signal\nBack to [[Field notes]].\n"
    first.write_bytes(left)
    second.write_bytes(right)
    with editor(first, second, reading=True) as (app, window):
        type_text("ignored in reading view")
        key("ctrl+e")
        key("ctrl+End")
        type_text("before")
        key("ctrl+shift+f")
        require_open(app, 0.3)
        # Stage should cover the second page. Hit the same point again after
        # Escape to prove that the second page can receive input independently.
        click_body(window, 0.8)
        key("ctrl+End")
        type_text(" on stage")
        key("Escape")
        require_open(app, 0.3)
        click_body(window, 0.8)
        key("ctrl+e")
        key("ctrl+End")
        type_text("second page")
        save_and_check(app, second, right + b"second page")
        if first.read_bytes() != left:
            raise AssertionError("Saving the second page also changed the first")
        key("alt+Left")
        key("ctrl+End")
        type_text(" after")
        save_and_check(app, first, left + b"before on stage after")
        key("ctrl+q")
        require_closed(app)
        if second.read_bytes() != right + b"second page":
            raise AssertionError("Returning to the first page changed the second")


def plugin_reload(folder):
    plugins = folder / "commands"
    plugins.mkdir()
    command = plugins / "quote.nildata"
    seed = (ROOT / "plugins" / command.name).read_text(encoding="utf-8")
    command.write_text(seed, encoding="utf-8")
    path = folder / "Reload.md"
    initial = "# Changes · Café\n".encode()
    path.write_bytes(initial)

    with editor(path, plugin_dir=plugins) as (app, _):
        def run_first():
            key("ctrl+shift+p")
            require_open(app, 0.2)
            key("Return")
            require_open(app, 0.2)

        def update(source):
            command.write_text(source, encoding="utf-8")
            # The host polls the directory every 1.2 seconds.
            require_open(app, 1.8)

        type_text("original")
        key("shift+Home")
        run_first()
        key("ctrl+End")
        key("Return")
        update(seed.replace('before is "> "', 'before is "reloaded: "'))
        run_first()
        type_text("changed")
        key("Return")
        # An interrupted rewrite must retain the last valid command.
        update("nildata 1\nobject\n")
        run_first()
        type_text("retained")
        key("Return")
        update(seed.replace('before is "> "', 'before is "restored: "'))
        run_first()
        type_text("recovered")
        key("Return")
        command.unlink()
        require_open(app, 1.8)
        run_first()
        key("Escape")
        require_open(app, 0.2)
        type_text("removed")
        if path.read_bytes() != initial:
            raise AssertionError("Reloading a command wrote the unsaved buffer")
        expected = initial + b"> original\nreloaded: changed\nreloaded: retained\nrestored: recovered\nremoved"
        save_and_check(app, path, expected)
        key("ctrl+q")
        require_closed(app)


def connected_views(folder):
    notebook = folder / "Desk"
    notebook.mkdir()
    first = notebook / "Alpha.md"
    second = notebook / "Beta.md"
    third = notebook / "Gamma.md"
    first.write_bytes(b"# Alpha\n\n- [ ] Review\n\nSee [[Beta]].\n")
    second.write_bytes(b"# Beta\n\nOne quartz phrase.\n\nSee [[Alpha|first]].\n")
    third.write_bytes(b"# Gamma\n\nThe unopened chrysalis.\n")
    with editor(notebook, first) as (app, _):
        def select(shortcut, query):
            key(shortcut)
            require_open(app, 0.25)
            type_text(query)
            key("Return")
            require_open(app, 0.6)

        key("ctrl+e")
        key("Tab")
        key("space")
        key("ctrl+z")
        key("ctrl+shift+z")
        key("ctrl+e")
        key("ctrl+End")
        type_text("unsaved scratch")
        # Neuron can open another page without losing the original draft.
        key("ctrl+g")
        require_open(app, 0.6)
        select("ctrl+l", "Beta")
        key("ctrl+End")
        type_text("visited")
        save_and_check(app, second, b"# Beta\n\nOne quartz phrase.\n\nSee [[Alpha|first]].\nvisited")
        # The search result opens at exactly the matching span on a closed page.
        select("ctrl+k", "chrysalis")
        type_text("butterfly")
        save_and_check(app, third, b"# Gamma\n\nThe unopened butterfly.\n")
        select("ctrl+p", "Beta")
        # Backlinks lead to the matching source line in the live Alpha page.
        key("ctrl+shift+k")
        require_open(app, 0.5)
        key("Return")
        require_open(app, 0.4)
        key("ctrl+alt+p")
        require_open(app, 0.3)
        type_text("Proof. ")
        select("ctrl+k", "scratch")
        type_text("notes")
        save_and_check(app, first, b"# Alpha\n\n- [x] Review\n\nProof. See [[Beta]].\nunsaved notes")
        key("ctrl+q")
        require_closed(app)


def folder_picker(folder):
    original = folder / "Elsewhere" / "Start.md"
    original.parent.mkdir()
    untouched = b"# Starting page\n"
    original.write_bytes(untouched)
    notebook = folder / "Notebook with spaces"
    notebook.mkdir()
    selected = notebook / "Almanac.md"
    before = b"# Almanac\n"
    selected.write_bytes(before)
    # GTK completes an unambiguous path all the way to its only file.
    sibling = notebook / "Weather.md"
    sibling.write_bytes(untouched)

    with editor(original) as (app, window):
        def wait_for_picker(visible):
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                try:
                    found = xdo("search", "--onlyvisible", "--all", "--pid", str(app.pid),
                                "--name", "^Open notebook folder$")
                except subprocess.CalledProcessError as error:
                    if error.returncode != 1:
                        raise
                    found = ""
                if bool(found) == visible:
                    if visible and not found.isdecimal():
                        raise AssertionError("Expected exactly one notebook picker")
                    xdo("windowfocus", "--sync", found if visible else window)
                    require_open(app, 0.3)
                    return
                require_open(app, 0.1)
            raise AssertionError(f"Notebook folder picker did not {'appear' if visible else 'close'}")

        key("ctrl+shift+o")
        wait_for_picker(True)
        key("Escape")
        wait_for_picker(False)
        key("ctrl+shift+o")
        wait_for_picker(True)
        # A single paste avoids racing GTK's filename completion on spaces.
        subprocess.run(["xsel", "--clipboard", "--input"], input=str(notebook), text=True,
                       check=True, timeout=5)
        xdo("key", "--clearmodifiers", "--delay", "100", "ctrl+l", "ctrl+a", "ctrl+v")
        require_open(app, 0.5)
        key("Return")
        wait_for_picker(False)
        key("ctrl+p")
        require_open(app, 0.25)
        type_text("almanac")
        key("Return")
        require_open(app, 0.6)
        key("ctrl+End")
        type_text("from chosen folder")
        save_and_check(app, selected, before + b"from chosen folder")
        key("ctrl+q")
        require_closed(app)
        if original.read_bytes() != untouched or sibling.read_bytes() != untouched:
            raise AssertionError("Notebook selection or save changed an unrelated page")


if __name__ == "__main__":
    check_display()
    with tempfile.TemporaryDirectory(prefix="bibliotaph-") as temporary:
        exercise(Path(temporary) / "Sample note.md")
        notebook(Path(temporary))
        plugin_reload(Path(temporary))
        connected_views(Path(temporary))
        folder_picker(Path(temporary))
    print("Desktop save, quit, conflict, Stage, plugins, tasks, Neuron, search, backlinks, Proof and folder checks passed")
