# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

import assistant
import nil.std.core
import nil.std.system

fn main() -> i32
  let mode = nil.std.system::arg(0)
  if mode == "bounds" then
    let client = assistant::idle()
    if client.pending or client.failed or client.message != "" then return 1 end if
    if not assistant::start("", "fake").failed then return 2 end if
    if not assistant::start("hello", "   ").failed then return 3 end if
    let mut sample = "x"
    while sample.len() < 8192
      sample = sample + sample
    end while
    if not assistant::start(sample + "x", "fake").failed then return 4 end if
    if not assistant::start("hello", sample).failed then return 5 end if
    println("bounds")
    return 0
  end if
  if mode == "cancel" or mode == "timeout" then
    let job = assistant::start("cancel me", assistant::model())
    if not job.pending then return 6 end if
    if mode == "cancel" then
      let done = assistant::cancel(job)
      if done.pending or done.failed or done.request != "" then return 7 end if
      if assistant::poll(done).message != "" then return 8 end if
    else
      job.deadline = 0
      let expired = assistant::poll(job)
      if expired.pending or not expired.failed or expired.request != "" then return 9 end if
    end if
    println(mode)
    return 0
  end if
  let result = assistant::explain("An \"example\"\n★ \\ end", assistant::model())
  if result.is_error() then
    println("error " + result.unwrap_error())
    return 0
  end if
  println("reply " + result.unwrap())
  return 0
end fn
