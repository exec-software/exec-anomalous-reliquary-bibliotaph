# Bibliotaph

Bibliotaph is a text editor and linked notebook for
[Anomalous](https://github.com/exec-software/exec-anomalous). Open a single
file for a quick edit, or spread notes, reference material and source code
across one desktop. Your notes are ordinary Markdown files. A folder is a
notebook and its subfolders are sections.

![Bibliotaph on Linux with a field notebook, a linked timing note and a Ny program side by side](docs/notes.png)

**Pre-alpha · v1-rc.1.** The [Linux preview](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/tree/codex/linux-editor)
is available on the `codex/linux-editor` branch for review. It runs in the
[NIL Framework](https://github.com/exec-software/exec-nilf) VM. Bibliotaph
is being built as the primary editor for Anomalous and an IDE for NIL
languages. The Anomalous guest, Windows and macOS ports are planned.

## Try the notebook

Use Linux with a [NIL SDK and the GTK4 and WebKitGTK build dependencies](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/blob/codex/linux-editor/docs/development.md#linux-requirements).
The first build fetches pinned sources for the
[Dimension App Kit](https://github.com/exec-software/exec-anomalous-dimension),
NIL Web and NIL WebView.

```sh
git clone --branch codex/linux-editor https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph.git
cd exec-anomalous-reliquary-bibliotaph
export NIL_SDK=/absolute/path/to/sdk
./bibliotaph deps
./bibliotaph build
./bibliotaph demo
```

The demo opens [three real files](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/tree/codex/linux-editor/examples). Choose **the timing notes** in
*Field notes* to follow the link to *Signal*. Click **Field notes.md** under
**Backlinks** to return. Press **Ctrl+E** to switch between the formatted
note and its Markdown. Use **Save As** to keep your own copy.

Bibliotaph starts in [Lambda’s dark theme](https://github.com/exec-software/exec-antimatter/tree/master/lambda/docs)
with the free desktop used by Reactor. Drag a page by its title, resize it
from the lower right or roll it up. Double-click its title to bring it to
**Stage**. Press **Esc** to return to the same arrangement. The half-circle
button switches to the light theme.

Run `./bibliotaph` for a blank page, `./bibliotaph -- notes.md` to edit a
file or `./bibliotaph --read examples` to browse the sample notebook.

## Work with NIL source

Choose **interval.ny** in the demo and press **Ctrl+Shift+B**. Bibliotaph
checks the saved program with the NIL compiler without running it. Pick a
function in **Symbols** to go to its definition. The same check works from
a terminal with `./bibliotaph check examples/interval.ny`.

![A Ny program on Stage with the Symbols list and the NIL compiler result](docs/ny.png)

Ny and Matrix have editable source, syntax highlighting and symbol
navigation. Hivemind binary source opens in a read-only inspector. Ny
manages the editor, Matrix builds the outline and a Hivemind graph
prepares requests for the assistant.

## Ask Atoma

Select a passage and choose **Atoma** for a read-only explanation through
a local [Beholdd](https://github.com/exec-software/exec-beholdd) server.
Set `BIBLIOTAPH_MODEL` to an installed model ID to enable it. Only the
selected passage goes into the prompt. The rest of the notebook stays
on disk. This first integration has no paired Atoma Host history or tools.

## Development

The [Execute Starter Kit](https://github.com/exec-software/exec) is included.
See the [build and test guide](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/blob/codex/linux-editor/docs/development.md) for Djinn, keyboard
shortcuts, desktop registration and file limits. Back up important work
while testing. There is no crash recovery yet.

[Roadmap](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/blob/codex/linux-editor/docs/roadmap.md) · [Architecture decisions](https://github.com/exec-software/exec-anomalous-reliquary-bibliotaph/tree/codex/linux-editor/docs/adr) ·
[Contributing](docs/agents.md) · [MIT](license) · [Notices](notice.md) ·
[Contributors](contributors.md) · [Support Execute Software on Ko-fi](https://ko-fi.com/execsoftware)
