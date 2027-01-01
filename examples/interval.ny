module interval

import nil.std.core
import nil.std.io

# The first and last timestamps enclose two intervals.
fn mean_interval(first: i32, last: i32) -> i32
  return (last - first) / 2
end fn

fn main() -> i32
  let seconds = mean_interval(0, 24)
  writeln(Convert.i32_to_text(seconds) + " seconds")
  return 0
end fn

# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
