# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module bibliotaph

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.threading
import nil.std.nildata
import nil.std.ui
import nilwebview
import library
import notebook_search
import plugin_registry
import nil.std.datetime.std_time
import guest.routes
import anomalous.html
import anomalous.folder
import anomalous.application
import documents
import compiler_checks
import assistant

struct desktop
  window: nil.std.ui::Window
  view: html_control
  book: notebook
  shelf: catalogue
  folder: Option<folder_request>
  visible: bool
  quit: bool
  updates: array<text>
  cursor: i32
  operation: i64
  dialog: Option<Widget>
  saving: text
  snapshot: text
  scan: Option<search_session>
  graph: Option<search_session>
  plugin_root: text
  plugins: text
  refresh_at: i64
  request_id: text
  request: Job
end struct

fn has_flow(app: Value, view: text, output: text, receiver: text, input: text) -> bool
  let source = "org.anomalous.bibliotaph.editor"
  let target = "org.anomalous.bibliotaph." + receiver
  if select_view(app, view).is_error() or not compatible_ports(app, source, output, app, target, input) then return false end if
  let producer = plan_port(app, source, output, "desktop", "editor-1")
  let consumer = plan_port(app, target, input, "desktop", receiver + "-1")
  if producer.is_error() or consumer.is_error() or not consumer.unwrap().owner.needs_port then return false end if
  return route_destination(route_for_view(view), output, producer.unwrap().content_type) == receiver + "." + input
end fn

fn validate_package(path: text) -> text
  let source = read_text(path)
  if source.is_error() then return source.unwrap_error() end if
  let app = open_application(source.unwrap())
  if app.is_error() then return app.unwrap_error() end if
  let plan = plan_module(app.unwrap(), "org.anomalous.bibliotaph.editor", "desktop", "editor-1")
  if plan.is_error() then return plan.unwrap_error() end if
  if plan.unwrap().surface != "card" or select_view(app.unwrap(), "write").is_error() then
    return "Expected the Bibliotaph editor card and Write view."
  end if
  if route_for_view("write") != 1 or not has_flow(app.unwrap(), "proof", "draft", "preview", "content") or
      not has_flow(app.unwrap(), "connect", "links", "neuron", "links") then
    return "Expected Bibliotaph's Proof and Neuron card connections."
  end if
  return ""
end fn

fn field_text(value: Value, key: text) -> Option<text>
  let found = object_get(value, key)
  if found.is_error() or found.unwrap().is_none() then return Option.None end if
  let result = text_value(found.unwrap().unwrap())
  if result.is_error() then return Option.None end if
  return Option.Some(result.unwrap())
end fn

fn choose(ui: desktop, id: text, name: text, body: text)
  if ui.dialog.is_some() or ui.folder.is_some() then
    ui.updates.push(problem(id, "Finish the open dialog first.", id != ""))
    return
  end if
  if id == "" and name == "notebook" then
    let request = request_folder(ui.window, "Open notebook folder")
    if request.is_error() then
      ui.updates.push(problem("", request.unwrap_error(), false))
    else
      ui.folder = Option.Some(request.unwrap())
    end if
    return
  end if
  let picked = if id == "" then choose_file(ui.window, "Open a file", "")
    else choose_save_file(ui.window, "Save as a new file", name) end if
  if picked.is_error() then
    ui.updates.push(problem(id, picked.unwrap_error(), id != ""))
    return
  end if
  ui.dialog = Option.Some(picked.unwrap())
  ui.saving = id
  ui.snapshot = body
end fn

