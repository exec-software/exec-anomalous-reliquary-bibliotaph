# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module documents

import nil.std.core
import nil.std.io
import nil.std.text
import nil.std.nildata
import anomalous.editor
import outline
import compiler_checks
import guest.routes

# A WebView message can be up to 1 MiB. Reserve space for JSON escaping,
# metadata and the (separately bounded) outline.
pub const max_text: i32 = 131072
pub const max_index: i32 = 16384
pub struct buffer
  id: text
  name: text
  path: text
  mode: text
  eol: text
  document: Option<editor_document>
end struct

pub struct notebook
  tabs: array<buffer>
  serial: i32
end struct

pub fn empty_notebook() -> notebook
  return notebook { tabs: [], serial: 0 }
end fn

pub fn lookup(book: notebook, id: text) -> Option<buffer>
  for tab in book.tabs
    if tab.id == id then return Option.Some(tab) end if
  end for
  return Option.None
end fn

pub fn forget(book: notebook, id: text)
  let mut next: array<buffer> = []
  for tab in book.tabs
    if tab.id != id then next.push(tab) end if
  end for
  book.tabs = next
end fn

pub fn quote(s: text) -> text
  let item = string_value(s)
  if item.is_error() then return "\"\"" end if
  return to_json(item.unwrap()).unwrap_or("\"\"")
end fn

pub fn problem(id: text, message: text, saving: bool) -> text
  let flag = if saving then "true" else "false" end if
  return "{\"type\":\"error\",\"id\":" + quote(id) + ",\"message\":" + quote(message) + ",\"save\":" + flag + "}"
end fn

fn metadata(tab: buffer) -> text
  return ",\"id\":" + quote(tab.id) + ",\"name\":" + quote(tab.name)
    + ",\"path\":" + quote(tab.path) + ",\"dir\":" + quote(dirname(tab.path))
    + ",\"mode\":" + quote(tab.mode) + ",\"eol\":" + quote(tab.eol)
end fn

pub fn index_fields(tab: buffer, body: text) -> text
  if body.len() > max_index then return ",\"rows\":[],\"partial\":true" end if
  let idx = document_outline(tab.name, body)
  let mut out = ",\"rows\":["
  let mut i = 0
  while i < idx.labels.len() and i < 128
    if i != 0 then out = out + "," end if
    out = out + "[" + quote(idx.labels[i]) + "," + Convert.i32_to_text(idx.lines[i])
      + "," + quote(idx.targets[i]) + "]"
    i = i + 1
  end while
  let partial = if not idx.complete or i < idx.labels.len() then "true" else "false" end if
  return out + "],\"partial\":" + partial
end fn

fn line_ending(body: text) -> text
  let rest = replace(body, "\r\n", "")
  if contains(rest, "\r") then return "Mixed" end if
  if contains(body, "\r\n") then
    if contains(rest, "\n") then return "Mixed" end if
    return "CRLF"
  end if
  return "LF"
end fn

pub fn open_tab(book: notebook, requested: text, heading: text, allow_new: bool) -> text
  let mut path = ""
  if requested != "" then
    if contains(requested, "\\") then return problem("", "Unsupported path separator.", false) end if
    path = absolute(requested)
    for item in book.tabs
      if item.path == path then
        return "{\"type\":\"pick\",\"id\":" + quote(item.id) + ",\"heading\":" + quote(heading) + "}"
      end if
    end for
  end if
  if book.tabs.len() >= 32 then return problem("", "Close an open file before adding another.", false) end if
  book.serial = book.serial + 1
  let id = Convert.i32_to_text(book.serial)
  let tab = buffer { id: id, name: "Untitled " + id, path: path, mode: "Plain text", eol: "LF", document: Option.None }
  let mut body = ""
  if path != "" then
    tab.name = basename(path)
    tab.mode = document_mode(tab.name)
    if tab.mode == "Hivemind" then
      let binary = inspect_hive(path)
      if binary.is_error() then return problem("", binary.unwrap_error(), false) end if
      body = binary.unwrap()
    else
      let doc = if allow_new and not exists(path) then new_editor_document(dirname(path), tab.name)
        else open_editor_document(dirname(path), tab.name) end if
      if doc.is_error() then return problem("", "Cannot open " + tab.name + " (" + doc.unwrap_error() + ").", false) end if
      let file = doc.unwrap()
      if file.content.len() > max_text then return problem("", "Choose a UTF-8 file up to 128 KiB.", false) end if
      tab.path = combine(file.directory, file.name)
      tab.document = Option.Some(file)
      tab.eol = line_ending(file.content)
      body = replace(replace(file.content, "\r\n", "\n"), "\r", "\n")
    end if
  end if
  book.tabs.push(tab)
  let draft = if tab.document.is_some() and not tab.document.unwrap().has_baseline then "true" else "false" end if
  return "{\"type\":\"open\",\"draft\":" + draft + metadata(tab) + ",\"body\":" + quote(body)
    + ",\"heading\":" + quote(heading) + index_fields(tab, body) + "}"
