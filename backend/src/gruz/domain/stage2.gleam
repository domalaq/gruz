//// Stage 2 domain models: Unified Shipment Card, Per-Shipment Chat, Audit Log,
//// 5-Year Searchable Archive, and Internal Sales CRM (Spec Sections 6, 11, 20, 24).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}
import gruz/domain/bidding.{type ShipmentReview}
import gruz/domain/document.{type DocumentRecord}
import gruz/domain/shipment.{type ShipmentSummary}

pub type ChatMessage {
  ChatMessage(
    id: String,
    shipment_id: String,
    sender_name: String,
    sender_role_label: String,
    message_kind: String,
    body: String,
    attachment_doc_id: Option(String),
    created_at: String,
  )
}

pub type AuditEvent {
  AuditEvent(
    id: Int,
    shipment_id: String,
    actor_label: String,
    event_type: String,
    summary: String,
    created_at: String,
  )
}

pub type UnifiedShipmentCard {
  UnifiedShipmentCard(
    shipment: ShipmentSummary,
    shipper_name: String,
    shipper_bin: String,
    carrier_name: String,
    carrier_bin: String,
    documents: List(DocumentRecord),
    messages: List(ChatMessage),
    audit_log: List(AuditEvent),
    reviews: List(ShipmentReview),
  )
}

pub type ArchiveEntry {
  ArchiveEntry(
    document: DocumentRecord,
    shipment_code: Option(String),
    org_name: String,
    org_bin: String,
    route_label: Option(String),
  )
}

pub type CrmLead {
  CrmLead(
    id: String,
    company_name: String,
    bin_iin: Option(String),
    segment: String,
    industry: String,
    contact_name: String,
    phone: String,
    email: Option(String),
    stage: String,
    manager_name: String,
    proposal_summary: Option(String),
    next_action_at: Option(String),
    created_at: String,
  )
}

pub type CrmActivity {
  CrmActivity(
    id: String,
    lead_id: String,
    activity_kind: String,
    body: String,
    actor_name: String,
    created_at: String,
  )
}

pub fn chat_message_encoder(m: ChatMessage) -> json.Json {
  json.object([
    #("id", json.string(m.id)),
    #("shipment_id", json.string(m.shipment_id)),
    #("sender_name", json.string(m.sender_name)),
    #("sender_role_label", json.string(m.sender_role_label)),
    #("message_kind", json.string(m.message_kind)),
    #("body", json.string(m.body)),
    #("attachment_doc_id", json.nullable(m.attachment_doc_id, json.string)),
    #("created_at", json.string(m.created_at)),
  ])
}

pub fn chat_message_decoder() -> decode.Decoder(ChatMessage) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use sender_name <- decode.field("sender_name", decode.string)
  use sender_role_label <- decode.field("sender_role_label", decode.string)
  use message_kind <- decode.field("message_kind", decode.string)
  use body <- decode.field("body", decode.string)
  use attachment_doc_id <- decode.field(
    "attachment_doc_id",
    decode.optional(decode.string),
  )
  use created_at <- decode.field("created_at", decode.string)
  decode.success(ChatMessage(
    id:,
    shipment_id:,
    sender_name:,
    sender_role_label:,
    message_kind:,
    body:,
    attachment_doc_id:,
    created_at:,
  ))
}

pub fn audit_event_encoder(ev: AuditEvent) -> json.Json {
  json.object([
    #("id", json.int(ev.id)),
    #("shipment_id", json.string(ev.shipment_id)),
    #("actor_label", json.string(ev.actor_label)),
    #("event_type", json.string(ev.event_type)),
    #("summary", json.string(ev.summary)),
    #("created_at", json.string(ev.created_at)),
  ])
}

pub fn audit_event_decoder() -> decode.Decoder(AuditEvent) {
  use id <- decode.field("id", decode.int)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use actor_label <- decode.field("actor_label", decode.string)
  use event_type <- decode.field("event_type", decode.string)
  use summary <- decode.field("summary", decode.string)
  use created_at <- decode.field("created_at", decode.string)
  decode.success(AuditEvent(
    id:,
    shipment_id:,
    actor_label:,
    event_type:,
    summary:,
    created_at:,
  ))
}