fn handle_dialog(ui: desktop, event: nil.std.ui::Event)
  if event.window.handle != ui.window.handle then return end if
  if ui.folder.is_some() then
    let request = ui.folder.unwrap()
    if not event_for(event, request.dialog) then return end if
    let choice = finish_folder(request, event)
    ui.folder = Option.None
    if choice.is_error() then
      ui.updates.push(problem("", choice.unwrap_error(), false))
    else if choice.unwrap().status == "selected" then
      show_library(ui, choice.unwrap().path)
    end if
    return
  end if
  if ui.dialog.is_none() or not event_for(event, ui.dialog.unwrap()) then return end if
  let id = ui.saving
  let body = ui.snapshot
  ui.dialog = Option.None
  ui.saving = ""
  ui.snapshot = ""
  # File choosers return a path or an empty cancellation. The checked
  # bit belongs to yes/no questions and stays false on GTK file picks.
  if event.content == "" then
    ui.updates.push("{\"type\":\"cancelled\",\"id\":" + quote(id) + "}")
  else if id == "" then
    ui.updates.push(open_tab(ui.book, event.content, "", false))
  else
    let doc = lookup(ui.book, id)
    if doc.is_some() then ui.updates.push(save_tab(doc.unwrap(), body, event.content)) end if
  end if
end fn

fn reply(ui: desktop)
  ui.updates.push("{\"type\":\"answer\",\"request\":" + quote(ui.request_id) + ",\"message\":" + quote(ui.request.message) + "}")
end fn

fn show_library(ui: desktop, path: text)
  let scanned = scan_library(path)
  if scanned.is_error() then
    ui.updates.push(problem("", scanned.unwrap_error(), false))
    return
  end if
  ui.scan = Option.None
  ui.graph = Option.None
  ui.shelf = scanned.unwrap()
  ui.updates.push(library_event(ui.shelf))
end fn

fn command(ui: desktop, payload: text)
  let parsed = from_json(payload)
  if parsed.is_error() then return end if
  let item = parsed.unwrap()
  let action = field_text(item, "op").unwrap_or("")
  let id = field_text(item, "id").unwrap_or("")
  let data = field_text(item, "body")
  if data.is_none() then return end if
  let body = data.unwrap()
  let request = field_text(item, "request").unwrap_or("")
  if request.len() > 48 then return end if
  if action == "reload" then ui.refresh_at = 0 ui.plugins = "" return end if
  if action == "stop-search" then ui.scan = Option.None return end if
  if action == "stop-graph" then ui.graph = Option.None return end if
  if action == "graph" then
    ui.graph = Option.Some(start_graph(ui.shelf, ui.book, request))
    return
  end if
  if action == "search" or action == "backlinks" then
    let mut linked = ""
    if action == "backlinks" then
      let origin = lookup(ui.book, id)
      if origin.is_some() and origin.unwrap().mode == "Markdown" then linked = origin.unwrap().path end if
    end if
    ui.scan = Option.Some(start_search(ui.shelf, ui.book, request, body, linked))
    return
  end if
  if action == "folder" then choose(ui, "", "notebook", "") return end if
  if action == "rescan" then
    if ui.shelf.directory != "" then
      show_library(ui, ui.shelf.directory)
    else
      let active = lookup(ui.book, id)
      if active.is_some() and active.unwrap().path != "" then
        show_library(ui, dirname(active.unwrap().path))
      else
        choose(ui, "", "notebook", "")
      end if
    end if
    return
  end if
  if action == "choice" then
    let result = open_choice(ui.book, ui.shelf, body)
    if request == "" then
      ui.updates.push(result)
    else
      ui.updates.push("{\"type\":\"selected\",\"request\":" + quote(request) + ",\"result\":" + result + "}")
    end if
    return
  end if
  if action == "quit" then
    ui.quit = true
    if ui.folder.is_some() then
      # A response may already be queued. Drain its terminal event even
      # when dismissal reports an error. The DAK withholds its path.
      let dismissed = cancel_folder(ui.folder.unwrap())
    end if
    return
  end if
  if action == "open" then choose(ui, "", "", "") return end if
  if action == "new" then ui.updates.push(open_tab(ui.book, "", "", false)) return end if
  if action == "cancel" then ui.request = assistant::cancel(ui.request) return end if
  let doc = lookup(ui.book, id)
  if doc.is_none() then return end if
  let tab = doc.unwrap()
  if action == "close" then
    forget(ui.book, id)
  else if action == "outline" then
    ui.updates.push("{\"type\":\"index\",\"id\":" + quote(id) + index_fields(tab, body) + "}")
  else if action == "follow" then
    ui.updates.push(follow_note(ui.book, tab, body))
  else if action == "save" or action == "saveas" then
    if tab.path == "" or action == "saveas" then
      let name = if tab.path == "" then "Untitled.txt" else tab.name end if
      choose(ui, id, name, body)
    else
      ui.updates.push(save_tab(tab, body, ""))
    end if
  else if action == "check" then
    ui.updates.push(check_tab(tab))
  else if action == "explain" and not ui.request.pending then
    ui.request_id = field_text(item, "request").unwrap_or("")
    ui.request = assistant::start(body, assistant::model())
    if not ui.request.pending then reply(ui) end if
  end if
