# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module tests.search_probe

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.system
import nil.std.system.process
import nil.std.text
import documents
import library
import notebook_search

fn require(ok: bool, reason: text)
  if not ok then panic("Search: " + reason) end if
end fn

fn field(value: Value, key: text) -> Value
  return object_get(value, key).unwrap().unwrap()
end fn

fn label(value: Value, key: text) -> text
  return text_value(field(value, key)).unwrap()
end fn

struct batch
  rows: array<Value>
  partial: bool
  steps: i32
end struct

fn collect(task: search_session, book: notebook) -> batch
  let result = batch { rows: [], partial: false, steps: 0 }
  let expected = if task.graph then "graph" else "results" end if
  let mut done = false
  while task.pending
    result.steps = result.steps + 1
    require(result.steps < 1024, "never completed")
    let payload = search_step(task, book)
    if payload == "" then continue end if
    let event = from_json(payload).unwrap()
    require(label(event, "type") == expected and label(event, "request") == task.request, "request correlation")
    done = bool_value(field(event, "done")).unwrap()
    require(done != task.pending, "terminal flag")
    result.partial = bool_value(field(event, "partial")).unwrap()
    let rows = field(event, "items")
    let n = nil.std.nildata::size(rows).unwrap()
    require(n <= 3 and (not task.graph or n <= 1), "per-step result bound")
    let mut i: i64 = 0
    while i < n
      let row = array_get(rows, i).unwrap().unwrap()
      require(label(row, "id").len() == 64, "expected catalogue ID")
      result.rows.push(row)
      i = i + 1
    end while
  end while
  require(done and search_step(task, book) == "", "exactly one final event")
  return result
end fn

fn lookup_id(shelf: catalogue, name: text) -> text
  for page in shelf.entries
    if page.name == name then return page.id end if
  end for
  panic("Missing fixture " + name)
  return ""
end fn

fn search(shelf: catalogue, book: notebook, query: text) -> batch
  return collect(start_search(shelf, book, "test \"β\"", query, ""), book)
end fn

fn contents(root: text)
  create_directory_all(combine(root, ".hidden")).unwrap()
  create_directory_all(combine(root, "Section")).unwrap()
  write_text(combine(root, ".hidden/Hidden.md"), "Café [a].*").unwrap()
  write_text(combine(root, ".private.txt"), "Café [a].*").unwrap()
  write_text(combine(root, "notebook.hvb"), "Café [a].*").unwrap()
  write_text(combine(root, "Café.md"), "Café [a].*\n[[Closed]]").unwrap()
  write_text(combine(root, "Closed.md"), "# Heading\r\n[[Café.md#Topic|Alias]] and [[Café]]\r[[Other|Café]]\n`[[Ignored]]`").unwrap()
  write_text(combine(root, "Examples.markdown"), "```\n[[Café]]\n```\n[[Other|Café]]").unwrap()
  write_text(combine(root, "Section/Other.md"), "[[Café]]").unwrap()
  write_text(combine(root, "Section/Source.ny"), "line one\r\nCAFé [A].* and Café [a].*\rCafé [a].*").unwrap()
  let shelf = scan_library(root).unwrap()
  let book = empty_notebook()
  let path = combine(root, "Café.md")
  let _ = open_tab(book, path, "", false)
  let hits = search(shelf, book, "café [a].*")
  require(not hits.partial and hits.rows.len() == 2, "literal punctuation, duplicate hits, open and hidden pages")
  require(label(hits.rows[0], "id") == lookup_id(shelf, "Source.ny"), "section source")
  require(as_i64(field(hits.rows[0], "line")).unwrap() == 2 and as_i64(field(hits.rows[1], "line")).unwrap() == 3, "line endings")
  require(label(hits.rows[0], "preview") == "CAFé [A].* and Café [a].*", "source preview")
  let back = collect(start_search(shelf, book, "incoming", "", path), book)
  require(not back.partial and back.rows.len() == 1, "sibling backlinks, fenced code, aliases, duplicates")
  require(label(back.rows[0], "id") == lookup_id(shelf, "Closed.md"), "backlink source")
  require(as_i64(field(back.rows[0], "line")).unwrap() == 2, "backlink line")
  let graph = collect(start_graph(shelf, book, "network"), book)
  require(not graph.partial and graph.rows.len() == 3, "closed Markdown graph only")
  require(label(graph.rows[0], "id") == lookup_id(shelf, "Closed.md"), "graph source")
  let links = field(graph.rows[0], "links")
  require(nil.std.nildata::size(links).unwrap() == 3, "graph target count")
  require(text_value(array_get(links, 0).unwrap().unwrap()).unwrap() == "Café.md#Topic", "preserve target without alias")
  require(text_value(array_get(links, 2).unwrap().unwrap()).unwrap() == "Other", "aliases never become targets")
  require(nil.std.nildata::size(field(graph.rows[1], "links")).unwrap() == 1, "skip fenced references")
  require(search(shelf, book, "").rows.len() == 0 and search(shelf, book, "a\nb").partial, "empty and multiline requests")
  require(search(shelf, book, repeat("q", 129)).partial, "oversized term")
  require(book.tabs.len() == 1 and book.tabs[0].path == path, "scan changed open pages")
