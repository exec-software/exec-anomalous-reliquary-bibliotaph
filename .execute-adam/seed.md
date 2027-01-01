# Bibliotaph

Start with the root readme, docs/agents.md, docs/roadmap.md and the
decisions in docs/adr/. The project uses the Execute Starter Kit.
See starter.md in this directory for Djinn's own orientation.
Use the latest published decision number when allocating new records.
Keep host-specific file and UI code separate from portable NIL work.

Follow docs/development.md for the pinned NIL SDK, dependencies and
verification. Use ./bibliotaph demo to exercise the notebook. Its files
are real examples. Keep edits and desktop registrations in disposable
fixtures for tests. Run BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test on Linux
after changing the desktop. Keep Dimension's card declaration independent
of host placement. The free desktop and reader share each live buffer.

Keep shared policies in code/guest independent of GTK and filesystem
imports. Verify both native Linux and the guest object with ./bibliotaph
targets. Follow docs/targets.md for the QEMU comparison. Check discovery
and authorization separately when changing a port. Use a temporary
BIBLIOTAPH_PLUGIN_DIR for plugin reload tests. The only live-edit
commands are those documented in docs/plugins.md.
