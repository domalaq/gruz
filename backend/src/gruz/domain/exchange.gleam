//// Sprint 2 Exchange & Fleet Calendar domain models (Spec Sections 4.2, 4.3, 4.4, 13).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}
import gruz/domain/shipment.{type CargoSummary}
import gruz/domain/verification.{type VerificationStatus}

pub type TruckAvailability {
  TruckAvailability(
    id: String,
    carrier_org_id: String,
    carrier_name: String,
    carrier_verification: VerificationStatus,
    vehicle_id: String,
    vehicle_label: String,
    plate_number: String,
    body_type: String,
    capacity_tons: Float,
    volume_m3: Float,
    location_city: String,
    desired_directions: List(String),
    available_from: String,
    backhaul_ready: Bool,
    status: String,
  )
}

pub type CalendarEntry {
  CalendarEntry(
    id: String,
    vehicle_id: String,
    status: String,
    starts_at: String,
    ends_at: String,
    note: Option(String),
  )
}

pub type MatchedCargo {
  MatchedCargo(
    cargo: CargoSummary,
    match_score: Int,
    distance_to_origin_km: Float,
    reason: String,
  )
}

pub fn truck_encoder(t: TruckAvailability) -> json.Json {
  json.object([
    #("id", json.string(t.id)),
    #("carrier_org_id", json.string(t.carrier_org_id)),
    #("carrier_name", json.string(t.carrier_name)),
    #(
      "carrier_verification",
      json.string(verification.to_string(t.carrier_verification)),
    ),
    #("vehicle_id", json.string(t.vehicle_id)),
    #("vehicle_label", json.string(t.vehicle_label)),
    #("plate_number", json.string(t.plate_number)),
    #("body_type", json.string(t.body_type)),
    #("capacity_tons", json.float(t.capacity_tons)),
    #("volume_m3", json.float(t.volume_m3)),
    #("location_city", json.string(t.location_city)),
    #("desired_directions", json.array(t.desired_directions, json.string)),
    #("available_from", json.string(t.available_from)),
    #("backhaul_ready", json.bool(t.backhaul_ready)),
    #("status", json.string(t.status)),
  ])
}

pub fn truck_decoder() -> decode.Decoder(TruckAvailability) {
  use id <- decode.field("id", decode.string)
  use carrier_org_id <- decode.field("carrier_org_id", decode.string)
  use carrier_name <- decode.field("carrier_name", decode.string)
  use carrier_verification <- decode.field(
    "carrier_verification",
    verification.decoder(),
  )
  use vehicle_id <- decode.field("vehicle_id", decode.string)
  use vehicle_label <- decode.field("vehicle_label", decode.string)
  use plate_number <- decode.field("plate_number", decode.string)
  use body_type <- decode.field("body_type", decode.string)
  use capacity_tons <- decode.field("capacity_tons", decode.float)
  use volume_m3 <- decode.field("volume_m3", decode.float)
  use location_city <- decode.field("location_city", decode.string)
  use desired_directions <- decode.field(
    "desired_directions",
    decode.list(decode.string),
  )
  use available_from <- decode.field("available_from", decode.string)
  use backhaul_ready <- decode.field("backhaul_ready", decode.bool)
  use status <- decode.field("status", decode.string)
  decode.success(TruckAvailability(
    id:,
    carrier_org_id:,
    carrier_name:,
    carrier_verification:,
    vehicle_id:,
    vehicle_label:,
    plate_number:,
    body_type:,
    capacity_tons:,
    volume_m3:,
    location_city:,
    desired_directions:,
    available_from:,
    backhaul_ready:,
    status:,
  ))
}

pub fn calendar_entry_encoder(entry: CalendarEntry) -> json.Json {
  json.object([
    #("id", json.string(entry.id)),
    #("vehicle_id", json.string(entry.vehicle_id)),
    #("status", json.string(entry.status)),
    #("starts_at", json.string(entry.starts_at)),
    #("ends_at", json.string(entry.ends_at)),
    #("note", json.nullable(entry.note, json.string)),
  ])
}

pub fn calendar_entry_decoder() -> decode.Decoder(CalendarEntry) {
  use id <- decode.field("id", decode.string)
  use vehicle_id <- decode.field("vehicle_id", decode.string)
  use status <- decode.field("status", decode.string)
  use starts_at <- decode.field("starts_at", decode.string)
  use ends_at <- decode.field("ends_at", decode.string)
  use note <- decode.field("note", decode.optional(decode.string))
  decode.success(CalendarEntry(
    id:,
    vehicle_id:,
    status:,
    starts_at:,
    ends_at:,
    note:,
  ))
}

pub fn matched_cargo_encoder(m: MatchedCargo) -> json.Json {
  json.object([
    #("cargo", shipment.cargo_summary_encoder(m.cargo)),
    #("match_score", json.int(m.match_score)),
    #("distance_to_origin_km", json.float(m.distance_to_origin_km)),
    #("reason", json.string(m.reason)),
  ])
}
