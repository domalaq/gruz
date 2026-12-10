import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}

pub type BorderBooking {
  BorderBooking(
    id: String,
    shipment_id: String,
    shipment_code: String,
    driver_name: String,
    tractor_plate: String,
    checkpoint: String,
    slot_at: String,
    integration_mode: String,
    handoff_url: Option(String),
    external_ticket_no: Option(String),
    status: String,
    disclaimer: String,
  )
}

pub type CustomsBroker {
  CustomsBroker(
    id: String,
    company_name: String,
    bin_iin: String,
    contact_phone: String,
    email: Option(String),
    checkpoints: List(String),
    corridors: List(String),
    specializations: List(String),
    experience_years: Int,
    license_ref: String,
    rating_avg: Float,
    reviews_count: Int,
    base_fee_kzt: Option(Int),
    verified: Bool,
  )
}

pub type BrokerRequest {
  BrokerRequest(
    id: String,
    shipment_id: String,
    broker_id: String,
    broker_name: String,
    corridor: String,
    notes: Option(String),
    status: String,
    created_at: String,
  )
}

pub type IntlPermit {
  IntlPermit(
    id: String,
    organization_id: String,
    shipment_code: Option(String),
    permit_kind: String,
    corridor: String,
    permit_number: String,
    issuer: String,
    expires_at: String,
    status: String,
  )
}

pub type InsurancePolicy {
  InsurancePolicy(
    id: String,
    shipment_id: String,
    insurer_name: String,
    coverage_type: String,
    cargo_value_kzt: Int,
    premium_kzt: Int,
    status: String,
    policy_number: Option(String),
    valid_until: Option(String),
    legal_disclaimer: String,
  )
}

pub type GpsPing {
  GpsPing(
    id: Int,
    shipment_id: String,
    lat: Float,
    lng: Float,
    speed_kmh: Float,
    source: String,
    location_label: String,
    recorded_at: String,
  )
}

pub type SafeEscrow {
  SafeEscrow(
    id: String,
    shipment_id: String,
    provider_name: String,
    provider_ref: Option(String),
    gross_amount_kzt: Int,
    platform_fee_kzt: Int,
    carrier_payout_kzt: Int,
    prepayment_kzt: Int,
    status: String,
    loading_confirmed_at: Option(String),
    delivery_confirmed_at: Option(String),
    dispute_reason: Option(String),
  )
}

pub type ShipmentLogisticsBundle {
  ShipmentLogisticsBundle(
    shipment_code: String,
    corridor: String,
    gps_sharing_enabled: Bool,
    gps_share_url: Option(String),
    border_bookings: List(BorderBooking),
    broker_requests: List(BrokerRequest),
    insurance_policies: List(InsurancePolicy),
    gps_pings: List(GpsPing),
    safe_escrow: Option(SafeEscrow),
    required_permits: List(String),
  )
}

pub fn border_booking_to_json(b: BorderBooking) -> json.Json {
  json.object([
    #("id", json.string(b.id)),
    #("shipment_id", json.string(b.shipment_id)),
    #("shipment_code", json.string(b.shipment_code)),
    #("driver_name", json.string(b.driver_name)),
    #("tractor_plate", json.string(b.tractor_plate)),
    #("checkpoint", json.string(b.checkpoint)),
    #("slot_at", json.string(b.slot_at)),
    #("integration_mode", json.string(b.integration_mode)),
    #("handoff_url", json.nullable(b.handoff_url, json.string)),
    #("external_ticket_no", json.nullable(b.external_ticket_no, json.string)),
    #("status", json.string(b.status)),
    #("disclaimer", json.string(b.disclaimer)),
  ])
}

