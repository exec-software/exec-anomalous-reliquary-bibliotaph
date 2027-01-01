# Bibliotaph roadmap

## Linux preview

The [development build](development.md) runs in the NIL VM. It covers
individual UTF-8 files, linked Markdown notes, folder sections and a
Lambda free desktop. Ny and Matrix source can be edited and checked.
Hivemind binary source has a read-only inspector. Atoma can explain
a selection through local Beholdd.

The [Dimension hosted editor API](https://github.com/exec-software/exec-anomalous-dimension/pull/41)
provides document baselines and conditional saves. The build pins the
reviewed API revision while it is under development.

## Next on Linux

- Recover unsaved buffers and restore page positions after a restart.
- Expand navigation to unopened notes and project symbols. Add project
  builds, language-server operations, a debugger and a Hivemind graph editor.
- Add a native directory picker and a tested installation package.
- Connect paired Atoma Host conversations and permissions. Keep file
  sharing explicit and show proposed edits before applying them.

## Anomalous and other hosts

Anomalous needs a guest document transport, multiline editing and
selection events, authorized file dispatch and placement on the system
desktop. A future guest should open text directly from the shell.
Windows and macOS need host implementations for documents, process
launch and the editor surface, followed by the same save and UI tests.

See the [starter roadmap](djinn-roadmap.md) for Djinn itself.
