# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module notebook_search

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.text
import documents
import library
import outline

# A request retains at most one closed page. Never add it to the editor's
# live buffers or resolve the links it contains to disk paths.
pub struct search_session
  pending: bool
  request: text
  shelf: catalogue
  excluded: array<text>
  graph: bool
  backlink: text
  needle: Pattern
  newline: Pattern
  index: i32
  total: i32
  partial: bool
  body: text
  cursor: i64
  line: i32
  hit: i64
  matches: i32
  items: text
end struct

# Only fixed literal bytes and case pairs enter this pattern. Escape every
# metacharacter so the request cannot introduce operators or captures.
fn literal(term: text) -> text
  let mut source = ""
  let mut i: i64 = 0
  while i < term.len()
    let ch = byte_at(term, i)
    if (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122) then
      let other = if ch <= 90 then ch + 32 else ch - 32 end if
      source = source + "[" + from_byte(ch) + from_byte(other) + "]"
    else
      let piece = from_byte(ch)
      if contains("\\.^$|?*+()[]{}", piece) then source = source + "\\" end if
      source = source + piece
    end if
    i = i + 1
  end while
  return source
end fn

fn begin_scan(shelf: catalogue, book: notebook, request: text) -> search_session
  let excluded: array<text> = []
  for tab in book.tabs
    excluded.push(tab.path)
  end for
  return search_session {
    pending: true, request: request, shelf: shelf, excluded: excluded, graph: false, backlink: "",
    needle: Pattern { source: "" }, newline: Pattern { source: "\\r\\n|[\\r\\n]" },
    index: 0, total: 0, partial: shelf.partial, body: "", cursor: 0, line: 1, hit: -1, matches: 0, items: ""
  }
end fn

pub fn start_search(shelf: catalogue, book: notebook, request: text, term: text, backlink: text) -> search_session
  let task = begin_scan(shelf, book, request)
  task.backlink = backlink
  if backlink != "" then return task end if
  if term == "" or term.len() > 128 or contains(term, "\r") or contains(term, "\n") or string_value(term).is_error() then
    task.index = shelf.entries.len()
    task.partial = term != ""
    return task
  end if
  let compiled = compile_pattern(literal(term))
  if compiled.is_error() then
    task.partial = true
    task.index = shelf.entries.len()
  else
    task.needle = compiled.unwrap()
  end if
  return task
end fn

pub fn start_graph(shelf: catalogue, book: notebook, request: text) -> search_session
  let task = begin_scan(shelf, book, request)
  task.graph = true
  return task
end fn

fn excluded_path(task: search_session, book: notebook, item: library_item) -> bool
  if item.mode == "Hivemind" then return true end if
  if (task.graph or task.backlink != "") and item.mode != "Markdown" then return true end if
  if task.backlink != "" and item.directory != dirname(task.backlink) then return true end if
  let path = combine(item.directory, item.name)
  if task.backlink == path then return true end if
  for old in task.excluded
    if old == path then return true end if
  end for
  for tab in book.tabs
    if tab.path == path then return true end if
  end for
  return false
end fn

fn continuation(body: text, index: i64) -> bool
  let b = byte_at(body, index)
  return b >= 128 and b < 192
end fn

# Keep the match in view without splitting a UTF-8 code point.
fn preview(body: text, start: i64, end_at: i64, hit: i64) -> text
  let mut left = start
  if hit > left + 48 then left = hit - 48 end if
  let mut right = end_at
  if right > left + 192 then right = left + 192 end if
  while continuation(body, left)
    left = left + 1
  end while
  while continuation(body, right)
    right = right - 1
  end while
  let prefix = if left > start then "…" else "" end if
  let suffix = if right < end_at then "…" else "" end if
  return prefix + substring(body, left, right - left) + suffix
end fn

fn append_hit(task: search_session, item: library_item, line: i32, label: text) -> bool
  if task.matches == 3 or task.total + task.matches >= 80 then
    task.partial = true
    return false
  end if
  if task.items != "" then task.items = task.items + "," end if
  task.items = task.items + "{\"id\":" + quote(item.id) + ",\"line\":" + Convert.i32_to_text(line)
    + ",\"preview\":" + quote(label) + "}"
  task.matches = task.matches + 1
  return true
end fn

