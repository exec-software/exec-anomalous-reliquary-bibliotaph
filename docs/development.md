# Building and using Bibliotaph

## Linux requirements

The tested host is x86-64 Linux. Install Bash, Git, CMake, a C++17
compiler, pkg-config, jq, Python 3.12 and development headers for GTK4
and WebKitGTK 6.0 (2.44 or later). For example, the GTK packages on
Ubuntu 24.04 are `libgtk-4-dev` and `libwebkitgtk-6.0-dev`.

Use an LLVM-enabled build for the paired tests. Point `NIL_SDK` at an
absolute directory containing the NIL executables,
`nilstd/` and `hive.zip`. Keep the variable set for both builds and
launches. The default is `.execute/djinn-runtime/nil-sdk` in this checkout.

### Building the SDK

Install the [NIL build prerequisites](https://github.com/exec-software/exec-nilf/blob/3fed55949064c092379cf12772c86057e7795b4c/docs/getting-started/index.md).
From a separate directory, build a pinned development SDK.

```sh
git clone https://github.com/exec-software/exec-nilf.git
cd exec-nilf
git checkout --detach 3fed55949064c092379cf12772c86057e7795b4c
git submodule update --init --recursive
NIL_ENABLE_LLVM=ON NIL_RUN_TESTS=OFF ./scripts/build-sdk.sh
export NIL_SDK="$PWD/sdk"
```

## Build the editor

From the Bibliotaph checkout, prepare the included Execute Starter Kit
and build the WebView provider. The optional Git hook can be installed
by adding `--install-hook` to the setup command.

```sh
sh setup.sh --name bibliotaph --without-forge
./bibliotaph deps
./djinn check --project "$PWD"
./djinn build --project "$PWD"
./bibliotaph demo
```

The [dependency script](../scripts/dependencies.sh) checks out exact
commits under `.execute/djinn-void/deps`. One
[Dimension checkout](https://github.com/exec-software/exec-anomalous-dimension/tree/c71dfe2e0b695f1797ee22eb0d98ba2343f75130)
supplies the editor, native folder picker, hosted HTML, application
manifest and wiring APIs. If you built the earlier preview, update
the SDK and rerun `./bibliotaph deps` before rebuilding. The new
revision gets its own directory. Older checkouts remain untouched.
The first run needs GitHub access. Subsequent builds use those local
sources. `./bibliotaph build` calls the same project build script directly.

The Linux window uses GTK4 and one local WebKitGTK document mounted
through Dimension. It requires no application server. No notes or models
are bundled into the editor.

## Open files and notebooks

```sh
./bibliotaph
./bibliotaph -- examples/interval.ny
./bibliotaph --read examples "examples/Field notes.md" examples/Signal.md
./bibliotaph check code/outline.matrix
```

A directory in the first position supplies the notebook. Remaining paths
open as pages. A missing text file starts as a draft and is created on
its first save. Use `--` before filenames that match launcher commands.
With `--read`, Markdown opens in reading view. Without it, you start in
the editor.

Click the notebook name or press **Ctrl+Shift+O** and select a folder
in the native dialog. Empty notebooks are welcome. Press **Esc** to
keep the previous notebook. To browse the current file’s folder, press
Refresh before opening a notebook.
Afterwards, Refresh scans the chosen notebook again. Selecting a section
filters the page list without closing anything. **On desk** always lists
the open pages. The dots in **All pages** mark the ones already open.

Write `[[Signal#Timing|the timing notes]]` to link to a heading in a
sibling Markdown file. Follow the link in reading view or use the Links
list. The sidebar shows open backlinks. The magnifier beside Backlinks
also scans the selected notebook for unopened siblings. Double-click a
paragraph to edit its source. In reading view, select a task checkbox
to change its Markdown marker. Undo and redo use the active editor.

## Views and search

**Write** keeps the free desktop. **Proof** connects the active text
draft to a read-only Markdown preview. **Neuron** connects the note's
wiki links to a map that includes unopened Markdown pages. The two
companion cards use the same editor as Write. Drag their divider or
focus it and use the arrow keys. Disconnect with the link button, then
reconnect to use the latest data. The expand button fills the workspace
with the companion. Escape restores the pair.

In Neuron, click a circle to open its note, drag it to pin its position,
drag empty space to pan and scroll to zoom. Fit frames all visible notes.
Nearby filters to direct neighbors. Type part of a name in the graph
filter and press Enter to open the first match. Use Refresh to reread
links after outside changes. Only supported sibling links appear. The
graph coalesces reciprocal edges, skips self-links and displays up to
1,600 connections. An incomplete index is labeled Partial.

Quick open searches names without reading contents. Notebook text
search reads closed files on demand, uses the current text of open
pages, folds ASCII letter case and matches other UTF-8 bytes exactly.
Each search accepts a single line up to 128 bytes. It shows up to three
matching lines per file and 80 results overall. Choose a result to
select the first match on that line. The graph and backlinks use the
same Markdown index as the outline.

Run `./bibliotaph register` to add the built checkout to the current
user's application menu and **Open With** for text and Markdown. Existing
defaults stay in place. Run `./bibliotaph unregister` before moving the
checkout.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| New page, open file, open notebook | Ctrl+N, Ctrl+O, Ctrl+Shift+O |
| Save, save under a new name | Ctrl+S, Ctrl+Shift+S |
| Read or edit Markdown | Ctrl+E |
| Open a page by name, search notebook text | Ctrl+P, Ctrl+K |
| Find backlinks, including closed notes | Ctrl+Shift+K |
| Show Neuron, find a node | Ctrl+G, Ctrl+L |
| Show Proof | Ctrl+Alt+P |
| Run or manage [command plugins](plugins.md) | Ctrl+Shift+P |
| Back, forward | Alt+Left, Alt+Right |
| Show or hide the sidebar | Ctrl+B |
| Stage the active page, return to the desk | Ctrl+Shift+F, Esc |
| Move or resize a focused title bar | Arrow keys, Shift+Arrow keys |
| Find literal text | Ctrl+F, then Enter or Shift+Enter |
| Next or previous match | F3 or Shift+F3 |
| Check saved NIL source | Ctrl+Shift+B |
| Explain selected text | Ctrl+Shift+E |
| Close page, quit | Ctrl+W, Ctrl+Q |

Escape dismisses a search or result pane before leaving Stage. Click
**Arrange** to tile the open pages again. Page positions last for the
current session.

## File safety and current limits

- Open up to 32 files. Use NUL-free UTF-8 up to 128 KiB. The Hivemind
  inspector accepts up to 1 MiB. Outline and link indexing cover files
  up to 16 KiB and show at most 128 entries. Proof accepts 64 KiB.
- The notebook lists metadata for up to 256 pages in the root and 16
  direct subfolders. Allow at most 512 entries in the root and
  256 per section. Hidden items, symbolic links and deeper folders are skipped.
- Save compares the on-disk version with the last confirmed baseline.
  If a file changed, use Save As with a fresh name. Keep parent folders
  stable during creation. A writer that ignores the cooperative lock can
  still race a save. Hard-linked text files are unsupported.
- LF and CRLF are preserved. Use Save As to convert mixed or bare CR
  endings to a separate LF copy. Unsaved text has no crash recovery.

## Local explanations

Start a trusted local Beholdd server. Set `BIBLIOTAPH_MODEL` to an installed
model ID and optionally change the loopback port with `BIBLIOTAPH_PORT`
(default `6768`). The Atoma action sends up to 8 KiB of explicitly selected
text, the model ID and a fixed instruction. Dismiss the pane to cancel a
pending request. [Request format and privacy](adr/0023-selection-assistant.md).

## Verification

```sh
./bibliotaph test
BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test
./djinn package --project "$PWD"
```

The first command builds and runs the manifest, notebook, document,
language, plugin, wiring, binary inspector and synthetic Beholdd checks.
It compares routing and save decisions on the VM and native Linux, then
builds the freestanding guest object. It needs no model weights.
The second adds a disposable Xvfb desktop and requires `xvfb-run`,
`xauth`, `xdotool` and `xsel`. It exercises folder selection, save
conflicts, dirty quit, reading view, Stage, independent saves, plugin
hot replacement and navigation through Neuron, search and Proof. With a prepared OS tree
and `ANOMALOUS_ROOT`, add `BIBLIOTAPH_GUEST_TEST=1` to boot the console
task under QEMU and compare its output. See [both targets](targets.md).

The Djinn package is a
source archive. The Git checkout includes the starter tools. In an
unpacked source archive, use the `./bibliotaph deps`, `./bibliotaph build`
and `./bibliotaph test` commands directly.

## Architecture

- [Linux host and Dimension documents](adr/0021-linux-editor.md)
- [Matrix outline and links](adr/0022-outline-and-links.md)
- [Ny and Hivemind selection requests](adr/0023-selection-assistant.md)
- [Compiler checks and Hivemind inspection](adr/0024-compiler-diagnostics.md)
- [Free desktop and notebook sections](adr/0025-notebook-desktop.md)
- [Views, link graph and notebook search](adr/0026-linked-views.md)
- [Hot replacement of command plugins](adr/0027-plugin-reload.md)
- [Paired Linux and Anomalous targets](adr/0028-paired-targets.md)
- [Native notebook selection](adr/0029-notebook-picker.md)
