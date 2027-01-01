# ADR 0025 — Put notebook pages on the Lambda free desktop

Accepted on 2027-01-01. [ADR 0029](0029-notebook-picker.md) replaces the
original notebook selection method.

## Problem

A writer comparing a log with a second note and a program needs all
three in view. A single-file launch still needs to go straight to an
editable page. Changing the layout must preserve each buffer, including
selection, undo, unsaved changes and the baseline used for the next save.

## Decision

Use the [Lambda desktop](https://github.com/exec-software/exec-antimatter/blob/9681592986fdc739b9e4cd72b1d051a77a09cf09/lambda/docs/LAM-0009-desktop-is-the-root.md)
and [dark Reactor palette](https://github.com/exec-software/exec-antimatter/blob/9681592986fdc739b9e4cd72b1d051a77a09cf09/lambda/ui/theme.css)
as the Linux presentation. Keep Dimension's repeatable card and default
stack view. The host chooses free placement. Do not extend the manifest
with a private layout value.

Give each open document a stable card and a live text control. Tile
initially, then retain relative positions after manual placement. Focus
raises a card. Roll up hides the body. Stage temporarily covers the desk
without overwriting saved rectangles. An explicit Arrange returns to
automatic tiling. Reading view builds text nodes from the current
Markdown buffer. Editing and saving continue to use the original text.

The notebook is an optional index of names in a user-selected folder.
Ny lists visible files and one level of section folders using verified
directory identities. The UI receives opaque item IDs and display
metadata. Revalidate the parent and section on open. Read file contents
only when selected. File paths from a note cannot expand the notebook
scope. Links still resolve only to sibling Markdown files.

## Tradeoffs

The Linux host implements free placement inside one hosted surface. The
Anomalous guest will need a native adapter. Layout does not persist
across launches. The hosted file chooser identifies a notebook by a
file in it. Pass the directory at launch for an empty notebook.

Bound the catalogue to 256 pages and 16 sections. Report incomplete
scans. A manual refresh avoids a background watcher. The reader supports
headings, paragraphs, lists, task markers, quotes, code and wiki links.
Raw HTML stays text. Task markers reflect the source and can be edited
in Markdown mode.

## Verification

Run `BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test`. The catalogue probe checks
hidden files, links, depth and size limits, stale choices and replaced
folders. The desktop test edits two notes independently across Stage,
then compares both files byte for byte.

Run `./bibliotaph demo`. Filter by section, follow the timing link and
return via Backlinks. Move and resize a page, roll up another, enter
Stage and press Esc. Check that the previous positions return. Choose
Arrange to retile. Toggle the sidebar at narrow and wide window sizes.
