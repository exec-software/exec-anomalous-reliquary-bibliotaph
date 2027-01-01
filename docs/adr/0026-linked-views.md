# ADR 0026 — Connect note views and scan on demand

Accepted on 2027-01-01.

## Problem

An author needs to see a draft beside its rendered form and navigate
links to notes that have never been opened. Changing views must keep
the working editor intact. Opening a notebook should still list names
without reading every page.

## Decision

Follow the Lambda [package model](https://github.com/exec-software/exec-antimatter/blob/9681592986fdc739b9e4cd72b1d051a77a09cf09/lambda/docs/LAM-0011-programs-are-shapes.md)
and [wiring guidance](https://github.com/exec-software/exec-antimatter/blob/9681592986fdc739b9e4cd72b1d051a77a09cf09/lambda/docs/LAM-0008-wiring.md).
Declare a repeatable Editor and separate Preview and Neuron cards in
[the application manifest](../../code/bibliotaph.nildata). Write is the
default stack. Proof and Neuron are two-column views. The Linux host
keeps free placement and the open editor controls alive underneath.

The host validates both named ports with Dimension and the shared
Ny route policy at launch. Choosing Proof sends the current draft to
Preview. Choosing Neuron displays outgoing wiki links on the map.
Both receivers accept plain text. The connection follows the active
editor. The link button disconnects it, clears the projection and
cancels a pending map scan. Reconnecting uses current data.

The hosted window projects the values inside the application's own
surface. It does not authorize an external receiver. Exercise Dimension's
bond and ledger decisions separately in the [wiring probe](../../tests/wiring_probe.ny).
A system desk must admit live subjects, obtain consent, check the
purpose on each delivery and revoke stale connections.

Use the Matrix outline for open notes and explicitly requested graph
or backlink scans. The Ny host retains one closed page per active scan
and yields between bounded steps. Search takes priority over graph work.
Use opaque catalogue IDs on the return path and keep the latest request
only. Open buffers override disk contents, including pending edits.
A tag in a document cannot open an arbitrary path. A link cycle between
notes is valid data and never causes a card to re-emit a received value.

Task checkboxes in reading view perform one native text edit on the
corresponding source marker. The separate preview remains read-only.
Both views render note text through DOM text nodes.

## Tradeoffs

Preview currently accepts 64 KiB per draft. Graph links come from the
first 128 outline entries of indexable Markdown files. Only supported
sibling links become edges. Coalesce reciprocal links and draw at most
1,600 edges. The map uses a deterministic spring layout and session-only
positions. Closed-file changes need a refresh. Literal text search folds
ASCII case, returns up to three lines per file and stops at 80 results.
Partial scans are identified in the UI. No full-text database is kept.

## Verification

Run `BIBLIOTAPH_GUI_TEST=1 ./bibliotaph test`. The strict VM probes
exercise stale notebook identities, scan limits, Matrix link parsing,
authorized DAK deliveries, denial, one-use values and revocation. The
desktop fixture toggles a task, undoes and redoes it, opens a closed
node, replaces a match, follows a backlink and checks independent saves.

In `./bibliotaph demo`, enter Neuron, drag a node, zoom, use Nearby, then
disconnect and reconnect. In Proof, edit a heading and check the live
preview. Choose Write and confirm the free desktop returns.