end fn

fn initial_tabs(ui: desktop)
  let mut i: i64 = 4
  if arg(3) == "read" then ui.updates.push("{\"type\":\"reading\"}") end if
  if i < arg_count() and directory_exists(arg(i)) then
    show_library(ui, arg(i))
    i = i + 1
  end if
  let last = i + 32
  let mut issue = ""
  while i < arg_count() and i < last
    let before = ui.book.tabs.len()
    let result = open_tab(ui.book, arg(i), "", true)
    if ui.book.tabs.len() == before then issue = result else ui.updates.push(result) end if
    i = i + 1
  end while
  if ui.book.tabs.len() == 0 then
    ui.updates.push(open_tab(ui.book, "", "", false))
  else if ui.book.tabs.len() > 1 then
    ui.updates.push("{\"type\":\"pick\",\"id\":" + quote(ui.book.tabs[0].id) + "}")
  end if
  if issue != "" then ui.updates.push(issue) end if
  if i < arg_count() then ui.updates.push(problem("", "Only the first 32 files were considered.", false)) end if
end fn

# Process one bounded slice at a time, preferring direct searches to the
# background graph. No result queue can build up behind a busy surface.
fn pump_desk(ui: desktop)
  let now = nil.std.datetime::monotonic_milliseconds()
  if now >= ui.refresh_at then
    ui.refresh_at = now + 1200
    let snapshot = plugin_event(ui.plugin_root)
    if snapshot != ui.plugins then
      ui.plugins = snapshot
      ui.updates.push(snapshot)
      return
    end if
  end if
  let task = if ui.scan.is_some() then ui.scan else ui.graph end if
  if task.is_none() then return end if
  let live = task.unwrap()
  let event = search_step(live, ui.book)
  if event != "" then ui.updates.push(event) end if
  if not live.pending then
    if live.graph then ui.graph = Option.None else ui.scan = Option.None end if
  end if
end fn