pub fn border_booking_decoder() -> decode.Decoder(BorderBooking) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use shipment_code <- decode.field("shipment_code", decode.string)
  use driver_name <- decode.field("driver_name", decode.string)
  use tractor_plate <- decode.field("tractor_plate", decode.string)
  use checkpoint <- decode.field("checkpoint", decode.string)
  use slot_at <- decode.field("slot_at", decode.string)
  use integration_mode <- decode.field("integration_mode", decode.string)
  use handoff_url <- decode.field("handoff_url", decode.optional(decode.string))
  use external_ticket_no <- decode.field(
    "external_ticket_no",
    decode.optional(decode.string),
  )
  use status <- decode.field("status", decode.string)
  use disclaimer <- decode.field("disclaimer", decode.string)
  decode.success(BorderBooking(
    id:,
    shipment_id:,
    shipment_code:,
    driver_name:,
    tractor_plate:,
    checkpoint:,
    slot_at:,
    integration_mode:,
    handoff_url:,
    external_ticket_no:,
    status:,
    disclaimer:,
  ))
}

pub fn customs_broker_to_json(b: CustomsBroker) -> json.Json {
  json.object([
    #("id", json.string(b.id)),
    #("company_name", json.string(b.company_name)),
    #("bin_iin", json.string(b.bin_iin)),
    #("contact_phone", json.string(b.contact_phone)),
    #("email", json.nullable(b.email, json.string)),
    #("checkpoints", json.array(b.checkpoints, json.string)),
    #("corridors", json.array(b.corridors, json.string)),
    #("specializations", json.array(b.specializations, json.string)),
    #("experience_years", json.int(b.experience_years)),
    #("license_ref", json.string(b.license_ref)),
    #("rating_avg", json.float(b.rating_avg)),
    #("reviews_count", json.int(b.reviews_count)),
    #("base_fee_kzt", json.nullable(b.base_fee_kzt, json.int)),
    #("verified", json.bool(b.verified)),
  ])
}

pub fn customs_broker_decoder() -> decode.Decoder(CustomsBroker) {
  use id <- decode.field("id", decode.string)
  use company_name <- decode.field("company_name", decode.string)
  use bin_iin <- decode.field("bin_iin", decode.string)
  use contact_phone <- decode.field("contact_phone", decode.string)
  use email <- decode.field("email", decode.optional(decode.string))
  use checkpoints <- decode.field("checkpoints", decode.list(decode.string))
  use corridors <- decode.field("corridors", decode.list(decode.string))
  use specializations <- decode.field(
    "specializations",
    decode.list(decode.string),
  )
  use experience_years <- decode.field("experience_years", decode.int)
  use license_ref <- decode.field("license_ref", decode.string)
  use rating_avg <- decode.field("rating_avg", decode.float)
  use reviews_count <- decode.field("reviews_count", decode.int)
  use base_fee_kzt <- decode.field("base_fee_kzt", decode.optional(decode.int))
  use verified <- decode.field("verified", decode.bool)
  decode.success(CustomsBroker(
    id:,
    company_name:,
    bin_iin:,
    contact_phone:,
    email:,
    checkpoints:,
    corridors:,
    specializations:,
    experience_years:,
    license_ref:,
    rating_avg:,
    reviews_count:,
    base_fee_kzt:,
    verified:,
  ))
}

pub fn broker_request_to_json(r: BrokerRequest) -> json.Json {
  json.object([
    #("id", json.string(r.id)),
    #("shipment_id", json.string(r.shipment_id)),
    #("broker_id", json.string(r.broker_id)),
    #("broker_name", json.string(r.broker_name)),
    #("corridor", json.string(r.corridor)),
    #("notes", json.nullable(r.notes, json.string)),
    #("status", json.string(r.status)),
    #("created_at", json.string(r.created_at)),
  ])
}

pub fn broker_request_decoder() -> decode.Decoder(BrokerRequest) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use broker_id <- decode.field("broker_id", decode.string)
  use broker_name <- decode.field("broker_name", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use notes <- decode.field("notes", decode.optional(decode.string))
  use status <- decode.field("status", decode.string)
  use created_at <- decode.field("created_at", decode.string)
  decode.success(BrokerRequest(
    id:,
    shipment_id:,
    broker_id:,
    broker_name:,
    corridor:,
    notes:,
    status:,
    created_at:,
  ))
}

