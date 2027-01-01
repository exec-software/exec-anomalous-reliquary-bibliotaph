# 0021 · Build a Linux editor on Dimension

Accepted for the first development build on 2027-01-01.

## Problem

Anomalous needs an editor that can start with a single file and grow into
a linked notebook or a NIL project. Linux is the first daily-use host.
The native guest currently accepts only 31 printable ASCII bytes per
document. Its contract cannot carry an ordinary source file.

## Decision

Ship Bibliotaph as an independent Reliquary application. Use the NIL VM
for Linux. Ny owns paths, file baselines, compiler calls and assistant
requests. Matrix indexes text. Hivemind builds the bounded selection
request. The [manifest](../../code/bibliotaph.nildata) declares one repeatable
editor card and a default stack view. The host validates it at startup.
A declaration alone grants no access.

Use [Dimension's hosted editor](https://github.com/exec-software/exec-anomalous-dimension/tree/7fa0fddb3ae4b557bd29dc50e53d2347dbc0a54c/code/anomalous.editor)
for text. Its save operation checks the saved digest and the admitted
directory. Save As always requests exclusive creation. A concurrent
edit, removal or ambiguous result leaves the user's buffer in place.
An acknowledged save advances the baseline only to the text submitted.
The widget uses LF. Reconstruct CRLF on save and require a separate LF
copy for mixed or bare-CR input. Never save a binary preview.

Mount one application-owned HTML document through Dimension in a NIL UI
window. The desktop control supplies selections, line numbers, IME input
and separate undo histories for open files. The kit's basic text area
does not expose the selection needed for explanations. Use the Lambda
field, ink, line and accent roles and a single strip of labeled controls
from [Antimatter's design records](https://github.com/exec-software/exec-antimatter/blob/master/lambda/docs/LAM-0002-art-direction.md).

Keep file contents, assistant replies and diagnostic strings out of HTML.
Serialize data with NILData, write text nodes, disallow external resources
and refuse navigation. Dialogs use the matching widget and a nonempty
path. GTK's confirmation flag is false even after a successful file pick.
Retire tab identifiers on close. A clicked note link can select only a
sibling Markdown document, and it cannot authorize creation.

## Tradeoffs

The Linux provider needs GTK4 and WebKitGTK. The UI moves snapshots across
a 1 MiB message boundary, so the editor currently caps text at 128 KiB
to leave space for JSON escapes. The hosted document service accepts
larger files. This first client has no crash recovery. Cooperating writers
detect conflicts, but another writer ignoring the lock can race a save.
Use trusted, stable parent directories. Symlinks and multiply linked text
files are outside the supported document contract.

Windows and macOS need equivalent file and process providers plus native
surface tests. Anomalous needs a guest document transport, selection
events, desktop file dispatch and host authorization. Keep these adapters
separate from the indexer and the assistant request graph.

## Verification

Run `./bibliotaph test` on Linux. It stages the three Dimension modules,
checks the manifest through Reactor, runs document and language fixtures
and exercises the assistant against a synthetic loopback service.
`BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test` also edits a temporary note in
Xvfb, cancels a dirty quit, saves it, changes the file externally and
verifies that the next save leaves the external edit intact.

Launch `./bibliotaph demo`. Follow the timing link, return through
Backlinks, check the Ny file and switch themes. Create a blank page,
save it under a new name, close it, open it using the file picker and
verify the bytes again after an edit.
