# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module tests.plugins
import nil.std.core
import nil.std.system
import nil.std.io
import nil.std.text
import nil.std.nildata
import plugin_registry

fn main() -> i32
  let folder = combine(arg(0), "Plugins")
  create_directory_all(folder).unwrap()
  let sample = read_text("plugins/quote.nildata").unwrap()
  let path = combine(folder, "quote.nildata")
  write_text(path, sample).unwrap()
  let original = plugin_event(folder)
  if from_json(original).is_error() or not contains(original, "Quote each line") then panic(original) end if
  write_text(path, replace(sample, "Quote each line", "Fresh operation")).unwrap()
  let changed = plugin_event(folder)
  if changed == original or not contains(changed, "Fresh operation") then panic(changed) end if
  write_text(path, replace(sample, "action is \"lines\"", "action is \"run\"")).unwrap()
  if not contains(plugin_event(folder), "Unsupported") then panic("invalid operation") end if
  if not contains(command_spec("different", sample, "g"), "error") then panic("mismatched id") end if
  write_text(path, "nildata 1\nobject\n").unwrap()
  if not contains(plugin_event(folder), "Expected") then panic("partial revision") end if
  write_text(path, repeat("x", 4097)).unwrap()
  if not contains(plugin_event(folder), "exceeds") then panic("too large") end if
  delete(path).unwrap()
  if not contains(plugin_event(folder), "\"items\":[]") then panic("unload") end if
  writeln("Plugin discovery, changes, validation and removal passed.")
  return 0
end fn
