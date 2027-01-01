# ADR 0029 — Choose a notebook from the host window

Accepted on 2027-01-01. Amends [ADR 0025](0025-notebook-desktop.md).

## Problem

Inferring a notebook from a selected file made it impossible to choose an
empty directory in the editor. The file dialog also reports acceptance
differently from the folder dialog. A late result must never select a
different folder or satisfy a pending Save As operation.

## Decision

Use [Dimension’s hosted folder API](https://github.com/exec-software/exec-anomalous-dimension/tree/7eca60422f9fd2aa9630603369ad855969153563/code/anomalous.folder)
and [NIL 3fed5594](https://github.com/exec-software/exec-nilf/tree/3fed55949064c092379cf12772c86057e7795b4c).
The Ny host holds one native chooser at a time. Match its window and
dialog before consuming a result. Only a selected path goes to the same
rooted directory checks used at launch. A cancellation or failed scan
leaves the notebook intact. On quit, withdraw an outstanding directory
request and consume its terminal event before closing the window.

The page can ask the host to open the dialog. It cannot supply a path.
File and Save As requests keep their own result handling.

## Tradeoffs

The folder and editor modules were published on independent Dimension
branches. Stage each revision separately and expose just the required
modules to the compiler and to Bibliotaph’s Check command. This adds
one pinned checkout and requires a newer SDK. Guest folder admission
remains a separate platform concern.

## Verification

Run `./bibliotaph deps`, then `BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test`.
The isolated desktop test cancels and reopens the GTK picker, selects
a notebook whose name includes spaces, opens a page by name and saves it.
The starting page and a sibling must remain byte-for-byte intact. The
catalogue tests cover replaced directories and stale choices. Run
`./bibliotaph targets --boot` with the [OS prerequisites](../targets.md)
to check the same SDK against the guest.
