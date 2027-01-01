# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module tests.guest_host

import nil.std.io
import guest.checks

fn main() -> i32
  let status = check_routes()
  if status != 0 then return status end if
  let saves = check_saves()
  if saves != 0 then return saves end if
  println(connect_target())
  println(proof_target())
  println(mixed_save())
  println(mixed_save_as())
  return 0
end fn
