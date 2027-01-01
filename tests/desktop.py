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
def editor(path, *others, reading=False):
    env = dict(os.environ, GDK_BACKEND="x11", GDK_SCALE="1", GSK_RENDERER="cairo",
               GTK_A11Y="none", GSETTINGS_BACKEND="memory", HOME=str(path.parent),
               XDG_CACHE_HOME=str(path.parent / "cache"), XDG_CONFIG_HOME=str(path.parent / "config"),
               XDG_DATA_HOME=str(path.parent / "data"), XDG_STATE_HOME=str(path.parent / "state"))
    for name in ("WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "BIBLIOTAPH_MODEL"):
        env.pop(name, None)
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


if __name__ == "__main__":
    check_display()
    with tempfile.TemporaryDirectory(prefix="bibliotaph-") as temporary:
        exercise(Path(temporary) / "Sample note.md")
        notebook(Path(temporary))
    print("Desktop save, quit, conflict, reading view and Stage checks passed")
