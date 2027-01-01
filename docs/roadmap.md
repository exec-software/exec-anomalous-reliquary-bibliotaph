# Bibliotaph roadmap

## Linux preview

The [development build](development.md) runs in the NIL VM. It covers
individual UTF-8 files, linked Markdown notes, folder sections and a
Lambda free desktop. Ny and Matrix source can be edited and checked.
Hivemind binary source has a read-only inspector. Atoma can explain
a selection through local Beholdd.

Write, Proof and Neuron use the same editor. The notebook can search
closed pages, show backlinks and map links. Reading view can update task
markers. [NILData commands](plugins.md) can be replaced while running.
The [paired build](targets.md) checks card routing and text save policy
on Linux and in an Anomalous console vessel.

The [Dimension hosted editor API](https://github.com/exec-software/exec-anomalous-dimension/pull/41)
provides document baselines and conditional saves. The
[native folder picker](https://github.com/exec-software/exec-anomalous-dimension/pull/46)
opens a notebook directly, including an empty directory. Both APIs
come from one [pinned Dimension revision](https://github.com/exec-software/exec-anomalous-dimension/tree/c71dfe2e0b695f1797ee22eb0d98ba2343f75130).

## Next on Linux

- Recover unsaved buffers and restore page positions after a restart.
- Extend navigation to project symbols. Add project
  builds, language-server operations, a debugger and a Hivemind graph editor.
- Extend the plugin system beyond declarative commands with explicit
  capabilities, isolated execution and recovery from failed updates.
- Explore user themes and live shading through Lambda roles. Preserve
  contrast, readability and an option to disable motion.
- Build and test a Linux installation package.
- Connect paired Atoma Host conversations and permissions. Keep file
  sharing explicit and show proposed edits before applying them.

## Anomalous and other hosts

The graphical Anomalous port needs a guest document transport, multiline editing and
selection events, authorized file dispatch and placement on the system
desktop. A future guest should open text directly from the shell.
Windows and macOS need host implementations for documents, process
launch and the editor surface, followed by the same save and UI tests.

See the [starter roadmap](djinn-roadmap.md) for Djinn itself.
