# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
module guest.routes

# Pure view policy shared by the desktop and the freestanding Ny vessel.
# Zero is reserved for unrecognized views. Write has no outgoing connection.
pub fn route_for_view(view: text) -> i32
  if view == "write" then return 1 end if
  if view == "connect" then return 2 end if
  if view == "proof" then return 3 end if
  return 0
end fn

# Only the editor publishes here. An empty result denies the delivery.
pub fn route_destination(route: i32, source: text, media: text) -> text
  if media != "text/plain" then return "" end if
  if route == 2 then
    if source == "links" then return "neuron.links" end if
  end if
  if route == 3 then
    if source == "draft" then return "preview.content" end if
  end if
  return ""
end fn

# A mixed-ending file must keep its original bytes until the user explicitly
# chooses a separate destination. The caller handles paths and actual I/O.
# The freestanding SDK lacks the boolean argument conversion routine.
# Use 1 for Save As. All other values take the in-place path.
pub fn text_save_policy(source_mode: text, target_mode: text, endings: text, save_as: i32) -> text
  if source_mode == "Hivemind" then return "binary" end if
  if target_mode == "Hivemind" then return "binary" end if
  if endings == "Mixed" then
    if save_as == 1 then return "LF" end if
    return "separate"
  end if
  if endings == "CRLF" then return "CRLF" end if
  if endings == "LF" then return "LF" end if
  return "unsupported"
end fn