end fn

fn changes(root: text)
  let folder = combine(root, "Section")
  create_directory_all(folder).unwrap()
  let path = combine(folder, "Page.md")
  write_text(path, "needle\n" + repeat("line\n", 100) + "needle").unwrap()
  let shelf = scan_library(root).unwrap()
  let book = empty_notebook()
  let hits = search(shelf, book, "needle")
  require(hits.steps >= 3 and hits.rows.len() == 2, "resume across line batches")
  require(as_i64(field(hits.rows[1], "line")).unwrap() == 102, "resume line number")
  let reserved = start_search(shelf, book, "opening", "needle", "")
  require(search_step(reserved, book) == "" and reserved.pending, "wait before publishing")
  let _ = open_tab(book, path, "", false)
  require(collect(reserved, book).rows.len() == 0, "file opened mid-search")
  forget(book, book.tabs[0].id)
  let task = start_search(shelf, book, "moved", "needle", "")
  require(search_step(task, book) == "" and task.pending, "deferred publication")
  move(folder, combine(root, "Old section")).unwrap()
  create_directory_all(folder).unwrap()
  write_text(path, "needle").unwrap()
  let stale = collect(task, book)
  require(stale.rows.len() == 0 and stale.partial, "stale section after partial scan")
  let fresh = scan_library(root).unwrap()
  move(root, root + ".previous").unwrap()
  create_directory_all(root).unwrap()
  let moved = collect(start_graph(fresh, book, "moved-root"), book)
  require(moved.rows.len() == 0 and moved.partial, "stale graph root")
  let leaf = combine(root, "swapped.md")
  write_text(leaf, "old").unwrap()
  let before = scan_library(root).unwrap()
  delete(leaf).unwrap()
  let args: array<text> = ["-s", "--", root + ".previous/Section/Page.md", leaf]
  require(nil.std.system.process::run("ln", args, 2000).unwrap().exit_code == 0, "fixture symlink")
  let swapped = search(before, book, "needle")
  require(swapped.rows.len() == 0 and swapped.partial, "refuse a swapped symlink")
end fn

fn limits(root: text)
  create_directory_all(root).unwrap()
  let book = empty_notebook()
  let path = combine(root, "Long.txt")
  write_text(path, repeat("⚡", 45) + "hit" + repeat("★", 100) + "\nhit\nhit\nhit").unwrap()
  let clipped = search(scan_library(root).unwrap(), book, "hit")
  require(clipped.partial and clipped.rows.len() == 3, "three lines per page")
  let preview = label(clipped.rows[0], "preview")
  require(contains(preview, "hit") and preview.len() <= 198, "bounded UTF-8 preview")
  write_bytes(combine(root, "bad.md"), [65 as u8, 0 as u8, 67 as u8]).unwrap()
  write_bytes(combine(root, "broken.md"), [65 as u8, 255 as u8]).unwrap()
  write_text(combine(root, "large.md"), repeat("x", 16385)).unwrap()
  let graph = collect(start_graph(scan_library(root).unwrap(), book, "bounded"), book)
  require(graph.partial and graph.rows.len() == 0, "skip malformed and oversize notes")
  let mut i = 0
  while i < 28
    write_text(combine(root, Convert.i32_to_text(i) + ".matrix"), "unit\nunit\nunit").unwrap()
    i = i + 1
  end while
  let many = search(scan_library(root).unwrap(), book, "unit")
  require(many.partial and many.rows.len() == 80, "global result cap")
end fn

fn main() -> i32
  let folder = arg(0)
  contents(combine(folder, "Search"))
  changes(combine(folder, "Changes"))
  limits(combine(folder, "Search limits"))
  let no_items = collect(start_graph(empty_library(), empty_notebook(), "empty"), empty_notebook())
  require(no_items.rows.len() == 0 and not no_items.partial, "empty graph")
  writeln("Closed-page search, backlinks, graph, bounds and stale notebook checks passed.")
  return 0
end fn
