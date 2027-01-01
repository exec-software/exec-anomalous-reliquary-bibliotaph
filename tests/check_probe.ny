# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module tests.diagnostics

import compiler_checks
import nil.std.core
import nil.std.io
import nil.std.text
import nil.std.system

fn require(condition: bool, reason: text)
  if not condition then panic(reason) end if
end fn

fn main() -> i32
  let module_path = arg(0)
  let compiler = get_environment_variable("NILCOMPILER").unwrap()
  # A trap compiler would leave a file if inspection spawned a process.
  set_environment_variable("NILCOMPILER", absolute("trap-compiler")).unwrap()
  let preview = inspect_hive(module_path).unwrap()
  require(contains(preview, "Hivemind  /  Read only"), "binary title")
  require(contains(preview, "Module  assistant_graph"), "module header")
  require(contains(preview, "Function  restriction"), "public declaration")
  require(contains(preview, "00000000  11 01"), "hex offset row")
  require(contains(inspect_hive("invalid.hvb").unwrap(), "1 byte"), "malformed stream")
  require(contains(inspect_hive("empty.hvb").unwrap(), "0 bytes"), "empty file")
  require(contains(inspect_hive("truncated.hvb").unwrap(), "12 f4 01"), "incomplete header")
  require(contains(inspect_hive("large.hvb").unwrap(), "first 1,024 bytes"), "preview bound")
  require(inspect_hive("huge.hvb").is_error(), "oversized input")
  require(inspect_hive("link.hvb").is_error(), "symbolic link")
  require(not exists("invoked"), "opening a binary ran the compiler")
  require(not check_source("notes.md").ok and not exists("invoked"), "unsupported document")
  require(not check_source("invalid.hvb").ok and exists("invoked"), "unrecognized report")
  set_environment_variable("NILCOMPILER", absolute("missing-compiler")).unwrap()
  require(not check_source("good.matrix").ok, "missing compiler")
  set_environment_variable("NILCOMPILER", compiler).unwrap()

  require(check_source("-demo $(touch invoked-by-shell).ny").ok, "literal argv path")
  require(not exists("invoked-by-shell") and not exists("ran"), "shell or source executed")
  require(check_source("good.matrix").ok and check_source("good.mat").ok, "Matrix inputs")
  require(check_source("imports.NY").ok, "staged SDK import path")
  require(check_source(module_path).ok, "binary analysis")
  let ny = check_source("bad.ny")
  require(not ny.ok and ny.offset == 44 and starts_with(ny.summary, "Line 4 "), "UTF-8 location")
  require(contains(ny.details, "NIL0002") and contains(ny.details, "missing"), "Ny diagnostic")
  let matrix = check_source("bad.matrix")
  require(not matrix.ok and starts_with(matrix.summary, "Line 1 "), "Matrix location")
  require(contains(matrix.details, "MX0101") and contains(matrix.details, "keyword"), "Matrix hint")
  let hvb = check_source("invalid.hvb")
  require(not hvb.ok and hvb.offset == 0 and contains(hvb.summary, "HV0001"), "Hivemind diagnostic")
  let other = check_source("consumer.ny")
  require(not other.ok and other.offset == -1 and contains(other.details, "broken.ny"), "import location")
  require(not check_source("missing.ny").ok, "missing source")
  writeln("Diagnostics and Hivemind preview checks passed.")
  return 0
end fn
