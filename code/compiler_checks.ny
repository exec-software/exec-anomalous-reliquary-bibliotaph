# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module compiler_checks

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.system
import nil.std.system.process
import nil.std.text

pub struct check_report
  ok: bool
  summary: text
  details: text
  # Zero-based byte offset in the checked file, never in an imported module.
  offset: i64
end struct

fn unavailable(reason: text) -> check_report
  return check_report { ok: false, summary: reason, details: reason, offset: -1 }
end fn

fn field(row: Value, name: text) -> Value
  let item = object_get(row, name)
  if item.is_error() then return null_value().unwrap() end if
  return item.unwrap().unwrap_or(null_value().unwrap())
end fn

fn label(row: Value, name: text) -> text
  return text_value(field(row, name)).unwrap_or("")
end fn

fn location(content: text, offset: i64) -> text
  if offset < 0 then return "" end if
  if content == "" or offset > content.len() then
    return "Byte " + Convert.i64_to_text(offset) + "  "
  end if
  let prefix = content.substr(0, offset as i32)
  return "Line " + Convert.i64_to_text(nil.std.text::count(prefix, "\n") + 1) + "  "
end fn

fn decode(report: Value, passed: bool, source: text) -> check_report
  let invalid = "Incompatible NIL analysis report."
  let success = bool_value(field(report, "success"))
  let items = field(report, "diagnostics")
  let primary = label(report, "source")
  if label(report, "schema") != "nil.analysis.v1" or primary == ""
      or success.is_error() or success.unwrap_or(false) != passed
      or kind(items).unwrap_or("") != "array" then return unavailable(invalid) end if
  let total = nil.std.nildata::size(items).unwrap_or(-1)
  if total < 0 then return unavailable(invalid) end if
  if total == 0 then
    if not passed then return unavailable("NIL analysis failed without a diagnostic.") end if
    return check_report { ok: true, summary: "No issues found.", details: "No issues found.", offset: -1 }
  end if

  # Read only the active path to translate offsets. Never open files named
  # by compiler messages. Binary input and long files keep byte locations.
  let mut content = ""
  if to_lower(extension_no_dot(source)) != "hvb" then
    let data = read_regular_bytes(source, 1048576)
    if data.is_ok() then content = from_bytes(data.unwrap()) end if
  end if
  let mut result = check_report { ok: passed, summary: "", details: "", offset: -1 }
  let mut i: i64 = 0
  while i < total and i < 12
    let item = array_get(items, i)
    if item.is_error() or item.unwrap().is_none() then return unavailable(invalid) end if
    let row = item.unwrap().unwrap()
    let path = label(row, "path")
    let start = as_i64(field(row, "start")).unwrap_or(-1)
    let message = trim(label(row, "message"))
    let code = label(row, "code")
    let severity = label(row, "severity")
    if message == "" or severity == "" then return unavailable(invalid) end if
    let mut position = ""
    if path == primary then
      position = location(content, start)
      if result.offset < 0 and start >= 0 then result.offset = start end if
    else if path != "" then
      position = basename(path) + "  " + location("", start)
    end if
    let line = position + severity + " " + code + "  " + message
    if i == 0 then
      result.summary = nil.std.text::replace(line, "\n", " ")
    else
      result.details = result.details + "\n"
    end if
    result.details = result.details + line
    let hint = label(row, "hint")
    if hint != "" then result.details = result.details + "\n  " + hint end if
    i = i + 1
  end while
  if total > i then
    result.details = result.details + "\n" + Convert.i64_to_text(total - i) + " more diagnostics."
  end if
  return result
end fn

