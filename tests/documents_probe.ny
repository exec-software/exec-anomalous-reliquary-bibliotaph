# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module tests.documents
import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import nil.std.nildata
import documents

fn require(condition: bool, label: text)
  if not condition then panic(label) end if
end fn

fn event(payload: text, expected: text)
  let parsed = from_json(payload).unwrap()
  let kind = text_value(object_get(parsed, "type").unwrap().unwrap()).unwrap()
  if kind != expected then panic("Expected " + expected + ", got " + payload) end if
end fn

fn main() -> i32
  let root = arg(0)
  let book = empty_notebook()
  let path = combine(root, "notes with spaces.md")
  let second = combine(root, "Café.md")
  let original = "# First\r\n[[Café#Method|See also]]\r\n"
  write_text(path, original).unwrap()
  write_text(second, "# Method\n</script>\n").unwrap()
  event(open_tab(book, path, "", false), "open")
  let tab = book.tabs[0]
  require(tab.mode == "Markdown" and tab.eol == "CRLF", "language and line endings")
  event(open_tab(book, path, "", false), "pick")
  event(follow_note(book, tab, "Café#Method"), "open")
  event(follow_note(book, tab, "Café.md"), "pick")
  event(follow_note(book, tab, "../Café"), "error")
  event(follow_note(book, tab, "missing"), "error")
  require(book.tabs.len() == 2 and not exists(combine(root, "missing.md")), "bounded links")
  event(save_tab(tab, "two\nlines", ""), "saved")
  require(read_text(path).unwrap() == "two\r\nlines", "CRLF or trailing newline changed")
  event(save_tab(tab, "two\nlines", ""), "saved")
  write_text(path, "outside").unwrap()
  event(save_tab(tab, "replacement", ""), "error")
  require(read_text(path).unwrap() == "outside", "external revision was lost")
  event(save_tab(tab, "replacement", second), "error")
  require(read_text(second).unwrap() == "# Method\n</script>\n" and tab.path == path, "Save As clobbered a file")
  let dest = combine(root, "Recovered.ny")
  event(save_tab(tab, "line\n", dest), "saved")
  require(tab.mode == "Ny" and tab.path == dest and read_text(dest).unwrap() == "line\r\n", "save a copy")
  event(save_tab(tab, "text", combine(root, "bad.hvb")), "error")
  event(open_tab(book, "", "", false), "open")
  let scratch = book.tabs[2]
  event(save_tab(scratch, "", combine(root, "blank.txt")), "saved")
  require(read_text(scratch.path).unwrap() == "", "empty draft")
  event(save_tab(scratch, "🚀", ""), "saved")
  require(read_text(scratch.path).unwrap() == "🚀", "UTF-8")
  let fresh = combine(root, "future.txt")
  event(open_tab(book, fresh, "", true), "open")
  require(not exists(fresh), "draft eagerly created a file")
  write_text(fresh, "other writer").unwrap()
  event(save_tab(book.tabs[3], "text", ""), "error")
  require(read_text(fresh).unwrap() == "other writer", "exclusive create")
  let mixed = combine(root, "mixed.txt")
  write_text(mixed, "a\r\nb\n").unwrap()
  event(open_tab(book, mixed, "", false), "open")
  event(save_tab(book.tabs[4], "a\nb\n", ""), "error")
  require(read_text(mixed).unwrap() == "a\r\nb\n", "silent line ending conversion")
  let normalized = combine(root, "normalized.txt")
  event(save_tab(book.tabs[4], "a\nb\n", normalized), "saved")
  require(read_text(normalized).unwrap() == "a\nb\n" and read_text(mixed).unwrap() == "a\r\nb\n", "separate LF copy")
  for name in ["zero.dat", "broken.dat", "link.md", "huge.txt"]
    event(open_tab(book, combine(root, name), "", false), "error")
  end for
  event(open_tab(book, arg(1), "", false), "open")
  let hive = book.tabs[5]
  require(hive.mode == "Hivemind", "binary mode")
  event(save_tab(hive, "text", combine(root, "dump.txt")), "error")
  forget(book, tab.id)
  require(lookup(book, tab.id).is_none() and book.tabs.len() == 5, "retired tab")
  writeln("Document, link, draft, conflict and binary checks passed.")
  return 0
end fn
