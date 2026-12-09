//// Fleet vehicles and drivers domain models (Spec Sections 3.2, 3.3, 13).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}
import gruz/domain/verification.{type VerificationStatus}

pub type Vehicle {
  Vehicle(
    id: String,
    organization_id: String,
    vehicle_kind: String,
    brand_model: String,
    plate_number: String,
    body_type: String,
    capacity_tons: Float,
    volume_m3: Float,
    ownership_basis: String,
    owner_name: String,
    intl_permits: List(String),
    current_status: String,
    verification_status: VerificationStatus,
  )
}

pub type Driver {
  Driver(
    id: String,
    organization_id: String,
    full_name: String,
    iin: String,
    phone: String,
    license_number: String,
    license_categories: List(String),
    license_expires_at: String,
    passport_expires_at: Option(String),
    verification_status: VerificationStatus,
  )
}

pub fn vehicle_encoder(v: Vehicle) -> json.Json {
  json.object([
    #("id", json.string(v.id)),
    #("organization_id", json.string(v.organization_id)),
    #("vehicle_kind", json.string(v.vehicle_kind)),
    #("brand_model", json.string(v.brand_model)),
    #("plate_number", json.string(v.plate_number)),
    #("body_type", json.string(v.body_type)),
    #("capacity_tons", json.float(v.capacity_tons)),
    #("volume_m3", json.float(v.volume_m3)),
    #("ownership_basis", json.string(v.ownership_basis)),
    #("owner_name", json.string(v.owner_name)),
    #("intl_permits", json.array(v.intl_permits, json.string)),
    #("current_status", json.string(v.current_status)),
    #(
      "verification_status",
      json.string(verification.to_string(v.verification_status)),
    ),
  ])
}

pub fn vehicle_decoder() -> decode.Decoder(Vehicle) {
  use id <- decode.field("id", decode.string)
  use organization_id <- decode.field("organization_id", decode.string)
  use vehicle_kind <- decode.field("vehicle_kind", decode.string)
  use brand_model <- decode.field("brand_model", decode.string)
  use plate_number <- decode.field("plate_number", decode.string)
  use body_type <- decode.field("body_type", decode.string)
  use capacity_tons <- decode.field("capacity_tons", decode.float)
  use volume_m3 <- decode.field("volume_m3", decode.float)
  use ownership_basis <- decode.field("ownership_basis", decode.string)
  use owner_name <- decode.field("owner_name", decode.string)
  use intl_permits <- decode.field("intl_permits", decode.list(decode.string))
  use current_status <- decode.field("current_status", decode.string)
  use verification_status <- decode.field(
    "verification_status",
    verification.decoder(),
  )
  decode.success(Vehicle(
    id:,
    organization_id:,
    vehicle_kind:,
    brand_model:,
    plate_number:,
    body_type:,
    capacity_tons:,
    volume_m3:,
    ownership_basis:,
    owner_name:,
    intl_permits:,
    current_status:,
    verification_status:,
  ))
}

pub fn driver_encoder(d: Driver) -> json.Json {
  json.object([
    #("id", json.string(d.id)),
    #("organization_id", json.string(d.organization_id)),
    #("full_name", json.string(d.full_name)),
    #("iin", json.string(d.iin)),
    #("phone", json.string(d.phone)),
    #("license_number", json.string(d.license_number)),
    #("license_categories", json.array(d.license_categories, json.string)),
    #("license_expires_at", json.string(d.license_expires_at)),
    #("passport_expires_at", json.nullable(d.passport_expires_at, json.string)),
    #(
      "verification_status",
      json.string(verification.to_string(d.verification_status)),
    ),
  ])
}

pub fn driver_decoder() -> decode.Decoder(Driver) {
  use id <- decode.field("id", decode.string)
  use organization_id <- decode.field("organization_id", decode.string)
  use full_name <- decode.field("full_name", decode.string)
  use iin <- decode.field("iin", decode.string)
  use phone <- decode.field("phone", decode.string)
  use license_number <- decode.field("license_number", decode.string)
  use license_categories <- decode.field(
    "license_categories",
    decode.list(decode.string),
  )
  use license_expires_at <- decode.field("license_expires_at", decode.string)
  use passport_expires_at <- decode.field(
    "passport_expires_at",
    decode.optional(decode.string),
  )
  use verification_status <- decode.field(
    "verification_status",
    verification.decoder(),
  )
  decode.success(Driver(
    id:,
    organization_id:,
    full_name:,
    iin:,
    phone:,
    license_number:,
    license_categories:,
    license_expires_at:,
    passport_expires_at:,
    verification_status:,
  ))
}
