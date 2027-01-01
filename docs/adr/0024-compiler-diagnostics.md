# ADR 0024 — Check saved NIL files and inspect Hivemind source

Accepted on 2027-01-01.

## Context

Ny and Matrix source is text. Hivemind uses a binary declaration stream
whose byte values can include NUL. Opening that stream as editable text
risks destroying it on save. All three languages already have a common
diagnostic format in the NIL compiler.

## Decision

[The Ny module](../../code/compiler_checks.ny) uses the VM's bounded
`process.run` to launch the trusted absolute `NILCOMPILER` path on an
explicit Check. It passes `--analyze --reflection-primary`, an optional
absolute `BIBLIOTAPH_IMPORTS` directory for staged dependencies and an
absolute source path as individual arguments. The compiler reads the
saved file and its imports. The action invokes no shell, project build
or user entry point.

Decode the compiler's `nil.analysis.v1` JSON through NILData. Require
the compiler exit status and the report to agree. Keep compiler hints
and up to twelve diagnostics. Show source lines for text where available
and zero-based byte offsets otherwise. An imported file's offset cannot
move the cursor in the active file.

Opening an `.hvb` file uses a separate read-only preview. It reads a
regular file up to 1 MiB and lists recognizable leading names from the
SDK's `hive_opcodes.def` table. It shows the first 1,024 bytes in hex
and printable ASCII. A malformed or unsupported declaration ends the
name scan. Only an explicit Check asks the compiler to validate it.

## Tradeoffs

The VM checks synchronously with a five-second process timeout. The
tested native backend lacks `process.run`. The editor asks users to save
pending changes before a check. Concurrent disk changes can make a
reported position stale. The brief binary preview leaves full graph
navigation and mutation to the Hivemind SDK.

## Verification

Run [the fixture suite](../../tests/diagnostics.sh) with a flat NIL SDK.

```sh
NIL_SDK=/path/to/sdk bash tests/diagnostics.sh
```

The tests cover all three frontends, Unicode byte positions, staged and
broken imports, literal filenames, a missing compiler and rejected
analysis output. A trap compiler verifies that opening binary files does
not run it. The preview tests include truncated headers, an empty file,
a symbolic link, an excessive file size and the display limit.