end fn

# Only explicit user clicks may request a sibling note. A note cannot
# authorize creating a file, crossing a directory boundary or opening code.
pub fn follow_note(book: notebook, tab: buffer, target: text) -> text
  let split_at = index_of(target, "#")
  let mut leaf = trim(target)
  let mut heading = ""
  if split_at >= 0 then
    leaf = trim(substring(target, 0, split_at))
    heading = trim(substring(target, split_at + 1, target.len() as i64))
  end if
  if tab.path == "" or leaf == "" or starts_with(leaf, ".") or contains(leaf, "/") or
      contains(leaf, "\\") or contains(leaf, ":") or leaf.len() > 255 then
    return problem(tab.id, "Choose a Markdown note in this file’s folder.", false)
  end if
  if document_mode(leaf) != "Markdown" then leaf = leaf + ".md" end if
  return open_tab(book, combine(dirname(tab.path), leaf), heading, false)
end fn

# Save As is always an exclusive create. A failed save never rebinds the tab.
pub fn save_tab(tab: buffer, body: text, destination: text) -> text
  let mode: i32 = if destination == "" then 0 else 1 end if
  let policy = text_save_policy(tab.mode, document_mode(destination), tab.eol, mode)
  if policy == "binary" then
    return problem(tab.id, "Hivemind is binary source. Text saves are disabled.", true)
  end if
  if policy == "separate" then
    return problem(tab.id, "Mixed line endings. Use Save As to create an LF copy.", true)
  end if
  if policy != "LF" and policy != "CRLF" then return problem(tab.id, "Unsupported line endings.", true) end if
  let bytes = if policy == "CRLF" then replace(body, "\n", "\r\n") else body end if
  if bytes.len() > max_text then return problem(tab.id, "The encoded file exceeds 128 KiB.", true) end if
  let mut selected = tab.document
  if destination != "" then
    if contains(destination, "\\") then return problem(tab.id, "Unsupported file name.", true) end if
    let draft = new_editor_document(dirname(destination), basename(destination))
    if draft.is_error() then return problem(tab.id, "Choose a different folder or file name.", true) end if
    selected = Option.Some(draft.unwrap())
  end if
  if selected.is_none() then return problem(tab.id, "Choose a save destination first.", true) end if
  let edit = edit_document(selected.unwrap(), bytes)
  if edit.is_error() then return problem(tab.id, "Cannot encode this text as UTF-8.", true) end if
  let saved = save_editor_document(edit.unwrap())
  if saved.status != "saved" and saved.status != "unchanged" then
    if destination == "" then tab.document = Option.Some(saved.document) end if
    if saved.status == "outcome_unknown" then
      return "{\"type\":\"error\",\"save\":true,\"uncertain\":true,\"id\":" + quote(tab.id)
        + ",\"message\":\"Save outcome unknown. Verify the file or use Save As with a new name.\"}"
    end if
    if saved.status == "changed" then
      return problem(tab.id, "File changed or already exists. Use Save As with a new name.", true)
    end if
    return problem(tab.id, "Save could not be confirmed (" + saved.status + "). Keep this page open or save a copy.", true)
  end if
  tab.document = Option.Some(saved.document)
  tab.name = saved.document.name
  tab.path = combine(saved.document.directory, tab.name)
  tab.mode = document_mode(tab.name)
  tab.eol = policy
  return "{\"type\":\"saved\"" + metadata(tab) + index_fields(tab, body) + "}"
end fn

pub fn check_tab(tab: buffer) -> text
  if tab.document.is_some() and editor_disk_state(tab.document.unwrap()) != "current" then
    return "{\"type\":\"report\",\"id\":" + quote(tab.id) + ",\"message\":\"The saved source changed. Reopen it before checking.\"}"
  end if
  let report = check_source(tab.path)
  let mut line: i64 = 0
  if tab.document.is_some() and report.offset >= 0 then
    let data = tab.document.unwrap().baseline
    if report.offset <= data.len() then
      line = nil.std.text::count(substring(data, 0, report.offset), "\n") + 1
    end if
  end if
  return "{\"type\":\"report\",\"id\":" + quote(tab.id)
    + ",\"line\":" + Convert.i64_to_text(line) + ",\"message\":" + quote(report.details) + "}"
end fn
