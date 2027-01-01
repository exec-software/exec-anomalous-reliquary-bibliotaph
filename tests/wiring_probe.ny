# Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT

module tests.wiring_probe

import nil.std.core
import nil.std.io
import nil.std.nildata
import anomalous.admission
import anomalous.application
import anomalous.desk
import anomalous.warrant
import anomalous.wiring

const package_id: text = "org.anomalous.bibliotaph"

fn require(ok: bool, reason: text)
  if not ok then panic("Bibliotaph wiring: " + reason) end if
end fn

fn field(row: Value, key: text) -> Value
  return object_get(row, key).unwrap().unwrap()
end fn

fn card(atom: text) -> desk_shape
  return desk_shape { card_id: atom + "-card", atom_id: atom, module_id: package_id + "." + atom,
    package_id: package_id, title: atom, state: "ready", selected: false, staged: false }
end fn

fn endpoint(source: text, atom: text, revision: i64) -> live_port
  let subject = admission_subject {
    principal_id: "reader", session_id: "desktop", actor: actor_person,
    context_id: "notebook", instance_id: atom, target_id: atom + "-card", target_generation: revision
  }
  return live_port { subject: subject, generation: atom + "-generation", declaration: source }
end fn

# Host policy is independent of the declaration. Compatible text ports alone
# do not authorize the flow. The probe never dispatches a manifest verb.
fn approved(atom: text, port: text) -> port_rule
  return port_rule { package_id: package_id, package_version: "v1-rc.1",
    module_id: package_id + "." + atom, port_id: port, capabilities: [] }
end fn

fn connect(live: live_wire, rule: bond_rule, attended: bool) -> bond_result
  let editor = start_admission_session(live.producer.subject, live.producer.generation, "source")
  let reader = start_admission_session(live.consumer.subject, live.consumer.generation, "destination")
  return open_bond(editor, reader, rule, live, 1, 20, attended)
end fn

fn withheld(delivery: wire_delivery)
  require(not is_allowed(delivery.decision.verdict) and delivery.decision.verdict.because != "", "missing refusal")
  require(delivery.value.content == "" and delivery.value.content_type == "" and delivery.value.permille == 0,
    "denial leaked the value")
  require(delivery.origin_atom == "" and delivery.origin_port == "" and delivery.label == "", "denial leaked origin")
end fn

fn exercise(source: text, view: text, output: text, receiver: text, input: text, payload: text)
  let app = open_application(source).unwrap()
  let layout = field(select_view(app, view).unwrap(), "lattice")
  let modules = field(layout, "modules")
  require(nil.std.nildata::size(modules).unwrap() == 2, "unexpected view size")
  require(text_value(array_get(modules, 0).unwrap().unwrap()).unwrap() == package_id + ".editor"
    and text_value(array_get(modules, 1).unwrap().unwrap()).unwrap() == package_id + "." + receiver, "wrong view pair")
  require(compatible_ports(app, package_id + ".editor", output, app, package_id + "." + receiver, input), "incompatible pair")

  let desk = desk_tab { id: "notebook", title: "Notebook", package_id: package_id, application: "Bibliotaph",
    view_id: view, action_id: "", action_title: "", personal: false }
  let strip = add_desk(empty_strip(), desk).unwrap()
  let send = shape_port { atom_id: "editor", port_id: output, direction: "out", content_type: "text/plain" }
  let take = shape_port { atom_id: receiver, port_id: input, direction: "in", content_type: "text/plain" }
  let edge = desk_wire { source_atom: "editor", source_port: output,
    target_atom: receiver, target_port: input, connected: true }
  let placement = inspect_desk(strip, 1, 1, [card("editor"), card(receiver)], [send, take], [edge]).unwrap()
  let live = live_wire { producer: endpoint(source, "editor", 1), consumer: endpoint(source, receiver, 2), desk: placement }
  let policy = bond_rule { producer: approved("editor", output), consumer: approved(receiver, input),
    content_type: "text/plain", label: "private", purpose: view, consequence: consequence_outward }

  let denied = connect(live, policy, false)
  require(not is_allowed(denied.decision.verdict) and not denied.bond.active, "unattended connection")
  withheld(use_value(denied.bond, live, view, 2, true))
  let wrong = approved(receiver, input)
  wrong.package_version = "unapproved"
  let mismatch = bond_rule { producer: approved("editor", output), consumer: wrong,
    content_type: "text/plain", label: "private", purpose: view, consequence: consequence_outward }
  require(not is_allowed(connect(live, mismatch, true).decision.verdict), "substituted receiver version")

  let connection = connect(live, policy, true)
  require(is_allowed(connection.decision.verdict), "approved " + view)
  let bond = connection.bond
  let data = wire_value { content_type: "text/plain", content: payload, permille: 0 }
  require(not is_allowed(emit_value(bond, live, data, 2, false).verdict), "send without attendance")
  require(is_allowed(emit_value(bond, live, data, 3, true).verdict), "send")
  withheld(use_value(bond, live, "publish", 4, true))
  withheld(use_value(bond, live, view, 5, false))
  let received = use_value(bond, live, view, 6, true)
  require(is_allowed(received.decision.verdict) and received.value.content == payload
    and received.value.content_type == "text/plain", "approved value")
  require(received.origin_atom == "editor" and received.origin_port == output and received.label == "private", "origin")
  withheld(use_value(bond, live, view, 7, true))
  require(is_allowed(emit_value(bond, live, data, 8, true).verdict), "queue before revocation")
  require(revoke_bond(bond) and not bond.active and not bond.full and bond.content == "", "clear queued content")
  withheld(use_value(bond, live, view, 9, true))
  require(not is_allowed(emit_value(bond, live, data, 10, true).verdict), "send after revocation")
end fn

fn main() -> i32
  let source = read_text("code/bibliotaph.nildata").unwrap()
  let app = open_application(source).unwrap()
  require(text_value(field(select_view(app, "").unwrap(), "id")).unwrap() == "write", "default view")
  exercise(source, "proof", "draft", "preview", "content", "# Café\n[[Signal]]\n")
  exercise(source, "connect", "links", "neuron", "links", "[[Signal]]\n[[Field notes#Source]]")
  writeln("Dimension preview and Neuron wiring, consent and revocation checks passed.")
  return 0
end fn
