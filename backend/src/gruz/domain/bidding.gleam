//// Sprint 3 Bidding, Confirmed-Deal Two-Way Ratings & Real-Time Notifications
//// (Spec Sections 16, 17, 21).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}
import gruz/domain/verification.{type VerificationStatus}

pub type CargoBid {
  CargoBid(
    id: String,
    cargo_id: String,
    carrier_org_id: String,
    carrier_name: String,
    carrier_verification: VerificationStatus,
    carrier_rating: Float,
    vehicle_id: Option(String),
    driver_id: Option(String),
    offered_price_kzt: Int,
    estimated_days: Option(Int),
    comment: Option(String),
    status: String,
    created_at: String,
  )
}

pub type ShipmentReview {
  ShipmentReview(
    id: String,
    shipment_id: String,
    reviewer_org_id: String,
    target_org_id: String,
    score: Int,
    comment: Option(String),
    dispute_status: String,
    created_at: String,
  )
}

pub type PlatformNotification {
  PlatformNotification(
    id: String,
    org_id: String,
    kind: String,
    title: String,
    body: String,
    entity_id: Option(String),
    created_at: String,
  )
}

pub fn bid_encoder(b: CargoBid) -> json.Json {
  json.object([
    #("id", json.string(b.id)),
    #("cargo_id", json.string(b.cargo_id)),
    #("carrier_org_id", json.string(b.carrier_org_id)),
    #("carrier_name", json.string(b.carrier_name)),
    #(
      "carrier_verification",
      json.string(verification.to_string(b.carrier_verification)),
    ),
    #("carrier_rating", json.float(b.carrier_rating)),
    #("vehicle_id", json.nullable(b.vehicle_id, json.string)),
    #("driver_id", json.nullable(b.driver_id, json.string)),
    #("offered_price_kzt", json.int(b.offered_price_kzt)),
    #("estimated_days", json.nullable(b.estimated_days, json.int)),
    #("comment", json.nullable(b.comment, json.string)),
    #("status", json.string(b.status)),
    #("created_at", json.string(b.created_at)),
  ])
}

pub fn bid_decoder() -> decode.Decoder(CargoBid) {
  use id <- decode.field("id", decode.string)
  use cargo_id <- decode.field("cargo_id", decode.string)
  use carrier_org_id <- decode.field("carrier_org_id", decode.string)
  use carrier_name <- decode.field("carrier_name", decode.string)
  use carrier_verification <- decode.field(
    "carrier_verification",
    verification.decoder(),
  )
  use carrier_rating <- decode.field("carrier_rating", decode.float)
  use vehicle_id <- decode.field("vehicle_id", decode.optional(decode.string))
  use driver_id <- decode.field("driver_id", decode.optional(decode.string))
  use offered_price_kzt <- decode.field("offered_price_kzt", decode.int)
  use estimated_days <- decode.field(
    "estimated_days",
    decode.optional(decode.int),
  )
  use comment <- decode.field("comment", decode.optional(decode.string))
  use status <- decode.field("status", decode.string)
  use created_at <- decode.field("created_at", decode.string)
  decode.success(CargoBid(
    id:,
    cargo_id:,
    carrier_org_id:,
    carrier_name:,
    carrier_verification:,
    carrier_rating:,
    vehicle_id:,
    driver_id:,
    offered_price_kzt:,
    estimated_days:,
    comment:,
    status:,
    created_at:,
  ))
}

pub fn review_encoder(r: ShipmentReview) -> json.Json {
  json.object([
    #("id", json.string(r.id)),
    #("shipment_id", json.string(r.shipment_id)),
    #("reviewer_org_id", json.string(r.reviewer_org_id)),
    #("target_org_id", json.string(r.target_org_id)),
    #("score", json.int(r.score)),
    #("comment", json.nullable(r.comment, json.string)),
    #("dispute_status", json.string(r.dispute_status)),
    #("created_at", json.string(r.created_at)),
  ])
}

pub fn review_decoder() -> decode.Decoder(ShipmentReview) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use reviewer_org_id <- decode.field("reviewer_org_id", decode.string)
  use target_org_id <- decode.field("target_org_id", decode.string)
  use score <- decode.field("score", decode.int)
  use comment <- decode.field("comment", decode.optional(decode.string))
  use dispute_status <- decode.field("dispute_status", decode.string)
  use created_at <- decode.field("created_at", decode.string)
  decode.success(ShipmentReview(
    id:,
    shipment_id:,
    reviewer_org_id:,
    target_org_id:,
    score:,
    comment:,
    dispute_status:,
    created_at:,
  ))
}

pub fn notification_encoder(n: PlatformNotification) -> json.Json {
  json.object([
    #("id", json.string(n.id)),
    #("org_id", json.string(n.org_id)),
    #("kind", json.string(n.kind)),
    #("title", json.string(n.title)),
    #("body", json.string(n.body)),
    #("entity_id", json.nullable(n.entity_id, json.string)),
    #("created_at", json.string(n.created_at)),
  ])
}

pub fn notification_decoder() -> decode.Decoder(PlatformNotification) {
  use id <- decode.field("id", decode.string)
  use org_id <- decode.field("org_id", decode.string)
  use kind <- decode.field("kind", decode.string)
  use title <- decode.field("title", decode.string)
  use body <- decode.field("body", decode.string)
  use entity_id <- decode.field("entity_id", decode.optional(decode.string))
  use created_at <- decode.field("created_at", decode.string)
  decode.success(PlatformNotification(
    id:,
    org_id:,
    kind:,
    title:,
    body:,
    entity_id:,
    created_at:,
  ))
}