pub fn unified_card_encoder(card: UnifiedShipmentCard) -> json.Json {
  json.object([
    #("shipment", shipment.shipment_summary_encoder(card.shipment)),
    #("shipper_name", json.string(card.shipper_name)),
    #("shipper_bin", json.string(card.shipper_bin)),
    #("carrier_name", json.string(card.carrier_name)),
    #("carrier_bin", json.string(card.carrier_bin)),
    #("documents", json.array(card.documents, document.document_encoder)),
    #("messages", json.array(card.messages, chat_message_encoder)),
    #("audit_log", json.array(card.audit_log, audit_event_encoder)),
    #("reviews", json.array(card.reviews, bidding.review_encoder)),
  ])
}

pub fn unified_card_decoder() -> decode.Decoder(UnifiedShipmentCard) {
  use shipment <- decode.field("shipment", shipment.shipment_summary_decoder())
  use shipper_name <- decode.field("shipper_name", decode.string)
  use shipper_bin <- decode.field("shipper_bin", decode.string)
  use carrier_name <- decode.field("carrier_name", decode.string)
  use carrier_bin <- decode.field("carrier_bin", decode.string)
  use documents <- decode.field(
    "documents",
    decode.list(document.document_decoder()),
  )
  use messages <- decode.field("messages", decode.list(chat_message_decoder()))
  use audit_log <- decode.field("audit_log", decode.list(audit_event_decoder()))
  use reviews <- decode.field("reviews", decode.list(bidding.review_decoder()))
  decode.success(UnifiedShipmentCard(
    shipment:,
    shipper_name:,
    shipper_bin:,
    carrier_name:,
    carrier_bin:,
    documents:,
    messages:,
    audit_log:,
    reviews:,
  ))
}

pub fn archive_entry_encoder(entry: ArchiveEntry) -> json.Json {
  json.object([
    #("document", document.document_encoder(entry.document)),
    #("shipment_code", json.nullable(entry.shipment_code, json.string)),
    #("org_name", json.string(entry.org_name)),
    #("org_bin", json.string(entry.org_bin)),
    #("route_label", json.nullable(entry.route_label, json.string)),
  ])
}

pub fn crm_lead_encoder(lead: CrmLead) -> json.Json {
  json.object([
    #("id", json.string(lead.id)),
    #("company_name", json.string(lead.company_name)),
    #("bin_iin", json.nullable(lead.bin_iin, json.string)),
    #("segment", json.string(lead.segment)),
    #("industry", json.string(lead.industry)),
    #("contact_name", json.string(lead.contact_name)),
    #("phone", json.string(lead.phone)),
    #("email", json.nullable(lead.email, json.string)),
    #("stage", json.string(lead.stage)),
    #("manager_name", json.string(lead.manager_name)),
    #("proposal_summary", json.nullable(lead.proposal_summary, json.string)),
    #("next_action_at", json.nullable(lead.next_action_at, json.string)),
    #("created_at", json.string(lead.created_at)),
  ])
}

pub fn crm_lead_decoder() -> decode.Decoder(CrmLead) {
  use id <- decode.field("id", decode.string)
  use company_name <- decode.field("company_name", decode.string)
  use bin_iin <- decode.field("bin_iin", decode.optional(decode.string))
  use segment <- decode.field("segment", decode.string)
  use industry <- decode.field("industry", decode.string)
  use contact_name <- decode.field("contact_name", decode.string)
  use phone <- decode.field("phone", decode.string)
  use email <- decode.field("email", decode.optional(decode.string))
  use stage <- decode.field("stage", decode.string)
  use manager_name <- decode.field("manager_name", decode.string)
  use proposal_summary <- decode.field(
    "proposal_summary",
    decode.optional(decode.string),
  )
  use next_action_at <- decode.field(
    "next_action_at",
    decode.optional(decode.string),
  )
  use created_at <- decode.field("created_at", decode.string)
  decode.success(CrmLead(
    id:,
    company_name:,
    bin_iin:,
    segment:,
    industry:,
    contact_name:,
    phone:,
    email:,
    stage:,
    manager_name:,
    proposal_summary:,
    next_action_at:,
    created_at:,
  ))
}

pub fn crm_activity_encoder(act: CrmActivity) -> json.Json {
  json.object([
    #("id", json.string(act.id)),
    #("lead_id", json.string(act.lead_id)),
    #("activity_kind", json.string(act.activity_kind)),
    #("body", json.string(act.body)),
    #("actor_name", json.string(act.actor_name)),
    #("created_at", json.string(act.created_at)),
  ])
}
