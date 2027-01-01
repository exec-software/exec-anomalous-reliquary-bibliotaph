# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module tests.library_probe

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.system
import nil.std.system.process
import nil.std.text
import documents
import library

fn require(condition: bool, reason: text)
  if not condition then panic(reason) end if
end fn

fn event_name(payload: text) -> text
  return text_value(object_get(from_json(payload).unwrap(), "type").unwrap().unwrap()).unwrap()
end fn

fn link_to(source: text, target: text)
  let command: array<text> = ["-s", "--", source, target]
  require(nil.std.system.process::run("ln", command, 2000).unwrap().exit_code == 0, "fixture link")
end fn

fn limits(parent: text)
  let folder = combine(parent, "Bounds")
  create_directory_all(folder).unwrap()
  write_text(combine(folder, "too big.md"), repeat("x", 131073)).unwrap()
  let large = scan_library(folder).unwrap()
  require(large.partial and large.entries.len() == 0, "ignored large note")
  delete(combine(folder, "too big.md")).unwrap()
  let mut i = 0
  while i < 257
    write_text(combine(folder, Convert.i32_to_text(i) + ".ny"), "").unwrap()
    i = i + 1
  end while
  let many = scan_library(folder).unwrap()
  require(many.partial and many.entries.len() == 256, "total page limit")
  while i < 513
    write_text(combine(folder, Convert.i32_to_text(i) + ".ny"), "").unwrap()
    i = i + 1
  end while
  require(scan_library(folder).is_error(), "large directory admission")
end fn

fn main() -> i32
  let root = combine(arg(0), "Library")
  let section = combine(root, "Observations")
  create_directory_all(combine(root, ".hidden")).unwrap()
  create_directory_all(combine(section, "Nested")).unwrap()
  write_text(combine(root, ".hidden/Private.md"), "hidden page").unwrap()
  write_text(combine(root, ".private.md"), "hidden file").unwrap()
  write_text(combine(root, "Café.notes.md"), "text never sent with the catalogue").unwrap()
  write_text(combine(root, "unsupported.png"), "ignore me").unwrap()
  write_text(combine(section, "Nested/Third.md"), "deeper level").unwrap()
  write_text(combine(section, "First entry.MD"), "# Hello\n").unwrap()
  write_text(combine(section, "Scratch.txt"), "draft").unwrap()
  write_bytes(combine(section, "invalid.md"), [0 as u8]).unwrap()
  copy(arg(1), combine(section, "draft.hvb")).unwrap()
  link_to("Café.notes.md", combine(root, "alias.md"))
  link_to("Observations", combine(root, "Shortcut"))
  require(scan_library(combine(root, "Shortcut")).is_error(), "notebook symlink")
  let shelf = scan_library(root).unwrap()
  let json = library_event(shelf)
  require(event_name(json) == "library" and not contains(json, "never sent"), "metadata only")
  require(not shelf.partial and shelf.entries.len() == 5, "one level, hidden and unsupported files")
  require(shelf.entries[0].section == "" and shelf.entries[0].name == "Café.notes.md", "root page")
  require(shelf.entries[1].section == "Observations" and shelf.entries[1].mode == "Markdown", "section")
  let book = empty_notebook()
  require(event_name(open_choice(book, shelf, "../Café.notes.md")) == "error", "unexpected path")
  require(event_name(open_choice(book, shelf, shelf.entries[4].id)) == "error", "content deferred until open")
  require(event_name(open_choice(book, shelf, shelf.entries[1].id)) == "open", "selected page")
  require(event_name(open_choice(book, shelf, shelf.entries[1].id)) == "pick", "reuse active tab")
  require(event_name(open_choice(book, shelf, shelf.entries[3].id)) == "open", "Hivemind preview")
  require(book.tabs.len() == 2 and book.tabs[1].mode == "Hivemind", "exact tab set")
  delete(combine(section, "Scratch.txt")).unwrap()
  link_to("First entry.MD", combine(section, "Scratch.txt"))
  require(event_name(open_choice(book, shelf, shelf.entries[2].id)) == "error", "page became a symlink")
  move(section, combine(root, "Archived")).unwrap()
  create_directory_all(section).unwrap()
  write_text(combine(section, "Scratch.txt"), "replacement").unwrap()
  require(event_name(open_choice(book, shelf, shelf.entries[2].id)) == "error", "section replaced")
  move(root, combine(arg(0), "Old notebook")).unwrap()
  create_directory_all(root).unwrap()
  write_text(combine(root, "Café.notes.md"), "replacement").unwrap()
  require(event_name(open_choice(book, shelf, shelf.entries[0].id)) == "error", "root replaced")
  require(book.tabs.len() == 2, "rejected selections changed tabs")
  limits(arg(0))
  writeln("Notebook catalogue, section and folder identity checks passed.")
  return 0
end fn
