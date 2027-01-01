# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module plugin_registry

import nil.std.core
import nil.std.io
import nil.std.text
import nil.std.nildata
import anomalous.editor
import documents

# Data-only extensions. A registry entry can describe a local text command.
# It cannot supply a path, a symbol to load, UI code or network access.
fn member_string(row: Value, key: text) -> Option<text>
  let slot = object_get(row, key)
  if slot.is_error() or slot.unwrap().is_none() then return Option.None end if
  let result = text_value(slot.unwrap().unwrap())
  if result.is_error() then return Option.None end if
  return Option.Some(result.unwrap())
end fn

fn legal_name(name: text) -> bool
  if name == "" or name.len() > 48 then return false end if
  for octet in to_bytes(name)
    let n = octet as i32
    if n != 45 and (n < 97 or n > 122) and (n < 48 or n > 57) then return false end if
  end for
  return true
end fn

fn rejected(name: text, reason: text) -> text
  return "{\"id\":" + quote(name) + ",\"error\":" + quote(reason) + "}"
end fn

pub fn command_spec(name: text, source: text, digest: text) -> text
  let bad = rejected(name, "Expected a valid bibliotaph.plugin.v1 command.")
  if not legal_name(name) or source.len() > 4096 then return bad end if
  let parsed = loads(source)
  if parsed.is_error() then return bad end if
  let row = parsed.unwrap()
  if kind(row).unwrap_or("") != "object" or nil.std.nildata::size(row).unwrap_or(-1) != 6 then return bad end if
  if member_string(row, "schema").unwrap_or("") != "bibliotaph.plugin.v1" or
     member_string(row, "id").unwrap_or("") != name then return bad end if
  let title = trim(member_string(row, "title").unwrap_or(""))
  let action = member_string(row, "action").unwrap_or("")
  let before = member_string(row, "before")
  let after = member_string(row, "after")
  if title == "" or title.len() > 80 or contains(title, "\n") or contains(title, "\r") then return bad end if
  if before.is_none() or after.is_none() then return bad end if
  let total = before.unwrap().len() + after.unwrap().len()
  if total > 1024 then return bad end if
  if action == "wrap" or action == "lines" or action == "insert" then
    if total == 0 then return bad end if
  else if action == "uppercase" or action == "lowercase" then
    if total != 0 then return bad end if
  else
    return rejected(name, "Unsupported editor command.")
  end if
  return "{\"id\":" + quote(name) + ",\"title\":" + quote(title) + ",\"action\":" + quote(action)
    + ",\"before\":" + quote(before.unwrap()) + ",\"after\":" + quote(after.unwrap())
    + ",\"revision\":" + quote(digest) + "}"
end fn

fn batch(root: text, issue: text, entries: text) -> text
  return "{\"type\":\"plugins\",\"path\":" + quote(root) + ",\"error\":" + quote(issue) + ",\"items\":[" + entries + "]}"
end fn

# Hold only generation metadata in the host. Read through Dimension so an
# interrupted rewrite or a symlink never becomes a partially parsed command.
pub fn plugin_event(root: text) -> text
  let missing = batch(root, "Choose a readable plugin directory.", "")
  if root == "" or not starts_with(root, "/") then return missing end if
  let checked = inspect_rooted_directory(root)
  if checked.is_error() then return missing end if
  let dir = checked.unwrap()
  let listing = list_verified_rooted_directory(dir.path, dir.identity, "", 64)
  if listing.is_error() then return batch(root, "Cannot scan plugins. Use a directory with up to 64 entries.", "") end if
  let mut entries = ""
  for file in listing.unwrap()
    if file.kind != "file" or not nil.std.text::ends_with(file.name, ".nildata") or starts_with(file.name, ".") then continue end if
    let name = file.name.substr(0, file.name.len() - 8)
    if entries != "" then entries = entries + "," end if
    if not legal_name(name) then
      entries = entries + rejected(name, "Use lowercase letters, digits and hyphens in the filename.")
    else if file.size > 4096 then
      entries = entries + rejected(name, "Plugin exceeds 4 KiB.")
    else
      let doc = open_editor_document(dir.path, file.name)
      if doc.is_error() or doc.unwrap().identity != dir.identity then
        entries = entries + rejected(name, "Could not read this plugin.")
      else
        entries = entries + command_spec(name, doc.unwrap().content, doc.unwrap().digest)
      end if
    end if
  end for
  let final_root = inspect_rooted_directory(root)
  if final_root.is_error() or final_root.unwrap().identity != dir.identity then return missing end if
  return batch(root, "", entries)
end fn