# Skip pages without a match in one bounded native pattern search. When a hit
# is deep in a file, resume counting line breaks on a later GTK pump.
fn text_step(task: search_session, item: library_item) -> bool
  let mut budget = 48
  while task.cursor < task.body.len() and budget > 0
    if task.hit < 0 then
      let next = search_pattern(task.needle, task.body, task.cursor)
      if next.is_error() then task.partial = true return true end if
      if next.unwrap().is_none() then return true end if
      task.hit = capture_start(next.unwrap().unwrap(), 0).unwrap()
    end if
    let boundary = search_pattern(task.newline, task.body, task.cursor)
    if boundary.is_error() then task.partial = true return true end if
    let mut stop = task.body.len() as i64
    let mut after = stop
    if boundary.unwrap().is_some() then
      let edge = boundary.unwrap().unwrap()
      stop = capture_start(edge, 0).unwrap()
      after = stop + capture_length(edge, 0).unwrap()
    end if
    if task.hit < stop then
      let label = preview(task.body, task.cursor, stop, task.hit)
      if not append_hit(task, item, task.line, label) then return true end if
      task.hit = -1
    end if
    task.cursor = after
    task.line = task.line + 1
    budget = budget - 1
  end while
  return task.cursor >= task.body.len()
end fn

# Match Matrix note keys exactly. Aliases, fences and escaped brackets have
# already been handled by document_outline.
fn note_key(target: text) -> text
  let hash = index_of(target, "#")
  let mut key = trim(target)
  if hash >= 0 then key = trim(substring(target, 0, hash)) end if
  if document_mode(key) == "Markdown" then return substring(key, 0, last_index_of(key, ".")) end if
  return key
end fn

fn note_step(task: search_session, item: library_item)
  let rows = document_outline(item.name, task.body)
  if not rows.complete then task.partial = true end if
  let expected = note_key(basename(task.backlink))
  let mut links = ""
  let mut previous = 0
  let mut i = 0
  while i < rows.targets.len()
    if i >= 128 then
      task.partial = true
      break
    end if
    let target = rows.targets[i]
    let line = rows.lines[i]
    if target != "" then
      if task.graph then
        if links != "" then links = links + "," end if
        links = links + quote(target)
      else if previous != line and expected != "" and note_key(target) == expected then
        let label = rows.labels[i]
        if not append_hit(task, item, line, preview(label, 0, label.len() as i64, 0)) then break end if
        previous = line
      end if
    end if
    i = i + 1
  end while
  if task.graph then task.items = "{\"id\":" + quote(item.id) + ",\"links\":[" + links + "]}" end if
end fn

fn complete_step(task: search_session) -> text
  task.index = task.index + 1
  task.total = task.total + task.matches
  if task.total >= 80 and task.index < task.shelf.entries.len() then task.partial = true end if
  task.pending = task.index < task.shelf.entries.len() and task.total < 80
  let rows = task.items
  task.items = ""
  task.body = ""
  task.hit = -1
  task.cursor = 0
  task.line = 1
  task.matches = 0
  if rows == "" and task.pending then return "" end if
  let kind = if task.graph then "graph" else "results" end if
  let done = if task.pending then "false" else "true" end if
  let limited = if task.partial then "true" else "false" end if
  return "{\"type\":\"" + kind + "\",\"request\":" + quote(task.request)
    + ",\"items\":[" + rows + "],\"done\":" + done + ",\"partial\":" + limited + "}"
end fn

pub fn search_step(task: search_session, book: notebook) -> text
  if not task.pending then return "" end if
  if task.index >= task.shelf.entries.len() then return complete_step(task) end if
  let item = task.shelf.entries[task.index]
  if excluded_path(task, book, item) or not still_current(task.shelf, item) then
    if not excluded_path(task, book, item) then task.partial = true end if
    task.items = ""
    task.matches = 0
    return complete_step(task)
  end if
  let index_links = task.graph or task.backlink != ""
  if task.body == "" then
    let maximum = if index_links then max_index else max_text end if
    let file = read_verified_rooted_snapshot(item.directory, item.identity, item.name, maximum as i64)
    if file.is_error() then
      task.partial = true
      return complete_step(task)
    end if
    # The Linux VM preserves malformed bytes. Validate the complete snapshot
    # with NILData before exposing even one matching line.
    task.body = from_bytes(file.unwrap().content)
    if string_value(task.body).is_error() then
      task.partial = true
      return complete_step(task)
    end if
  end if
  if index_links then
    note_step(task, item)
  else if not text_step(task, item) then
    return ""
  end if
  if not still_current(task.shelf, item) then
    task.partial = true
    task.items = ""
    task.matches = 0
  end if
  return complete_step(task)
end fn
