# Bibliotaph

Bibliotaph is a text editor and linked notebook for
[Anomalous](https://github.com/exec-software/exec-anomalous). Open a single
file for a quick edit, or spread notes, reference material and source code
across one desktop. Your notes are ordinary Markdown files. A folder is a
notebook and its subfolders are sections.

![Bibliotaph on Linux with a field notebook, a linked timing note and a Ny program side by side](docs/notes.png)

**Pre-alpha · v1-rc.1.** The Linux build runs in the
[NIL Framework](https://github.com/exec-software/exec-nilf) VM. Bibliotaph
is being built as the primary editor for Anomalous and an IDE for NIL
languages. The [Anomalous console build](docs/targets.md) exercises the
same card routing and save rules. The graphical editor currently runs
on Linux. Windows and macOS ports are planned.

## Try the notebook

Use Linux with a [NIL SDK and the GTK4 and WebKitGTK build dependencies](docs/development.md#linux-requirements).
The first build fetches pinned sources for the
[Dimension App Kit](https://github.com/exec-software/exec-anomalous-dimension),
NIL Web and NIL WebView. From the root of the editor checkout, run

```sh
export NIL_SDK=/absolute/path/to/sdk
./bibliotaph deps
./bibliotaph build
./bibliotaph demo
```

The demo opens [three real files](examples). Choose **the timing notes** in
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
Press **Ctrl+Shift+O** to choose your own notebook folder.

## Follow a thought

Press **Ctrl+G** to open **Neuron** beside your note. Each circle is a
Markdown page. The orange one is the page you’re reading. Filled circles
are open on the desk. Arrows show which way the links go. Choose a circle
to open its note or use **Nearby** to isolate its immediate connections.

![Neuron maps the links between field notes and the other pages in a notebook](docs/neuron.png)

Press **Ctrl+K** to search the notebook, **Ctrl+P** to open a page by
name or **Ctrl+Shift+K** to find notes that link here. Search includes
unsaved edits and can find a passage in a file you haven’t opened.

Choose **Proof** to edit Markdown on the left and watch the result on
the right. Double-click a paragraph in the preview to reach its source.
Drag the divider to give either card more room. The link button pauses
and reconnects the preview. **Write** returns to the free desktop.

![Proof shows the active Markdown draft beside its live preview](docs/proof.png)

## Change commands without restarting

Select text in the editor and press **Ctrl+Shift+P**. Try **Make a
checklist**, then switch to reading view and tick an item. You can
enable, disable, replace or remove [command plugins](docs/plugins.md)
while the notebook stays open. The first format uses declarative
NILData files for snippets and text transformations.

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
See the [build and test guide](docs/development.md) for Djinn, keyboard
shortcuts, desktop registration and file limits. Run `./bibliotaph targets` to compare the
NIL VM with native Linux and compile the freestanding Anomalous module.
The [paired test guide](docs/targets.md) also covers booting it under
QEMU. Back up important work while testing. There is no crash recovery yet.

[Roadmap](docs/roadmap.md) · [Architecture decisions](docs/adr) ·
[Contributing](docs/agents.md) · [MIT](license) · [Notices](notice.md) ·
[Contributors](contributors.md) · [Support Execute Software on Ko-fi](https://ko-fi.com/execsoftware)
