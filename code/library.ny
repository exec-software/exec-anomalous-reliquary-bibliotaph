# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module library

import nil.std.core
import nil.std.io
import nil.std.text
import documents
import outline

pub struct library_item
  id: text
  section: text
  directory: text
  identity: text
  name: text
  mode: text
end struct

pub struct catalogue
  directory: text
  identity: text
  entries: array<library_item>
  partial: bool
end struct

pub fn empty_library() -> catalogue
  return catalogue { directory: "", identity: "", entries: [], partial: false }
end fn

fn current_folder(path: text, identity: text) -> bool
  let admitted = inspect_rooted_directory(path)
  if admitted.is_error() then return false end if
  return admitted.unwrap().identity == identity and admitted.unwrap().path == path
end fn

# Match the leaf names accepted by Dimension. Hidden folders are never scanned.
fn visible_name(name: text) -> bool
  if name == "" or name.len() > 255 or starts_with(name, ".") then return false end if
  for octet in to_bytes(name)
    let b = octet as i32
    if b < 32 or b == 47 or b == 58 or b == 92 or b == 127 then return false end if
  end for
  return true
end fn

fn add_pages(shelf: catalogue, owner: RootedDirectory, section: text, rows: array<RootedDirectoryEntry>)
  for row in rows
    if row.kind != "file" or not visible_name(row.name) then continue end if
    let mode = document_mode(row.name)
    if mode == "Plain text" then
      let suffix = to_lower(extension_no_dot(row.name))
      if suffix != "txt" and suffix != "text" then continue end if
    end if
    let limit = if mode == "Hivemind" then 1048576 else max_text end if
    if row.size > limit then
      shelf.partial = true
      continue
    end if
    if shelf.entries.len() >= 256 then
      shelf.partial = true
      return
    end if
    # Bind each choice to its exact name and directory identities. A delayed
    # click after a refresh cannot be redirected to the next item in the list.
    let key = shelf.identity + "/" + owner.identity + "/" + section + "/" + row.name
    let id = sha256_hex(to_bytes(key))
    if id.is_error() then
      shelf.partial = true
      continue
    end if
    shelf.entries.push(library_item {
      id: id.unwrap(), section: section, directory: owner.path, identity: owner.identity,
      name: row.name, mode: mode
    })
  end for
end fn

# Metadata only. The SDK bounds the enumeration itself, sorts by name and
# omits symlinks and special files. Stop at one level of named sections.
pub fn scan_library(path: text) -> Result<catalogue, text>
  let unavailable = "Choose a readable notebook folder."
  if path == "" or contains(path, "\\") then return Result.Error(unavailable) end if
  let admitted = inspect_rooted_directory(absolute(path))
  if admitted.is_error() then return Result.Error(unavailable) end if
  let root = admitted.unwrap()
  let listing = list_verified_rooted_directory(root.path, root.identity, "", 512)
  if listing.is_error() then return Result.Error("Cannot list this folder. Choose a readable folder with at most 512 entries.") end if
  let shelf = catalogue { directory: root.path, identity: root.identity, entries: [], partial: false }
  add_pages(shelf, root, "", listing.unwrap())
  let mut sections = 0
  for row in listing.unwrap()
    if row.kind != "directory" or not visible_name(row.name) then continue end if
    if sections >= 16 or shelf.entries.len() >= 256 then
      shelf.partial = true
      break
    end if
    sections = sections + 1
    let path_to_section = combine(root.path, row.name)
    let folder = inspect_rooted_directory(path_to_section)
    if folder.is_error() or folder.unwrap().path != path_to_section then
      shelf.partial = true
      continue
    end if
    let owner = folder.unwrap()
    let pages = list_verified_rooted_directory(owner.path, owner.identity, "", 256)
    if pages.is_error() then
      shelf.partial = true
    else
      add_pages(shelf, owner, row.name, pages.unwrap())
    end if
  end for
  if not current_folder(root.path, root.identity) then return Result.Error(unavailable) end if
  return Result.Ok(shelf)
end fn

pub fn library_event(shelf: catalogue) -> text
  let mut items = ""
  let mut partial = shelf.partial
  for item in shelf.entries
    let entry = "{\"id\":" + quote(item.id) + ",\"section\":" + quote(item.section)
      + ",\"dir\":" + quote(item.directory) + ",\"name\":" + quote(item.name) + ",\"mode\":" + quote(item.mode) + "}"
    if items.len() + entry.len() > 196608 then
      partial = true
      break
    end if
    if items != "" then items = items + "," end if
    items = items + entry
  end for
  let flag = if partial then "true" else "false" end if
  return "{\"type\":\"library\",\"name\":" + quote(basename(shelf.directory))
    + ",\"dir\":" + quote(shelf.directory) + ",\"partial\":" + flag + ",\"items\":[" + items + "]}"
end fn

pub fn still_current(shelf: catalogue, item: library_item) -> bool
  if not current_folder(shelf.directory, shelf.identity) then return false end if
  return item.section == "" or current_folder(item.directory, item.identity)
end fn

# The page supplies only a catalogue key. Stage the tab until both the
# retained directory and the directory actually admitted by DAK agree.
pub fn open_choice(book: notebook, shelf: catalogue, id: text) -> text
  let stale = "This notebook entry changed. Reopen the folder."
  for item in shelf.entries
    if item.id != id then continue end if
    if not still_current(shelf, item) then return problem("", stale, false) end if
    let staged = empty_notebook()
    staged.serial = book.serial
    for tab in book.tabs
      staged.tabs.push(tab)
    end for
    let event = open_tab(staged, combine(item.directory, item.name), "", false)
    if not still_current(shelf, item) then return problem("", stale, false) end if
    if staged.tabs.len() > book.tabs.len() then
      let added = staged.tabs[book.tabs.len()]
      if added.document.is_some() and added.document.unwrap().identity != item.identity then
        return problem("", stale, false)
      end if
      book.tabs.push(added)
      book.serial = staged.serial
    end if
    return event
  end for
  return problem("", stale, false)
end fn
