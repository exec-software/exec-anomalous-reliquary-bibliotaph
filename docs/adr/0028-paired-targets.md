# ADR 0028 — Run shared editor decisions on Linux and Anomalous

Accepted on 2027-01-01.

## Problem

A successful GTK build cannot establish what will compile or run in
the Anomalous guest. The guest uses a freestanding runtime, a fixed
entry ABI and an independently authorized console task.

## Decision

Keep view routing and text save policy in a
[shared Ny module](../../code/guest/routes.ny). Bibliotaph calls it when
validating the application manifest and when deciding whether and how
to save a text buffer. Only the host performs the file operation.
Compile the same source snapshot and test cases for the interpreter,
native Linux and Dimension's freestanding target. Compare actual output
bytes and exit status. Add an explicit boot test with an identified OS
checkout, verified Ny vessel profile and a temporary QEMU image.

## Tradeoffs

The current guest profile is small and lacks some hosted conversions.
An integer marks the save operation at the shared boundary. Only 1
means Save As. The policy stays independent of UI, storage and network
providers. A successful console task establishes behavior for those
decisions only. Graphical cards, document transport, plugins and Atoma
still need guest adapters.

## Verification

Run `./bibliotaph targets` and follow the
[guest test instructions](../targets.md) for `./bibliotaph targets --boot`.
The paired suite also accepts `BIBLIOTAPH_GUEST_TEST=1` with a prepared
`ANOMALOUS_ROOT`. Check both allowed routes, refused media types, binary
save protection and the mixed-line-ending copy policy.