fn pump(ui: desktop, page: text) -> text
  let host = nil.std.ui::poll_event(ui.window)
  if host.is_error() then return host.unwrap_error() end if
  if host.unwrap().is_some() then
    let event = host.unwrap().unwrap()
    if is_close_request(event) then ui.updates.push("{\"type\":\"quit\"}") end if
    if is_dialog_result(event) then handle_dialog(ui, event) end if
  end if
  if ui.quit then return "" end if
  let next = poll_html(ui.view)
  if next.is_error() then return next.unwrap_error() end if
  if next.unwrap().is_some() then
    let event = next.unwrap().unwrap()
    if event.window.handle != ui.view.surface.handle then return "Wrong editor window." end if
    match event.kind
      nilwebview::EventKind.Ready ->
        let loaded = load_document(ui.view, page)
        if loaded.is_error() then return loaded.unwrap_error() end if
        let shown = show_html(ui.view)
        if shown.is_error() then return shown.unwrap_error() end if
      nilwebview::EventKind.NavigationCompleted ->
        if ui.visible then return "Unexpected page load." end if
        ui.visible = true
        initial_tabs(ui)
        let shown = nil.std.ui::show_window(ui.window)
        if shown.is_error() then return shown.unwrap_error() end if
      nilwebview::EventKind.PageMessage ->
        if ui.visible then command(ui, event.payload_json) end if
      nilwebview::EventKind.ScriptCompleted ->
        if event.operation.is_none() or event.operation.unwrap().id != ui.operation or event.payload_json != "true" then
          return "The editor could not accept an update."
        end if
        ui.operation = 0
      nilwebview::EventKind.NavigationRequested ->
        ui.updates.push(problem("", "External navigation is disabled.", false))
      _ -> return "Editor surface failed. " + event.detail
    end match
  end if
  if ui.request.pending then
    ui.request = assistant::poll(ui.request)
    if not ui.request.pending then reply(ui) end if
  end if
  if ui.visible and ui.operation == 0 and ui.updates.len() == 0 then pump_desk(ui) end if
  if ui.visible and ui.operation == 0 and ui.cursor < ui.updates.len() then
    let update = evaluate_function(ui.view.surface, "return receive(" + ui.updates[ui.cursor] + ");")
    if update.is_error() then return update.unwrap_error() end if
    ui.operation = update.unwrap().id
    ui.cursor = ui.cursor + 1
    if ui.cursor == ui.updates.len() then
      ui.updates = []
      ui.cursor = 0
    end if
  end if
  return ""
end fn

fn run(window: nil.std.ui::Window, page: text) -> text
  let slot = create_column(window_root(window))
  if slot.is_error() then return slot.unwrap_error() end if
  let fill = set_expansion(slot.unwrap(), true, true)
  if fill.is_error() then return fill.unwrap_error() end if
  let view = mount_html(arg(0), slot.unwrap())
  if view.is_error() then return view.unwrap_error() end if
  let ui = desktop { window: window, view: view.unwrap(), book: empty_notebook(), shelf: empty_library(), folder: Option.None,
    visible: false, quit: false, updates: [], cursor: 0, operation: 0,
    scan: Option.None, graph: Option.None, plugins: "", refresh_at: 0,
    plugin_root: nil.std.system::get_environment_variable("BIBLIOTAPH_PLUGIN_DIR").unwrap_or(""),
    dialog: Option.None, saving: "", snapshot: "", request_id: "", request: assistant::idle() }
  let mut issue = ""
  while (not ui.quit or ui.folder.is_some()) and issue == ""
    issue = pump(ui, page)
    sleep_ms(10)
  end while
  ui.request = assistant::cancel(ui.request)
  let closed = close_html(ui.view)
  if issue != "" then return issue end if
  if closed.is_error() then return closed.unwrap_error() end if
  return ""
end fn

fn launch() -> text
  if arg_count() < 4 then return "Use the bibliotaph launcher." end if
  let issue = validate_package(arg(1))
  if issue != "" then return issue end if
  let page = read_text(arg(2))
  if page.is_error() then return page.unwrap_error() end if
  let window = nil.std.ui::create_window("Bibliotaph", 1320, 840)
  if window.is_error() then return window.unwrap_error() end if
  let result = run(window.unwrap(), page.unwrap())
  let closed = nil.std.ui::close_window(window.unwrap())
  if result != "" then return result end if
  if closed.is_error() then return closed.unwrap_error() end if
  return ""
end fn

fn main() -> i32
  if arg_count() == 2 and arg(0) == "--check" then
    let report = check_source(arg(1))
    writeln(report.details)
    if report.ok then return 0 end if
    return 1
  end if
  let result = launch()
  if result == "" then return 0 end if
  write_error("Bibliotaph — " + result + "\n")
  return 1
end fn
