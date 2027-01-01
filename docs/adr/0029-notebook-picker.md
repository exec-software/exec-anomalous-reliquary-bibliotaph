# ADR 0029 — Choose a notebook from the host window

Accepted on 2027-01-01. Amends [ADR 0025](0025-notebook-desktop.md).

## Problem

Inferring a notebook from a selected file made it impossible to choose an
empty directory in the editor. The file dialog also reports acceptance
differently from the folder dialog. A late result must never select a
different folder or satisfy a pending Save As operation.

## Decision

Use [Dimension’s hosted folder API](https://github.com/exec-software/exec-anomalous-dimension/tree/c71dfe2e0b695f1797ee22eb0d98ba2343f75130/code/anomalous.folder)
and [NIL 3fed5594](https://github.com/exec-software/exec-nilf/tree/3fed55949064c092379cf12772c86057e7795b4c).
The Ny host holds one native chooser at a time. Match its window and
dialog before consuming a result. Only a selected path goes to the same
rooted directory checks used at launch. A cancellation or failed scan
leaves the notebook intact. On quit, withdraw an outstanding directory
request and consume its terminal event before closing the window.

The page can ask the host to open the dialog. It cannot supply a path.
File and Save As requests keep their own result handling.

## Tradeoffs

The folder and editor modules first shipped on separate branches.
The combined Dimension revision now stages the folder, editor, HTML,
application and wiring modules together. The compiler and Bibliotaph’s
Check command share that import directory. Cache Dimension by revision
so an upgrade leaves older checkouts intact. This costs some disk space
on upgrades and avoids copying modules between kits. The picker requires
the newer NIL SDK. Guest folder admission remains a separate concern.

## Verification

Run `./bibliotaph deps`, then `BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test`.
The isolated desktop test cancels and reopens the GTK picker, selects
a one-file notebook whose name includes spaces, opens its page by name
and saves it. The starting page outside the notebook must remain
byte-for-byte intact. The fixture prevents GTK from completing the
directory name into the only filename before the selection is submitted.
The catalogue tests cover replaced directories and stale choices. Run
`./bibliotaph targets --boot` with the [OS prerequisites](../targets.md)
to check the same SDK against the guest.
