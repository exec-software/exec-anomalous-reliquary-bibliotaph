# Add a command while Bibliotaph is running

Choose **Plugins** or press **Ctrl+Shift+P** in an editable page. Select
the text to change, then run a command by name. **Make a checklist**
prefixes each line, **Quote each line** adds Markdown quote marks and
**Link to a note** wraps the selection in double brackets. Undo works
through the editor. Save still belongs to you.

The first plugin format is declarative. Each file supplies one command
and the editor implements its operation. A plugin cannot run arbitrary
code, open another file, call Atoma or save the document. Reading view
and the binary inspector have no editable selection.

## Try a live change

The checkout includes three [example commands](../plugins). For an
isolated experiment, launch with a separate directory.

```sh
commands=$(mktemp -d)
cp plugins/quote.nildata "$commands/"
BIBLIOTAPH_PLUGIN_DIR="$commands" ./bibliotaph
```

Type a sentence, select it and run **Quote each line**. Leave the
document unsaved. In the command directory, change the title and the
prefix in `quote.nildata` and save it.

```text
nildata 1
object
  schema is "bibliotaph.plugin.v1"
  id is "quote"
  title is "Mark important lines"
  action is "lines"
  before is "Important — "
  after is ""
end object
```

The new command appears after the next scan, usually within 1.2 seconds.
**Reload** requests a scan immediately. An incomplete rewrite shows a
warning and leaves the last working command available. Correct the file
to recover. Remove it to unload the command. You can also disable a
command for this session with its checkbox. A successful replacement
preserves its enabled state. Deleting and reinstalling starts fresh.

## Command format

The six fields in the example are required strings. The ID must equal
the filename without `.nildata`. Use 1–48 lowercase ASCII letters, digits
or hyphens. The title is a single line up to 80 UTF-8 bytes. Each file
can contain up to 4 KiB, including comments. The two affixes together
can occupy up to 1 KiB.

| Action | Selection | Empty caret |
| --- | --- | --- |
| `wrap`, `insert` | Surround the selection with the affixes | Insert both and place the caret between them |
| `lines` | Add the affixes to each selected line | Insert a single pair of affixes |
| `uppercase`, `lowercase` | Change the selected text's case | Requires a selection |

Case commands require two empty affixes. Other commands require at
least one nonempty affix. Commands respect the 128 KiB file limit,
including the extra bytes for CRLF. The directory can contain up to
64 entries. Use a stable absolute directory. The launcher defaults to
the checkout's `plugins` directory and never discovers commands from
a notebook merely because you opened it.