pub fn intl_permit_to_json(p: IntlPermit) -> json.Json {
  json.object([
    #("id", json.string(p.id)),
    #("organization_id", json.string(p.organization_id)),
    #("shipment_code", json.nullable(p.shipment_code, json.string)),
    #("permit_kind", json.string(p.permit_kind)),
    #("corridor", json.string(p.corridor)),
    #("permit_number", json.string(p.permit_number)),
    #("issuer", json.string(p.issuer)),
    #("expires_at", json.string(p.expires_at)),
    #("status", json.string(p.status)),
  ])
}

pub fn intl_permit_decoder() -> decode.Decoder(IntlPermit) {
  use id <- decode.field("id", decode.string)
  use organization_id <- decode.field("organization_id", decode.string)
  use shipment_code <- decode.field(
    "shipment_code",
    decode.optional(decode.string),
  )
  use permit_kind <- decode.field("permit_kind", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use permit_number <- decode.field("permit_number", decode.string)
  use issuer <- decode.field("issuer", decode.string)
  use expires_at <- decode.field("expires_at", decode.string)
  use status <- decode.field("status", decode.string)
  decode.success(IntlPermit(
    id:,
    organization_id:,
    shipment_code:,
    permit_kind:,
    corridor:,
    permit_number:,
    issuer:,
    expires_at:,
    status:,
  ))
}

pub fn insurance_policy_to_json(p: InsurancePolicy) -> json.Json {
  json.object([
    #("id", json.string(p.id)),
    #("shipment_id", json.string(p.shipment_id)),
    #("insurer_name", json.string(p.insurer_name)),
    #("coverage_type", json.string(p.coverage_type)),
    #("cargo_value_kzt", json.int(p.cargo_value_kzt)),
    #("premium_kzt", json.int(p.premium_kzt)),
    #("status", json.string(p.status)),
    #("policy_number", json.nullable(p.policy_number, json.string)),
    #("valid_until", json.nullable(p.valid_until, json.string)),
    #("legal_disclaimer", json.string(p.legal_disclaimer)),
  ])
}

pub fn insurance_policy_decoder() -> decode.Decoder(InsurancePolicy) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use insurer_name <- decode.field("insurer_name", decode.string)
  use coverage_type <- decode.field("coverage_type", decode.string)
  use cargo_value_kzt <- decode.field("cargo_value_kzt", decode.int)
  use premium_kzt <- decode.field("premium_kzt", decode.int)
  use status <- decode.field("status", decode.string)
  use policy_number <- decode.field(
    "policy_number",
    decode.optional(decode.string),
  )
  use valid_until <- decode.field("valid_until", decode.optional(decode.string))
  use legal_disclaimer <- decode.field("legal_disclaimer", decode.string)
  decode.success(InsurancePolicy(
    id:,
    shipment_id:,
    insurer_name:,
    coverage_type:,
    cargo_value_kzt:,
    premium_kzt:,
    status:,
    policy_number:,
    valid_until:,
    legal_disclaimer:,
  ))
}

pub fn gps_ping_to_json(g: GpsPing) -> json.Json {
  json.object([
    #("id", json.int(g.id)),
    #("shipment_id", json.string(g.shipment_id)),
    #("lat", json.float(g.lat)),
    #("lng", json.float(g.lng)),
    #("speed_kmh", json.float(g.speed_kmh)),
    #("source", json.string(g.source)),
    #("location_label", json.string(g.location_label)),
    #("recorded_at", json.string(g.recorded_at)),
  ])
}

