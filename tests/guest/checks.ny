# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module guest.checks

import guest.routes

# Run identical acceptance and refusal cases on both sides of the ABI.
pub fn check_routes() -> i32
  let write = route_for_view("write")
  let connect = route_for_view("connect")
  let proof = route_for_view("proof")
  if write != 1 then return 1 end if
  if connect != 2 then return 2 end if
  if proof != 3 then return 3 end if
  if route_for_view("unknown") != 0 then return 4 end if
  if route_destination(write, "draft", "text/plain") != "" then return 5 end if
  if route_destination(write, "links", "text/plain") != "" then return 6 end if
  if route_destination(proof, "links", "text/plain") != "" then return 7 end if
  if route_destination(connect, "draft", "text/plain") != "" then return 8 end if
  if route_destination(connect, "links", "text/html") != "" then return 9 end if
  if route_destination(proof, "draft", "text/html") != "" then return 10 end if
  if route_destination(0, "draft", "text/plain") != "" then return 11 end if
  return 0
end fn

pub fn connect_target() -> text
  return route_destination(route_for_view("connect"), "links", "text/plain")
end fn

pub fn proof_target() -> text
  return route_destination(route_for_view("proof"), "draft", "text/plain")
end fn

pub fn check_saves() -> i32
  if text_save_policy("Hivemind", "Markdown", "LF", 1) != "binary" then return 16 end if
  if text_save_policy("Ny", "Hivemind", "Mixed", 0) != "binary" then return 17 end if
  if text_save_policy("Ny", "Ny", "CRLF", 0) != "CRLF" then return 18 end if
  if text_save_policy("Ny", "Markdown", "CRLF", 1) != "CRLF" then return 19 end if
  if text_save_policy("Ny", "Ny", "LF", 0) != "LF" then return 20 end if
  if text_save_policy("Ny", "Ny", "CR", 1) != "unsupported" then return 21 end if
  return 0
end fn

pub fn mixed_save() -> text
  return text_save_policy("Markdown", "Markdown", "Mixed", 0)
end fn

pub fn mixed_save_as() -> text
  return text_save_policy("Markdown", "Markdown", "Mixed", 1)
end fn
