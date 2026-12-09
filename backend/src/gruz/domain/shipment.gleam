//// Core Shipment 14-stage state machine and API contract DTOs (Spec Sections 10 & 20).

import gleam/dynamic/decode
import gleam/json
import gruz/domain/settlement.{type PaymentModel}
import gruz/domain/verification.{type VerificationStatus}

pub type ShipmentStage {
  Created
  CarrierFound
  Agreed
  DocsInProgress
  TruckAssigned
  ArrivedLoading
  Loaded
  Departed
  BorderCrossing
  InTransit
  ArrivedUnloading
  Delivered
  DocsClosed
  Paid
}

pub type TransitionError {
  InvalidStageTransition(from: ShipmentStage, to: ShipmentStage)
  BorderStageNotApplicableForDomestic
}

pub fn stage_to_string(stage: ShipmentStage) -> String {
  case stage {
    Created -> "created"
    CarrierFound -> "carrier_found"
    Agreed -> "agreed"
    DocsInProgress -> "docs_in_progress"
    TruckAssigned -> "truck_assigned"
    ArrivedLoading -> "arrived_loading"
    Loaded -> "loaded"
    Departed -> "departed"
    BorderCrossing -> "border_crossing"
    InTransit -> "in_transit"
    ArrivedUnloading -> "arrived_unloading"
    Delivered -> "delivered"
    DocsClosed -> "docs_closed"
    Paid -> "paid"
  }
}

pub fn stage_from_string(value: String) -> Result(ShipmentStage, Nil) {
  case value {
    "created" -> Ok(Created)
    "carrier_found" -> Ok(CarrierFound)
    "agreed" -> Ok(Agreed)
    "docs_in_progress" -> Ok(DocsInProgress)
    "truck_assigned" -> Ok(TruckAssigned)
    "arrived_loading" -> Ok(ArrivedLoading)
    "loaded" -> Ok(Loaded)
    "departed" -> Ok(Departed)
    "border_crossing" -> Ok(BorderCrossing)
    "in_transit" -> Ok(InTransit)
    "arrived_unloading" -> Ok(ArrivedUnloading)
    "delivered" -> Ok(Delivered)
    "docs_closed" -> Ok(DocsClosed)
    "paid" -> Ok(Paid)
    _ -> Error(Nil)
  }
}

pub fn stage_decoder() -> decode.Decoder(ShipmentStage) {
  use raw <- decode.then(decode.string)
  case stage_from_string(raw) {
    Ok(stage) -> decode.success(stage)
    Error(Nil) -> decode.failure(Created, "ShipmentStage")
  }
}

/// Validates legal forward transitions across the 14-stage shipment lifecycle.
pub fn transition(
  from: ShipmentStage,
  to: ShipmentStage,
  is_international: Bool,
) -> Result(ShipmentStage, TransitionError) {
  case from, to, is_international {
    _, BorderCrossing, False -> Error(BorderStageNotApplicableForDomestic)
    Created, CarrierFound, _ -> Ok(CarrierFound)
    CarrierFound, Agreed, _ -> Ok(Agreed)
    Agreed, DocsInProgress, _ -> Ok(DocsInProgress)
    DocsInProgress, TruckAssigned, _ -> Ok(TruckAssigned)
    TruckAssigned, ArrivedLoading, _ -> Ok(ArrivedLoading)
    ArrivedLoading, Loaded, _ -> Ok(Loaded)
    Loaded, Departed, _ -> Ok(Departed)
    Departed, BorderCrossing, True -> Ok(BorderCrossing)
    Departed, InTransit, False -> Ok(InTransit)
    BorderCrossing, InTransit, True -> Ok(InTransit)
    InTransit, ArrivedUnloading, _ -> Ok(ArrivedUnloading)
    ArrivedUnloading, Delivered, _ -> Ok(Delivered)
    Delivered, DocsClosed, _ -> Ok(DocsClosed)
    DocsClosed, Paid, _ -> Ok(Paid)
    _, _, _ -> Error(InvalidStageTransition(from: from, to: to))
  }
}

pub type CargoSummary {
  CargoSummary(
    id: String,
    code: String,
    origin_city: String,
    destination_city: String,
    corridor: String,
    cargo_name: String,
    weight_tons: Float,
    body_type: String,
    price_kzt: Int,
    payment_model: PaymentModel,
    shipper_name: String,
    shipper_verification: VerificationStatus,
    is_backhaul: Bool,
  )
}