pub fn gps_ping_decoder() -> decode.Decoder(GpsPing) {
  use id <- decode.field("id", decode.int)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use lat <- decode.field("lat", decode.float)
  use lng <- decode.field("lng", decode.float)
  use speed_kmh <- decode.field("speed_kmh", decode.float)
  use source <- decode.field("source", decode.string)
  use location_label <- decode.field("location_label", decode.string)
  use recorded_at <- decode.field("recorded_at", decode.string)
  decode.success(GpsPing(
    id:,
    shipment_id:,
    lat:,
    lng:,
    speed_kmh:,
    source:,
    location_label:,
    recorded_at:,
  ))
}

pub fn safe_escrow_to_json(e: SafeEscrow) -> json.Json {
  json.object([
    #("id", json.string(e.id)),
    #("shipment_id", json.string(e.shipment_id)),
    #("provider_name", json.string(e.provider_name)),
    #("provider_ref", json.nullable(e.provider_ref, json.string)),
    #("gross_amount_kzt", json.int(e.gross_amount_kzt)),
    #("platform_fee_kzt", json.int(e.platform_fee_kzt)),
    #("carrier_payout_kzt", json.int(e.carrier_payout_kzt)),
    #("prepayment_kzt", json.int(e.prepayment_kzt)),
    #("status", json.string(e.status)),
    #(
      "loading_confirmed_at",
      json.nullable(e.loading_confirmed_at, json.string),
    ),
    #(
      "delivery_confirmed_at",
      json.nullable(e.delivery_confirmed_at, json.string),
    ),
    #("dispute_reason", json.nullable(e.dispute_reason, json.string)),
  ])
}

pub fn safe_escrow_decoder() -> decode.Decoder(SafeEscrow) {
  use id <- decode.field("id", decode.string)
  use shipment_id <- decode.field("shipment_id", decode.string)
  use provider_name <- decode.field("provider_name", decode.string)
  use provider_ref <- decode.field(
    "provider_ref",
    decode.optional(decode.string),
  )
  use gross_amount_kzt <- decode.field("gross_amount_kzt", decode.int)
  use platform_fee_kzt <- decode.field("platform_fee_kzt", decode.int)
  use carrier_payout_kzt <- decode.field("carrier_payout_kzt", decode.int)
  use prepayment_kzt <- decode.field("prepayment_kzt", decode.int)
  use status <- decode.field("status", decode.string)
  use loading_confirmed_at <- decode.field(
    "loading_confirmed_at",
    decode.optional(decode.string),
  )
  use delivery_confirmed_at <- decode.field(
    "delivery_confirmed_at",
    decode.optional(decode.string),
  )
  use dispute_reason <- decode.field(
    "dispute_reason",
    decode.optional(decode.string),
  )
  decode.success(SafeEscrow(
    id:,
    shipment_id:,
    provider_name:,
    provider_ref:,
    gross_amount_kzt:,
    platform_fee_kzt:,
    carrier_payout_kzt:,
    prepayment_kzt:,
    status:,
    loading_confirmed_at:,
    delivery_confirmed_at:,
    dispute_reason:,
  ))
}

pub fn shipment_logistics_bundle_to_json(
  b: ShipmentLogisticsBundle,
) -> json.Json {
  json.object([
    #("shipment_code", json.string(b.shipment_code)),
    #("corridor", json.string(b.corridor)),
    #("gps_sharing_enabled", json.bool(b.gps_sharing_enabled)),
    #("gps_share_url", json.nullable(b.gps_share_url, json.string)),
    #("border_bookings", json.array(b.border_bookings, border_booking_to_json)),
    #("broker_requests", json.array(b.broker_requests, broker_request_to_json)),
    #(
      "insurance_policies",
      json.array(b.insurance_policies, insurance_policy_to_json),
    ),
    #("gps_pings", json.array(b.gps_pings, gps_ping_to_json)),
    #("safe_escrow", json.nullable(b.safe_escrow, safe_escrow_to_json)),
    #("required_permits", json.array(b.required_permits, json.string)),
  ])
}
