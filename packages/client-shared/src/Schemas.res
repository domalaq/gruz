// Two-sided API boundary schemas powered by Sury (shared across Web & Mobile)

let paymentModelSchema: S.t<Domain.paymentModel> = S.union([
  S.literal(Domain.Safe),
  S.literal(Domain.Free),
])

let verificationStatusSchema: S.t<Domain.verificationStatus> = S.union([
  S.literal(Domain.Unverified),
  S.literal(Domain.DocumentsUploaded),
  S.literal(Domain.UnderReview),
  S.literal(Domain.Verified),
  S.literal(Domain.UpdateRequired),
  S.literal(Domain.Suspended),
  S.literal(Domain.Rejected),
])

let shipmentStageSchema: S.t<Domain.shipmentStage> = S.union([
  S.literal(Domain.Created),
  S.literal(Domain.CarrierFound),
  S.literal(Domain.Agreed),
  S.literal(Domain.DocsInProgress),
  S.literal(Domain.TruckAssigned),
  S.literal(Domain.ArrivedLoading),
  S.literal(Domain.Loaded),
  S.literal(Domain.Departed),
  S.literal(Domain.BorderCrossing),
  S.literal(Domain.InTransit),
  S.literal(Domain.ArrivedUnloading),
  S.literal(Domain.Delivered),
  S.literal(Domain.DocsClosed),
  S.literal(Domain.Paid),
])

let cargoSummarySchema: S.t<Domain.cargoSummary> = S.object((s): Domain.cargoSummary => {
  id: s.field("id", S.string),
  code: s.field("code", S.string),
  origin_city: s.field("origin_city", S.string),
  destination_city: s.field("destination_city", S.string),
  corridor: s.field("corridor", S.string),
  cargo_name: s.field("cargo_name", S.string),
  weight_tons: s.field("weight_tons", S.float),
  body_type: s.field("body_type", S.string),
  price_kzt: s.field("price_kzt", S.int),
  payment_model: s.field("payment_model", paymentModelSchema),
  shipper_name: s.field("shipper_name", S.string),
  shipper_verification: s.field("shipper_verification", verificationStatusSchema),
  is_backhaul: s.field("is_backhaul", S.bool),
})

let cargoListResponseSchema = S.object(s => s.field("items", S.array(cargoSummarySchema)))

let shipmentSummarySchema: S.t<Domain.shipmentSummary> = S.object((s): Domain.shipmentSummary => {
  id: s.field("id", S.string),
  code: s.field("code", S.string),
  origin_city: s.field("origin_city", S.string),
  destination_city: s.field("destination_city", S.string),
  stage: s.field("stage", shipmentStageSchema),
  payment_model: s.field("payment_model", paymentModelSchema),
  agreed_price_kzt: s.field("agreed_price_kzt", S.int),
  platform_fee_kzt: s.field("platform_fee_kzt", S.int),
  carrier_payout_kzt: s.field("carrier_payout_kzt", S.int),
  gps_sharing_enabled: s.field("gps_sharing_enabled", S.bool),
})

let parseCargoJson = (rawJson: string): Domain.cargoSummary =>
  S.parseJsonStringOrThrow(rawJson, cargoSummarySchema)

let parseCargoListJson = (rawJson: string): array<Domain.cargoSummary> =>
  S.parseJsonStringOrThrow(rawJson, cargoListResponseSchema)

let parseShipmentJson = (rawJson: string): Domain.shipmentSummary =>
  S.parseJsonStringOrThrow(rawJson, shipmentSummarySchema)
