# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module tests.guest_vessel

import anomalous.rite
import guest.checks

fn emit(value: text) -> i32
  if console_write(value) < 1 then return 1 end if
  if console_write("\n") != 1 then return 1 end if
  return 0
end fn

fn main() -> i32
  let status = check_routes()
  if status != 0 then return status end if
  let saves = check_saves()
  if saves != 0 then return saves end if
  if emit(connect_target()) != 0 then return 12 end if
  if emit(proof_target()) != 0 then return 13 end if
  if emit(mixed_save()) != 0 then return 14 end if
  if emit(mixed_save_as()) != 0 then return 15 end if
  return 0
end fn
