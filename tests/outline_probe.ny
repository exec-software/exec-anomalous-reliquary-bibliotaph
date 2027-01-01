# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module tests.outline
import outline

fn check(ok: bool, label: text)
    if not ok then panic("outline: " + label) end if
end fn

fn check_row(rows: outline_index, index: i32, line: i32, label: text, target: text)
    check(rows.complete, "scan incomplete")
    check(rows.labels.len() == rows.lines.len() and rows.targets.len() == rows.lines.len(), "row counts")
    check(index < rows.labels.len(), "missing " + label)
    check(rows.lines[index] == line, "line of " + label)
    check(rows.labels[index] == label, "label " + label)
    check(rows.targets[index] == target, "target of " + label)
end fn

fn main() -> i32
    check(document_mode("notes/code.Ny") == "Ny", "Ny")
    check(document_mode("plan.mat") == "Matrix" and document_mode("plan.MATRIX") == "Matrix", "Matrix")
    check(document_mode("plan.hvb") == "Hivemind", "Hivemind")
    check(document_mode("index.nildata") == "NILData", "NILData")
    check(document_mode("file.md") == "Markdown" and document_mode("file.MARKDOWN") == "Markdown", "Markdown")
    check(document_mode("text.md/file") == "Plain text" and document_mode("ny") == "Plain text", "extensions")
    check(document_mode("") == "Plain text" and document_mode("x.md~") == "Plain text", "untitled and backups")
    check(document_outline("empty.md", "").labels.len() == 0, "empty document")
    check(document_outline("graph.hvb", "# Title").labels.len() == 0, "binary source")
    check(document_outline("data.nildata", "[[x]]").labels.len() == 0, "data")

    let note = "# Café ###\r\n\r\nSee [[ design/Next.md#Plan | modèle ]] and [[Journal]].\r## More\n[[Journal| ]]"
    let rows = document_outline("book.md", note)
    check(rows.labels.len() == 5, "headings and repeated link occurrences")
    check_row(rows, 0, 1, "Café", "")
    check_row(rows, 1, 3, "modèle", "design/Next.md#Plan")
    check_row(rows, 2, 3, "Journal", "Journal")
    check_row(rows, 3, 4, "More", "")
    check_row(rows, 4, 5, "Journal", "Journal")
    check(links_to(note, "design/Next") and links_to(note, "Journal.md"), "backlinks")
    check(not links_to(note, "modèle") and not links_to(note, "Next"), "alias and other directory")
    check(links_to("[[Companion.MD]]", "Companion.markdown"), "extension case")
    check(not links_to(note, "journal") and not links_to(note, ""), "case and empty")

    let fenced = "````ny\n# Hidden\n```\n[[still hidden]]\n````\n~~~\n[[fenced]]\n~~~\n# Visible\n"
    let examples = document_outline("x.txt", fenced + "`[[inline]]` \\[[escaped]] [[]] [[ |alias]] [[unfinished [[OK]]")
    check(examples.labels.len() == 2, "skip code, escaped brackets and malformed links")
    check_row(examples, 0, 9, "Visible", "")
    check_row(examples, 1, 10, "OK", "OK")

    let ny = document_outline("x.ny", "# [[ignored]]\npub struct Pane\nend struct\n  pub fn edit(x: text) -> bool\nfn helper()")
    check(ny.labels.len() == 3, "Ny declarations")
    check_row(ny, 0, 2, "Pane", "")
    check_row(ny, 1, 4, "edit", "")
    check_row(ny, 2, 5, "helper", "")
    let matrix = document_outline("x.mat", "public task-list begin record\nend record\npublic add-item receives x as text,\n y as text returns text begin paragraph\nmain returns number begin paragraph")
    check(matrix.labels.len() == 3, "Matrix declarations")
    check_row(matrix, 0, 1, "task-list", "")
    check_row(matrix, 1, 3, "add-item", "")
    check_row(matrix, 2, 5, "main", "")

    let mut breaks = "\n"
    while breaks.len() < 4096
        breaks = breaks + breaks
    end while
    let long_note = document_outline("long.md", "# Example\n" + breaks)
    check(not long_note.complete and long_note.lines.len() == 0, "report the line split limit")

    println("Outline and note checks passed")
    return 0
end fn