pub type ShipmentSummary {
  ShipmentSummary(
    id: String,
    code: String,
    origin_city: String,
    destination_city: String,
    stage: ShipmentStage,
    payment_model: PaymentModel,
    agreed_price_kzt: Int,
    platform_fee_kzt: Int,
    carrier_payout_kzt: Int,
    gps_sharing_enabled: Bool,
  )
}

pub fn cargo_summary_encoder(cargo: CargoSummary) -> json.Json {
  json.object([
    #("id", json.string(cargo.id)),
    #("code", json.string(cargo.code)),
    #("origin_city", json.string(cargo.origin_city)),
    #("destination_city", json.string(cargo.destination_city)),
    #("corridor", json.string(cargo.corridor)),
    #("cargo_name", json.string(cargo.cargo_name)),
    #("weight_tons", json.float(cargo.weight_tons)),
    #("body_type", json.string(cargo.body_type)),
    #("price_kzt", json.int(cargo.price_kzt)),
    #("payment_model", json.string(settlement.to_string(cargo.payment_model))),
    #("shipper_name", json.string(cargo.shipper_name)),
    #(
      "shipper_verification",
      json.string(verification.to_string(cargo.shipper_verification)),
    ),
    #("is_backhaul", json.bool(cargo.is_backhaul)),
  ])
}

pub fn cargo_summary_decoder() -> decode.Decoder(CargoSummary) {
  use id <- decode.field("id", decode.string)
  use code <- decode.field("code", decode.string)
  use origin_city <- decode.field("origin_city", decode.string)
  use destination_city <- decode.field("destination_city", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use cargo_name <- decode.field("cargo_name", decode.string)
  use weight_tons <- decode.field("weight_tons", decode.float)
  use body_type <- decode.field("body_type", decode.string)
  use price_kzt <- decode.field("price_kzt", decode.int)
  use payment_model <- decode.field("payment_model", settlement.decoder())
  use shipper_name <- decode.field("shipper_name", decode.string)
  use shipper_verification <- decode.field(
    "shipper_verification",
    verification.decoder(),
  )
  use is_backhaul <- decode.field("is_backhaul", decode.bool)
  decode.success(CargoSummary(
    id:,
    code:,
    origin_city:,
    destination_city:,
    corridor:,
    cargo_name:,
    weight_tons:,
    body_type:,
    price_kzt:,
    payment_model:,
    shipper_name:,
    shipper_verification:,
    is_backhaul:,
  ))
}

pub fn shipment_summary_encoder(s: ShipmentSummary) -> json.Json {
  json.object([
    #("id", json.string(s.id)),
    #("code", json.string(s.code)),
    #("origin_city", json.string(s.origin_city)),
    #("destination_city", json.string(s.destination_city)),
    #("stage", json.string(stage_to_string(s.stage))),
    #("payment_model", json.string(settlement.to_string(s.payment_model))),
    #("agreed_price_kzt", json.int(s.agreed_price_kzt)),
    #("platform_fee_kzt", json.int(s.platform_fee_kzt)),
    #("carrier_payout_kzt", json.int(s.carrier_payout_kzt)),
    #("gps_sharing_enabled", json.bool(s.gps_sharing_enabled)),
  ])
}

pub fn shipment_summary_decoder() -> decode.Decoder(ShipmentSummary) {
  use id <- decode.field("id", decode.string)
  use code <- decode.field("code", decode.string)
  use origin_city <- decode.field("origin_city", decode.string)
  use destination_city <- decode.field("destination_city", decode.string)
  use stage <- decode.field("stage", stage_decoder())
  use payment_model <- decode.field("payment_model", settlement.decoder())
  use agreed_price_kzt <- decode.field("agreed_price_kzt", decode.int)
  use platform_fee_kzt <- decode.field("platform_fee_kzt", decode.int)
  use carrier_payout_kzt <- decode.field("carrier_payout_kzt", decode.int)
  use gps_sharing_enabled <- decode.field("gps_sharing_enabled", decode.bool)
  decode.success(ShipmentSummary(
    id:,
    code:,
    origin_city:,
    destination_city:,
    stage:,
    payment_model:,
    agreed_price_kzt:,
    platform_fee_kzt:,
    carrier_payout_kzt:,
    gps_sharing_enabled:,
  ))
}
