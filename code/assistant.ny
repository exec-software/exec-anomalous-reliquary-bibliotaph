# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

# A single, selection-only Beholdd turn. Only start() may open a socket.
module assistant

import assistant_graph
import nil.std.core
import nil.std.datetime.std_time
import nil.std.net.socket
import nil.std.nildata
import nil.std.system.environment
import nil.std.text

pub struct Job
  pending: bool
  failed: bool
  message: text
  handle: i64
  deadline: i64
  connected: bool
  request: text
  offset: i64
  received: text
end struct

pub fn idle() -> Job
  return Job {
    pending: false, failed: false, message: "", handle: 0, deadline: 0,
    connected: false, request: "", offset: 0, received: ""
  }
end fn

pub fn model() -> text
  return trim(nil.std.system::get_environment_variable("BIBLIOTAPH_MODEL").unwrap_or(""))
end fn

fn finish(job: Job, failed: bool, message: text) -> Job
  if job.pending then nil.std.net::close(job.handle) end if
  job.pending = false
  job.handle = 0
  job.request = ""
  job.received = ""
  job.failed = failed
  job.message = message
  return job
end fn

pub fn cancel(job: Job) -> Job
  return finish(job, false, "")
end fn

fn quote_json(value: text) -> Result<text, text>
  let item = string_value(value)
  if item.is_error() then return Result.Error("Expected UTF-8 text.") end if
  return to_json(item.unwrap())
end fn

fn prepare(selection: text, name: text, port: i32) -> Result<text, text>
  let issue = assistant_graph::restriction(selection.len(), name.len())
  if issue != "" then return Result.Error(issue) end if
  let excerpt = quote_json(selection)
  let target = quote_json(name)
  if excerpt.is_error() or target.is_error() then
    return Result.Error("Could not encode the selection or model as UTF-8.")
  end if
  let body = assistant_graph::explanation(excerpt.unwrap(), target.unwrap())
  # One non-streaming JSON document over a direct, close-delimited connection.
  return Result.Ok("POST /v1/chat/completions HTTP/1.0\r\nHost: 127.0.0.1:" + Convert.i32_to_text(port) + "\r\n"
    + "Connection: close\r\nContent-Type: application/json\r\nContent-Length: "
    + Convert.i32_to_text(body.len()) + "\r\n\r\n" + body)
end fn

pub fn start(selection: text, name: text) -> Job
  let job = idle()
  let setting = nil.std.system::get_environment_variable("BIBLIOTAPH_PORT").unwrap_or("6768")
  let port = Convert.try_to_i64(setting).unwrap_or(0)
  if port < 1 or port > 65535 then return finish(job, true, "Invalid BIBLIOTAPH_PORT.") end if
  let request = prepare(selection, trim(name), port as i32)
  if request.is_error() then return finish(job, true, request.unwrap_error()) end if
  let socket = nil.std.net::begin_numeric_connect("127.0.0.1", port as i32)
  if socket.is_error() then return finish(job, true, "Local Beholdd is unavailable.") end if
  job.handle = socket.unwrap()
  job.deadline = nil.std.datetime::monotonic_milliseconds() + 60000
  job.request = request.unwrap()
  job.pending = true
  job.message = "Waiting for local Beholdd..."
  return job
end fn

fn field_at(row: Value, key: text) -> Value
  let item = object_get(row, key)
  if item.is_error() then return null_value().unwrap() end if
  return item.unwrap().unwrap_or(null_value().unwrap())
end fn

fn answer(response: text) -> Result<text, text>
  let boundary = index_of(response, "\r\n\r\n") as i32
  if boundary < 0 or boundary > 8192 then return Result.Error("Invalid Beholdd headers.") end if
  let headers = response.substr(0, boundary)
  if not starts_with(headers, "HTTP/1.0 200 ") and not starts_with(headers, "HTTP/1.1 200 ") then
    return Result.Error("Beholdd refused the request. Check the model and service.")
  end if
  let body = response.substr(boundary + 4, response.len() - boundary - 4)
  let fields = split(headers, "\r\n")
  let mut i: i32 = 1
  while i < fields.length()
    let line = to_lower(fields.get(i).unwrap())
    if starts_with(line, "transfer-encoding:") then
      return Result.Error("Expected a non-streaming Beholdd response.")
    end if
    if starts_with(line, "content-length:") then
      let count = trim(line.substr(15, line.len() - 15))
      if Convert.try_to_i64(count).unwrap_or(-1) != body.len() as i64 then
        return Result.Error("Incomplete Beholdd response.")
      end if
    end if
    i = i + 1
  end while
  let parsed = from_json(body)
  if parsed.is_error() then return Result.Error("Invalid Beholdd JSON.") end if
  let first = array_get(field_at(parsed.unwrap(), "choices"), 0)
  if first.is_error() or first.unwrap().is_none() then return Result.Error("No Beholdd reply.") end if
  let message = field_at(first.unwrap().unwrap(), "message")
  let content = text_value(field_at(message, "content")).unwrap_or("")
  if trim(content) == "" then return Result.Error("No text in the Beholdd reply.") end if
  return Result.Ok(content)
end fn

# Advance at most one network operation per frame. A short write or an empty
# read queue is a reason to yield to the editor. No busy waiting or retries.
pub fn poll(job: Job) -> Job
  if not job.pending then return job end if
  if nil.std.datetime::monotonic_milliseconds() >= job.deadline then
    return finish(job, true, "Local Beholdd timed out.")
  end if
  if not job.connected then
    let ready = nil.std.net::poll_connect(job.handle)
    if ready.is_error() then
      # poll_connect consumes the handle on terminal failure.
      job.pending = false
      return finish(job, true, "Check the local Beholdd service and port.")
    end if
    job.connected = ready.unwrap() == 1
    return job
  end if
  if job.request != "" then
    let wrote = nil.std.net::send_some(job.handle, job.request, job.offset)
    if wrote.is_error() then return finish(job, true, "Could not send to Beholdd.") end if
    if wrote.unwrap() > 0 then job.offset = job.offset + wrote.unwrap() end if
    if job.offset == job.request.len() as i64 then job.request = "" end if
    return job
  end if
  let count = nil.std.net::receive(job.handle, 16384)
  if count.is_error() then return finish(job, true, "Could not read from Beholdd.") end if
  if count.unwrap() < 0 then return job end if
  if count.unwrap() > 0 then
    let packet = nil.std.net::received()
    if packet.is_error() then return finish(job, true, "Invalid Beholdd packet.") end if
    if job.received.len() as i64 + count.unwrap() > 65536 then
      return finish(job, true, "Beholdd reply exceeds 64 KiB.")
    end if
    job.received = job.received + packet.unwrap()
    return job
  end if
  let reply = answer(job.received)
  if reply.is_error() then return finish(job, true, reply.unwrap_error()) end if
  return finish(job, false, reply.unwrap())
end fn

pub fn explain(selection: text, name: text) -> Result<text, text>
  let mut job = start(selection, name)
  while job.pending
    job = poll(job)
    if job.pending then nil.std.datetime::sleep(5) end if
  end while
  if job.failed then return Result.Error(job.message) end if
  return Result.Ok(job.message)
end fn
