# ADR 0027 — Reload local editor commands by ID

Accepted on 2027-01-01.

## Problem

Installing, changing or removing an editor extension must preserve the
open session, including unsaved text and the placement of each card.
Editors can expose an incomplete file during a save.

## Decision

Use Lambda's [hot replacement model](https://github.com/exec-software/exec-antimatter/blob/9681592986fdc739b9e4cd72b1d051a77a09cf09/lambda/docs/LAM-0006-hot-swap.md).
The Ny host reads bounded NILData manifests in one host-selected
directory through Dimension. Use a stable ID, an observed content
digest and a closed set of text operations. A periodic scan or explicit
reload publishes a new registry snapshot when its content changes.

The UI resolves a command against the current registry at invocation.
A valid replacement keeps its session enablement, an invalid update
retains the previous implementation with a visible warning, and a
successful scan without an ID unloads it. A directory error retains the
last registry. No scan touches the editor controls. A command runs only
on an explicit gesture, using a native undoable edit. See the
[manifest format](../plugins.md).

## Tradeoffs

Polling works across the current desktop hosts and costs a bounded
number of reads. It introduces a short delay. The first command set
covers snippets, line transforms and selection transforms. Arbitrary
native libraries and scripts would need a separate execution and
permission model. The current implementation grants neither.

## Verification

Run `BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test`. The Ny probe exercises
discovery, matching IDs, bounds and validation. The desktop test changes
a command, breaks it, repairs it and removes it during one process. It
asserts that only the final explicit save changes the on-disk note and
compares its exact UTF-8 bytes.