# The caller prompts for a save before checking a modified document.
# Use a trusted compiler and a separate absolute argv item for the filename.
pub fn check_source(path: text) -> check_report
  let suffix = to_lower(extension_no_dot(path))
  if suffix != "ny" and suffix != "matrix" and suffix != "mat" and suffix != "hvb" then
    return unavailable("Choose a saved Ny, Matrix or Hivemind file.")
  end if
  let compiler = get_environment_variable("NILCOMPILER").unwrap_or("")
  if not is_absolute(compiler) then return unavailable("Set NILCOMPILER to the absolute path of nilcompiler.") end if
  let source = if is_absolute(path) then path else get_current_directory() + "/" + path end if
  let arguments: array<text> = ["--analyze", "--reflection-primary"]
  let imports = get_environment_variable("BIBLIOTAPH_IMPORTS").unwrap_or("")
  if is_absolute(imports) then
    arguments.push("-I")
    arguments.push(imports)
  end if
  arguments.push(source)
  let ran = nil.std.system.process::run(compiler, arguments, 5000)
  if ran.is_error() then return unavailable(ran.unwrap_error()) end if
  let child = ran.unwrap()
  let parsed = from_json(child.stdout)
  if parsed.is_error() then
    let reason = trim(child.stderr)
    if reason != "" then return unavailable(reason) end if
    return unavailable("The compiler returned no readable NIL analysis report.")
  end if
  return decode(parsed.unwrap(), child.exit_code == 0, source)
end fn

# Recognize only leading, short ASCII declaration names from the SDK's
# hive_opcodes.def. Never search for opcodes inside literal data or graphs.
fn hive_declarations(data: array<u8>) -> text
  let mut out = ""
  let mut i = 0
  let mut rows = 0
  while i + 3 <= data.len() and rows < 6
    let op = data[i] as i32
    let mut kind_name = ""
    if op == 0x11 then kind_name = "Module"
    else if op == 0x15 then kind_name = "Import"
    else if op == 0x12 then kind_name = "Function"
    else if op == 0x17 then kind_name = "Struct"
    else break end if
    i = i + 1
    if data[i] as i32 == 0xf4 then i = i + 1 end if
    if i + 2 > data.len() or data[i] as i32 != 1 then break end if
    let n = data[i + 1] as i32
    i = i + 2
    if n == 0 or n > 80 or i + n > data.len() then break end if
    let mut name = ""
    let stop = i + n
    while i < stop
      let octet = data[i] as i32
      if octet < 33 or octet > 126 then return out end if
      name = name + Convert.i32_to_char(octet)
      i = i + 1
    end while
    out = out + "\n" + kind_name + "  " + name
    rows = rows + 1
    if i >= data.len() or data[i] as i32 != 0 then break end if
    i = i + 1
  end while
  return out
end fn

# Opening a binary source never launches a process. The hex dump is a
# bounded presentation, not a text serialization suitable for saving.
pub fn inspect_hive(path: text) -> Result<text, text>
  let loaded = read_regular_bytes(path, 1048576)
  if loaded.is_error() then
    return Result.Error("Choose a readable Hivemind file up to 1 MiB.")
  end if
  let data = loaded.unwrap()
  let mut view = "Hivemind  /  Read only  /  " + Convert.i32_to_text(data.len())
  view = view + (if data.len() == 1 then " byte" else " bytes" end if)
  view = view + hive_declarations(data) + "\n\nOffset    Hexadecimal                                       ASCII"
  let mut row = 0
  while row < data.len() and row < 1024
    let mut hex = ""
    let mut chars = ""
    let mut j = row
    while j < row + 16
      if j < data.len() then
        let octet = data[j] as i32
        hex = hex + Convert.to_hex_padded(octet, 2) + " "
        chars = chars + (if octet >= 32 and octet < 127 then Convert.i32_to_char(octet) else "." end if)
      else
        hex = hex + "   "
      end if
      j = j + 1
    end while
    view = view + "\n" + Convert.to_hex_padded(row, 8) + "  " + hex + "  " + chars
    row = row + 16
  end while
  if data.len() > row then view = view + "\nShowing the first 1,024 bytes." end if
  return Result.Ok(view)
end fn
