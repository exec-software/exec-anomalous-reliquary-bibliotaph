# ADR 0022 — Index the current text in Matrix

Accepted on 2027-01-01.

## Context

Notes and source files can have unsaved changes. Navigation should reach the
heading or declaration the writer can see. A disk index would miss those
edits, and opening an arbitrary file should require no vault setup.

## Decision

Ny imports [the Matrix module](../../code/outline.matrix) directly. It
passes a path for mode detection and a snapshot of the buffer for indexing.
The module reads no files. Each result contains a display label, a one-based
source line and an optional link destination. Array positions preserve source
order and repeated links. The same record works in the VM and on native NIL.

For example, `[[design/Next.md#Plan|Next steps]]` displays **Next steps**,
keeps `design/Next.md#Plan` as its destination and matches the backlink key
`design/Next`. Callers can test a note snapshot with `links_to`. Keys retain
directory names and case. A link alone gives no permission to open a file.

Markdown and plain text recognize ATX headings, wiki links and aliases.
The scanner skips fenced code, single-backtick spans and escaped brackets.
Ny and Matrix use declaration names. Hivemind's binary source and NILData
have distinct modes with no text outline.

## Tradeoffs

A line scanner works while code is incomplete. It recognizes common
declaration forms and can miss unusual syntax or match examples in
multiline literals. The compiler remains authoritative for diagnostics.
The scanner accepts LF, CRLF and CR. NIL's bounded pattern splitter accepts
up to 4,096 separators. Exceeding that limit returns an empty index marked
incomplete. Other pattern errors also clear the completeness flag. The
editor can still display and edit the original text.

## Verification

Run [the Ny consumer](../../tests/outline_probe.ny) from the repository root with
a NIL SDK. It checks modes, declaration names, Unicode labels, mixed line
endings, navigation targets, fenced examples, malformed links, backlinks
and the separator limit.

```sh
out=$(mktemp -d)
"$NIL_SDK/nilcompiler" --no-bundle -I "$NIL_SDK/nilstd" -I code tests/outline_probe.ny -o "$out/outline.nil"
"$NIL_SDK/nilinterpreter" --strict-bounds --no-ai "$out/outline.nil"
"$NIL_SDK/nilassembler" -o "$out/outline.o" "$out/outline.nil"
"$NIL_SDK/nillinker" -o "$out/outline" "$out/outline.o"
"$out/outline"
```
