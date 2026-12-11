// Two-sided API boundary schemas powered by Sury (shared across Web & Mobile)

let legalFormSchema: S.t<Domain.legalForm> = S.union([
  S.literal(Domain.Too),
  S.literal(Domain.Ip),
  S.literal(Domain.Ao),
  S.literal(Domain.Individual),
])

let organizationRoleSchema: S.t<Domain.organizationRole> = S.union([
  S.literal(Domain.DirectShipper),
  S.literal(Domain.VehicleOwner),
  S.literal(Domain.TransportCompany),
  S.literal(Domain.FreightForwarder),
  S.literal(Domain.LogisticsIntermediary),
  S.literal(Domain.ShipperRepresentative),
  S.literal(Domain.CustomsBroker),
  S.literal(Domain.InsuranceCompany),
])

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

let organizationSchema: S.t<Domain.organization> = S.object((s): Domain.organization => {
  id: s.field("id", S.string),
  legal_form: s.field("legal_form", legalFormSchema),
  bin_iin: s.field("bin_iin", S.string),
  name: s.field("name", S.string),
  role_type: s.field("role_type", organizationRoleSchema),
  verification_status: s.field("verification_status", verificationStatusSchema),
  verification_note: s.field("verification_note", S.null(S.string)),
})

let userProfileSchema: S.t<Domain.userProfile> = S.object((s): Domain.userProfile => {
  id: s.field("id", S.string),
  organization_id: s.field("organization_id", S.string),
  full_name: s.field("full_name", S.string),
  phone: s.field("phone", S.string),
  email: s.field("email", S.null(S.string)),
  user_role: s.field("user_role", S.string),
})

let authSessionSchema: S.t<Domain.authSession> = S.object((s): Domain.authSession => {
  token: s.field("token", S.string),
  refresh_token: s.field("refresh_token", S.string),
  session_id: s.field("session_id", S.string),
  user: s.field("user", userProfileSchema),
  organization: s.field("organization", organizationSchema),
})

let userSessionInfoSchema: S.t<Domain.userSessionInfo> = S.object((s): Domain.userSessionInfo => {
  id: s.field("id", S.string),
  device_label: s.field("device_label", S.string),
  created_at: s.field("created_at", S.string),
  last_used_at: s.field("last_used_at", S.string),
  revoked: s.field("revoked", S.bool),
})

let userSessionListSchema = S.object(s => s.field("items", S.array(userSessionInfoSchema)))

let otpRequestReceiptSchema: S.t<Domain.otpRequestReceipt> = S.object(
  (s): Domain.otpRequestReceipt => {
    challenge_id: s.field("challenge_id", S.string),
    target: s.field("target", S.string),
    channel: s.field("channel", S.string),
    provider: s.field("provider", S.string),
    expires_in_seconds: s.field("expires_in_seconds", S.int),
    dev_code: s.field("dev_code", S.null(S.string)),
  },
)

let vehicleSchema: S.t<Domain.vehicle> = S.object((s): Domain.vehicle => {
  id: s.field("id", S.string),
  organization_id: s.field("organization_id", S.string),
  vehicle_kind: s.field("vehicle_kind", S.string),
  brand_model: s.field("brand_model", S.string),
  plate_number: s.field("plate_number", S.string),
  body_type: s.field("body_type", S.string),
  capacity_tons: s.field("capacity_tons", S.float),
  volume_m3: s.field("volume_m3", S.float),
  ownership_basis: s.field("ownership_basis", S.string),
  owner_name: s.field("owner_name", S.string),
  intl_permits: s.field("intl_permits", S.array(S.string)),
  current_status: s.field("current_status", S.string),
  verification_status: s.field("verification_status", verificationStatusSchema),
})

let vehicleListSchema = S.object(s => s.field("items", S.array(vehicleSchema)))

let driverSchema: S.t<Domain.driver> = S.object((s): Domain.driver => {
  id: s.field("id", S.string),
  organization_id: s.field("organization_id", S.string),
  full_name: s.field("full_name", S.string),
  iin: s.field("iin", S.string),
  phone: s.field("phone", S.string),
  license_number: s.field("license_number", S.string),
  license_categories: s.field("license_categories", S.array(S.string)),
  license_expires_at: s.field("license_expires_at", S.string),
  passport_expires_at: s.field("passport_expires_at", S.null(S.string)),
  verification_status: s.field("verification_status", verificationStatusSchema),
})

let driverListSchema = S.object(s => s.field("items", S.array(driverSchema)))

let documentSchema: S.t<Domain.documentRecord> = S.object((s): Domain.documentRecord => {
  id: s.field("id", S.string),
  organization_id: s.field("organization_id", S.string),
  category: s.field("category", S.string),
  doc_type: s.field("doc_type", S.string),
  title: s.field("title", S.string),
  s3_bucket: s.field("s3_bucket", S.string),
  s3_key: s.field("s3_key", S.string),
  mime_type: s.field("mime_type", S.string),
  eds_signed: s.field("eds_signed", S.bool),
  expires_at: s.field("expires_at", S.null(S.string)),
  retention_until: s.field("retention_until", S.string),
  legal_hold: s.field("legal_hold", S.bool),
})

let documentListSchema = S.object(s => s.field("items", S.array(documentSchema)))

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

let truckAvailabilitySchema: S.t<Domain.truckAvailability> = S.object((s): Domain.truckAvailability => {
  id: s.field("id", S.string),
  carrier_org_id: s.field("carrier_org_id", S.string),
  carrier_name: s.field("carrier_name", S.string),
  carrier_verification: s.field("carrier_verification", verificationStatusSchema),
  vehicle_id: s.field("vehicle_id", S.string),
  vehicle_label: s.field("vehicle_label", S.string),
  plate_number: s.field("plate_number", S.string),
  body_type: s.field("body_type", S.string),
  capacity_tons: s.field("capacity_tons", S.float),
  volume_m3: s.field("volume_m3", S.float),
  location_city: s.field("location_city", S.string),
  desired_directions: s.field("desired_directions", S.array(S.string)),
  available_from: s.field("available_from", S.string),
  backhaul_ready: s.field("backhaul_ready", S.bool),
  status: s.field("status", S.string),
})

let truckListSchema = S.object(s => s.field("items", S.array(truckAvailabilitySchema)))

let calendarEntrySchema: S.t<Domain.calendarEntry> = S.object((s): Domain.calendarEntry => {
  id: s.field("id", S.string),
  vehicle_id: s.field("vehicle_id", S.string),
  status: s.field("status", S.string),
  starts_at: s.field("starts_at", S.string),
  ends_at: s.field("ends_at", S.string),
  note: s.field("note", S.null(S.string)),
})

let calendarListSchema = S.object(s => s.field("items", S.array(calendarEntrySchema)))

let matchedCargoSchema: S.t<Domain.matchedCargo> = S.object((s): Domain.matchedCargo => {
  cargo: s.field("cargo", cargoSummarySchema),
  match_score: s.field("match_score", S.int),
  distance_to_origin_km: s.field("distance_to_origin_km", S.float),
  reason: s.field("reason", S.string),
})

let matchedCargoListSchema = S.object(s => s.field("items", S.array(matchedCargoSchema)))

let shipmentListSchema = S.object(s => s.field("items", S.array(shipmentSummarySchema)))

let cargoBidSchema: S.t<Domain.cargoBid> = S.object((s): Domain.cargoBid => {
  id: s.field("id", S.string),
  cargo_id: s.field("cargo_id", S.string),
  carrier_org_id: s.field("carrier_org_id", S.string),
  carrier_name: s.field("carrier_name", S.string),
  carrier_verification: s.field("carrier_verification", verificationStatusSchema),
  carrier_rating: s.field("carrier_rating", S.float),
  vehicle_id: s.field("vehicle_id", S.null(S.string)),
  driver_id: s.field("driver_id", S.null(S.string)),
  offered_price_kzt: s.field("offered_price_kzt", S.int),
  estimated_days: s.field("estimated_days", S.null(S.int)),
  comment: s.field("comment", S.null(S.string)),
  status: s.field("status", S.string),
  created_at: s.field("created_at", S.string),
})

let cargoBidListSchema = S.object(s => s.field("items", S.array(cargoBidSchema)))

let shipmentReviewSchema: S.t<Domain.shipmentReview> = S.object((s): Domain.shipmentReview => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  reviewer_org_id: s.field("reviewer_org_id", S.string),
  target_org_id: s.field("target_org_id", S.string),
  score: s.field("score", S.int),
  comment: s.field("comment", S.null(S.string)),
  dispute_status: s.field("dispute_status", S.string),
  created_at: s.field("created_at", S.string),
})

let shipmentReviewListSchema = S.object(s => s.field("items", S.array(shipmentReviewSchema)))

let platformNotificationSchema: S.t<Domain.platformNotification> = S.object(
  (s): Domain.platformNotification => {
    id: s.field("id", S.string),
    org_id: s.field("org_id", S.string),
    kind: s.field("kind", S.string),
    title: s.field("title", S.string),
    body: s.field("body", S.string),
    entity_id: s.field("entity_id", S.null(S.string)),
    created_at: s.field("created_at", S.string),
  },
)

let platformNotificationListSchema = S.object(s =>
  s.field("items", S.array(platformNotificationSchema))
)

let chatMessageSchema: S.t<Domain.chatMessage> = S.object((s): Domain.chatMessage => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  sender_name: s.field("sender_name", S.string),
  sender_role_label: s.field("sender_role_label", S.string),
  message_kind: s.field("message_kind", S.string),
  body: s.field("body", S.string),
  attachment_doc_id: s.field("attachment_doc_id", S.null(S.string)),
  created_at: s.field("created_at", S.string),
})

let auditEventSchema: S.t<Domain.auditEvent> = S.object((s): Domain.auditEvent => {
  id: s.field("id", S.int),
  shipment_id: s.field("shipment_id", S.string),
  actor_label: s.field("actor_label", S.string),
  event_type: s.field("event_type", S.string),
  summary: s.field("summary", S.string),
  created_at: s.field("created_at", S.string),
})

let unifiedCardSchema: S.t<Domain.unifiedShipmentCard> = S.object(
  (s): Domain.unifiedShipmentCard => {
    shipment: s.field("shipment", shipmentSummarySchema),
    shipper_name: s.field("shipper_name", S.string),
    shipper_bin: s.field("shipper_bin", S.string),
    carrier_name: s.field("carrier_name", S.string),
    carrier_bin: s.field("carrier_bin", S.string),
    documents: s.field("documents", S.array(documentSchema)),
    messages: s.field("messages", S.array(chatMessageSchema)),
    audit_log: s.field("audit_log", S.array(auditEventSchema)),
    reviews: s.field("reviews", S.array(shipmentReviewSchema)),
  },
)

let archiveEntrySchema: S.t<Domain.archiveEntry> = S.object((s): Domain.archiveEntry => {
  document: s.field("document", documentSchema),
  shipment_code: s.field("shipment_code", S.null(S.string)),
  org_name: s.field("org_name", S.string),
  org_bin: s.field("org_bin", S.string),
  route_label: s.field("route_label", S.null(S.string)),
})

let archiveListSchema = S.object(s => s.field("items", S.array(archiveEntrySchema)))

let crmLeadSchema: S.t<Domain.crmLead> = S.object((s): Domain.crmLead => {
  id: s.field("id", S.string),
  company_name: s.field("company_name", S.string),
  bin_iin: s.field("bin_iin", S.null(S.string)),
  segment: s.field("segment", S.string),
  industry: s.field("industry", S.string),
  contact_name: s.field("contact_name", S.string),
  phone: s.field("phone", S.string),
  email: s.field("email", S.null(S.string)),
  stage: s.field("stage", S.string),
  manager_name: s.field("manager_name", S.string),
  proposal_summary: s.field("proposal_summary", S.null(S.string)),
  next_action_at: s.field("next_action_at", S.null(S.string)),
  created_at: s.field("created_at", S.string),
})

let crmLeadListSchema = S.object(s => s.field("items", S.array(crmLeadSchema)))

let crmActivitySchema: S.t<Domain.crmActivity> = S.object((s): Domain.crmActivity => {
  id: s.field("id", S.string),
  lead_id: s.field("lead_id", S.string),
  activity_kind: s.field("activity_kind", S.string),
  body: s.field("body", S.string),
  actor_name: s.field("actor_name", S.string),
  created_at: s.field("created_at", S.string),
})

let crmActivityListSchema = S.object(s => s.field("items", S.array(crmActivitySchema)))

let borderBookingSchema: S.t<Domain.borderBooking> = S.object((s): Domain.borderBooking => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  shipment_code: s.field("shipment_code", S.string),
  driver_name: s.field("driver_name", S.string),
  tractor_plate: s.field("tractor_plate", S.string),
  checkpoint: s.field("checkpoint", S.string),
  slot_at: s.field("slot_at", S.string),
  integration_mode: s.field("integration_mode", S.string),
  handoff_url: s.field("handoff_url", S.null(S.string)),
  external_ticket_no: s.field("external_ticket_no", S.null(S.string)),
  status: s.field("status", S.string),
  disclaimer: s.field("disclaimer", S.string),
})

let customsBrokerSchema: S.t<Domain.customsBroker> = S.object((s): Domain.customsBroker => {
  id: s.field("id", S.string),
  company_name: s.field("company_name", S.string),
  bin_iin: s.field("bin_iin", S.string),
  contact_phone: s.field("contact_phone", S.string),
  email: s.field("email", S.null(S.string)),
  checkpoints: s.field("checkpoints", S.array(S.string)),
  corridors: s.field("corridors", S.array(S.string)),
  specializations: s.field("specializations", S.array(S.string)),
  experience_years: s.field("experience_years", S.int),
  license_ref: s.field("license_ref", S.string),
  rating_avg: s.field("rating_avg", S.float),
  reviews_count: s.field("reviews_count", S.int),
  base_fee_kzt: s.field("base_fee_kzt", S.null(S.int)),
  verified: s.field("verified", S.bool),
})

let customsBrokerListSchema = S.object(s => s.field("items", S.array(customsBrokerSchema)))

let brokerRequestSchema: S.t<Domain.brokerRequest> = S.object((s): Domain.brokerRequest => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  broker_id: s.field("broker_id", S.string),
  broker_name: s.field("broker_name", S.string),
  corridor: s.field("corridor", S.string),
  notes: s.field("notes", S.null(S.string)),
  status: s.field("status", S.string),
  created_at: s.field("created_at", S.string),
})

let intlPermitSchema: S.t<Domain.intlPermit> = S.object((s): Domain.intlPermit => {
  id: s.field("id", S.string),
  organization_id: s.field("organization_id", S.string),
  shipment_code: s.field("shipment_code", S.null(S.string)),
  permit_kind: s.field("permit_kind", S.string),
  corridor: s.field("corridor", S.string),
  permit_number: s.field("permit_number", S.string),
  issuer: s.field("issuer", S.string),
  expires_at: s.field("expires_at", S.string),
  status: s.field("status", S.string),
})

let intlPermitListSchema = S.object(s => s.field("items", S.array(intlPermitSchema)))

let insurancePolicySchema: S.t<Domain.insurancePolicy> = S.object((s): Domain.insurancePolicy => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  insurer_name: s.field("insurer_name", S.string),
  coverage_type: s.field("coverage_type", S.string),
  cargo_value_kzt: s.field("cargo_value_kzt", S.int),
  premium_kzt: s.field("premium_kzt", S.int),
  status: s.field("status", S.string),
  policy_number: s.field("policy_number", S.null(S.string)),
  valid_until: s.field("valid_until", S.null(S.string)),
  legal_disclaimer: s.field("legal_disclaimer", S.string),
})

let gpsPingSchema: S.t<Domain.gpsPing> = S.object((s): Domain.gpsPing => {
  id: s.field("id", S.int),
  shipment_id: s.field("shipment_id", S.string),
  lat: s.field("lat", S.float),
  lng: s.field("lng", S.float),
  speed_kmh: s.field("speed_kmh", S.float),
  source: s.field("source", S.string),
  location_label: s.field("location_label", S.string),
  recorded_at: s.field("recorded_at", S.string),
})

let safeEscrowSchema: S.t<Domain.safeEscrow> = S.object((s): Domain.safeEscrow => {
  id: s.field("id", S.string),
  shipment_id: s.field("shipment_id", S.string),
  provider_name: s.field("provider_name", S.string),
  provider_ref: s.field("provider_ref", S.null(S.string)),
  gross_amount_kzt: s.field("gross_amount_kzt", S.int),
  platform_fee_kzt: s.field("platform_fee_kzt", S.int),
  carrier_payout_kzt: s.field("carrier_payout_kzt", S.int),
  prepayment_kzt: s.field("prepayment_kzt", S.int),
  status: s.field("status", S.string),
  loading_confirmed_at: s.field("loading_confirmed_at", S.null(S.string)),
  delivery_confirmed_at: s.field("delivery_confirmed_at", S.null(S.string)),
  dispute_reason: s.field("dispute_reason", S.null(S.string)),
})

let shipmentLogisticsBundleSchema: S.t<Domain.shipmentLogisticsBundle> = S.object(
  (s): Domain.shipmentLogisticsBundle => {
    shipment_code: s.field("shipment_code", S.string),
    corridor: s.field("corridor", S.string),
    gps_sharing_enabled: s.field("gps_sharing_enabled", S.bool),
    gps_share_url: s.field("gps_share_url", S.null(S.string)),
    border_bookings: s.field("border_bookings", S.array(borderBookingSchema)),
    broker_requests: s.field("broker_requests", S.array(brokerRequestSchema)),
    insurance_policies: s.field("insurance_policies", S.array(insurancePolicySchema)),
    gps_pings: s.field("gps_pings", S.array(gpsPingSchema)),
    safe_escrow: s.field("safe_escrow", S.null(safeEscrowSchema)),
    required_permits: s.field("required_permits", S.array(S.string)),
  },
)

let aiParsedCargoSchema: S.t<Domain.aiParsedCargo> = S.object((s): Domain.aiParsedCargo => {
  raw_text: s.field("raw_text", S.string),
  origin_city: s.field("origin_city", S.string),
  destination_city: s.field("destination_city", S.string),
  corridor: s.field("corridor", S.string),
  cargo_name: s.field("cargo_name", S.string),
  weight_tons: s.field("weight_tons", S.float),
  body_type: s.field("body_type", S.string),
  load_date: s.field("load_date", S.string),
  estimated_price_kzt: s.field("estimated_price_kzt", S.int),
  confidence: s.field("confidence", S.float),
  assistant_notes: s.field("assistant_notes", S.string),
  price_disclaimer: s.field("price_disclaimer", S.string),
})

let aiPriceEstimateSchema: S.t<Domain.aiPriceEstimate> = S.object((s): Domain.aiPriceEstimate => {
  origin_city: s.field("origin_city", S.string),
  destination_city: s.field("destination_city", S.string),
  corridor: s.field("corridor", S.string),
  distance_km: s.field("distance_km", S.int),
  min_kzt: s.field("min_kzt", S.int),
  recommended_kzt: s.field("recommended_kzt", S.int),
  max_kzt: s.field("max_kzt", S.int),
  seasonality_note: s.field("seasonality_note", S.string),
  backhaul_discount_applied: s.field("backhaul_discount_applied", S.bool),
  factors: s.field("factors", S.array(S.string)),
  disclaimer: s.field("disclaimer", S.string),
})

let aiDocCheckItemSchema: S.t<Domain.aiDocCheckItem> = S.object((s): Domain.aiDocCheckItem => {
  check_code: s.field("check_code", S.string),
  title: s.field("title", S.string),
  status: s.field("status", S.string),
  detail: s.field("detail", S.string),
})

let aiDocCheckReportSchema: S.t<Domain.aiDocCheckReport> = S.object(
  (s): Domain.aiDocCheckReport => {
    shipment_code: s.field("shipment_code", S.string),
    overall_status: s.field("overall_status", S.string),
    score_pct: s.field("score_pct", S.int),
    items: s.field("items", S.array(aiDocCheckItemSchema)),
    human_review_disclaimer: s.field("human_review_disclaimer", S.string),
  },
)

let aiAssistantReplySchema: S.t<Domain.aiAssistantReply> = S.object(
  (s): Domain.aiAssistantReply => {
    answer: s.field("answer", S.string),
    suggested_actions: s.field("suggested_actions", S.array(S.string)),
    corridor_hint: s.field("corridor_hint", S.null(S.string)),
  },
)

let warehouseSlotSchema: S.t<Domain.warehouseSlot> = S.object((s): Domain.warehouseSlot => {
  id: s.field("id", S.string),
  warehouse_name: s.field("warehouse_name", S.string),
  city: s.field("city", S.string),
  dock_gate: s.field("dock_gate", S.string),
  slot_date: s.field("slot_date", S.string),
  time_window: s.field("time_window", S.string),
  shipment_code: s.field("shipment_code", S.null(S.string)),
  status: s.field("status", S.string),
})

let warehouseSlotListSchema = S.object(s => s.field("items", S.array(warehouseSlotSchema)))

let roadsideServiceSchema: S.t<Domain.roadsideService> = S.object((s): Domain.roadsideService => {
  id: s.field("id", S.string),
  name: s.field("name", S.string),
  category: s.field("category", S.string),
  corridor: s.field("corridor", S.string),
  highway_km: s.field("highway_km", S.string),
  phone: s.field("phone", S.string),
  open_24h: s.field("open_24h", S.bool),
  partner_perk: s.field("partner_perk", S.null(S.string)),
  lat: s.field("lat", S.float),
  lng: s.field("lng", S.float),
  rating_avg: s.field("rating_avg", S.float),
})

let roadsideServiceListSchema = S.object(s => s.field("items", S.array(roadsideServiceSchema)))

let corridorStatSchema: S.t<Domain.corridorStat> = S.object((s): Domain.corridorStat => {
  corridor: s.field("corridor", S.string),
  shipments_count: s.field("shipments_count", S.int),
  total_kzt: s.field("total_kzt", S.int),
  avg_kzt: s.field("avg_kzt", S.int),
})

let carrierRankSchema: S.t<Domain.carrierRank> = S.object((s): Domain.carrierRank => {
  carrier_name: s.field("carrier_name", S.string),
  trips_count: s.field("trips_count", S.int),
  on_time_pct: s.field("on_time_pct", S.int),
  avg_price_kzt: s.field("avg_price_kzt", S.int),
})

let monthlySpendSchema: S.t<Domain.monthlySpend> = S.object((s): Domain.monthlySpend => {
  month: s.field("month", S.string),
  total_kzt: s.field("total_kzt", S.int),
  trips_count: s.field("trips_count", S.int),
})

let corporateAnalyticsSchema: S.t<Domain.corporateAnalytics> = S.object(
  (s): Domain.corporateAnalytics => {
    total_shipments: s.field("total_shipments", S.int),
    active_shipments: s.field("active_shipments", S.int),
    delivered_shipments: s.field("delivered_shipments", S.int),
    total_spend_kzt: s.field("total_spend_kzt", S.int),
    avg_price_kzt: s.field("avg_price_kzt", S.int),
    safe_share_pct: s.field("safe_share_pct", S.int),
    on_time_rate_pct: s.field("on_time_rate_pct", S.int),
    corridor_breakdown: s.field("corridor_breakdown", S.array(corridorStatSchema)),
    carrier_ranking: s.field("carrier_ranking", S.array(carrierRankSchema)),
    monthly_spend: s.field("monthly_spend", S.array(monthlySpendSchema)),
  },
)

let parseAuthSessionJson = (rawJson: string): Domain.authSession =>
  S.parseJsonStringOrThrow(rawJson, authSessionSchema)

let parseUserSessionJson = (rawJson: string): Domain.userSessionInfo =>
  S.parseJsonStringOrThrow(rawJson, userSessionInfoSchema)

let parseUserSessionListJson = (rawJson: string): array<Domain.userSessionInfo> =>
  S.parseJsonStringOrThrow(rawJson, userSessionListSchema)

let parseOtpReceiptJson = (rawJson: string): Domain.otpRequestReceipt =>
  S.parseJsonStringOrThrow(rawJson, otpRequestReceiptSchema)

let parseOrganizationJson = (rawJson: string): Domain.organization =>
  S.parseJsonStringOrThrow(rawJson, organizationSchema)

let parseVehicleJson = (rawJson: string): Domain.vehicle =>
  S.parseJsonStringOrThrow(rawJson, vehicleSchema)

let parseVehicleListJson = (rawJson: string): array<Domain.vehicle> =>
  S.parseJsonStringOrThrow(rawJson, vehicleListSchema)

let parseDriverJson = (rawJson: string): Domain.driver =>
  S.parseJsonStringOrThrow(rawJson, driverSchema)

let parseDriverListJson = (rawJson: string): array<Domain.driver> =>
  S.parseJsonStringOrThrow(rawJson, driverListSchema)

let parseDocumentJson = (rawJson: string): Domain.documentRecord =>
  S.parseJsonStringOrThrow(rawJson, documentSchema)

let parseDocumentListJson = (rawJson: string): array<Domain.documentRecord> =>
  S.parseJsonStringOrThrow(rawJson, documentListSchema)

let parseCargoJson = (rawJson: string): Domain.cargoSummary =>
  S.parseJsonStringOrThrow(rawJson, cargoSummarySchema)

let parseCargoListJson = (rawJson: string): array<Domain.cargoSummary> =>
  S.parseJsonStringOrThrow(rawJson, cargoListResponseSchema)

let parseShipmentJson = (rawJson: string): Domain.shipmentSummary =>
  S.parseJsonStringOrThrow(rawJson, shipmentSummarySchema)

let parseTruckJson = (rawJson: string): Domain.truckAvailability =>
  S.parseJsonStringOrThrow(rawJson, truckAvailabilitySchema)

let parseTruckListJson = (rawJson: string): array<Domain.truckAvailability> =>
  S.parseJsonStringOrThrow(rawJson, truckListSchema)

let parseCalendarEntryJson = (rawJson: string): Domain.calendarEntry =>
  S.parseJsonStringOrThrow(rawJson, calendarEntrySchema)

let parseCalendarListJson = (rawJson: string): array<Domain.calendarEntry> =>
  S.parseJsonStringOrThrow(rawJson, calendarListSchema)

let parseMatchedCargoListJson = (rawJson: string): array<Domain.matchedCargo> =>
  S.parseJsonStringOrThrow(rawJson, matchedCargoListSchema)

let parseShipmentListJson = (rawJson: string): array<Domain.shipmentSummary> =>
  S.parseJsonStringOrThrow(rawJson, shipmentListSchema)

let parseBidJson = (rawJson: string): Domain.cargoBid =>
  S.parseJsonStringOrThrow(rawJson, cargoBidSchema)

let parseBidListJson = (rawJson: string): array<Domain.cargoBid> =>
  S.parseJsonStringOrThrow(rawJson, cargoBidListSchema)

let parseReviewJson = (rawJson: string): Domain.shipmentReview =>
  S.parseJsonStringOrThrow(rawJson, shipmentReviewSchema)

let parseReviewListJson = (rawJson: string): array<Domain.shipmentReview> =>
  S.parseJsonStringOrThrow(rawJson, shipmentReviewListSchema)

let parseNotificationJson = (rawJson: string): Domain.platformNotification =>
  S.parseJsonStringOrThrow(rawJson, platformNotificationSchema)

let parseNotificationListJson = (rawJson: string): array<Domain.platformNotification> =>
  S.parseJsonStringOrThrow(rawJson, platformNotificationListSchema)

let parseChatMessageJson = (rawJson: string): Domain.chatMessage =>
  S.parseJsonStringOrThrow(rawJson, chatMessageSchema)

let parseAuditEventJson = (rawJson: string): Domain.auditEvent =>
  S.parseJsonStringOrThrow(rawJson, auditEventSchema)

let parseUnifiedCardJson = (rawJson: string): Domain.unifiedShipmentCard =>
  S.parseJsonStringOrThrow(rawJson, unifiedCardSchema)

let parseArchiveListJson = (rawJson: string): array<Domain.archiveEntry> =>
  S.parseJsonStringOrThrow(rawJson, archiveListSchema)

let parseCrmLeadJson = (rawJson: string): Domain.crmLead =>
  S.parseJsonStringOrThrow(rawJson, crmLeadSchema)

let parseCrmLeadListJson = (rawJson: string): array<Domain.crmLead> =>
  S.parseJsonStringOrThrow(rawJson, crmLeadListSchema)

let parseCrmActivityListJson = (rawJson: string): array<Domain.crmActivity> =>
  S.parseJsonStringOrThrow(rawJson, crmActivityListSchema)

let parseBorderBookingJson = (rawJson: string): Domain.borderBooking =>
  S.parseJsonStringOrThrow(rawJson, borderBookingSchema)

let parseCustomsBrokerJson = (rawJson: string): Domain.customsBroker =>
  S.parseJsonStringOrThrow(rawJson, customsBrokerSchema)

let parseCustomsBrokerListJson = (rawJson: string): array<Domain.customsBroker> =>
  S.parseJsonStringOrThrow(rawJson, customsBrokerListSchema)

let parseIntlPermitJson = (rawJson: string): Domain.intlPermit =>
  S.parseJsonStringOrThrow(rawJson, intlPermitSchema)

let parseIntlPermitListJson = (rawJson: string): array<Domain.intlPermit> =>
  S.parseJsonStringOrThrow(rawJson, intlPermitListSchema)

let parseInsurancePolicyJson = (rawJson: string): Domain.insurancePolicy =>
  S.parseJsonStringOrThrow(rawJson, insurancePolicySchema)

let parseSafeEscrowJson = (rawJson: string): Domain.safeEscrow =>
  S.parseJsonStringOrThrow(rawJson, safeEscrowSchema)

let parseShipmentLogisticsBundleJson = (rawJson: string): Domain.shipmentLogisticsBundle =>
  S.parseJsonStringOrThrow(rawJson, shipmentLogisticsBundleSchema)

let parseAiParsedCargoJson = (rawJson: string): Domain.aiParsedCargo =>
  S.parseJsonStringOrThrow(rawJson, aiParsedCargoSchema)

let parseAiPriceEstimateJson = (rawJson: string): Domain.aiPriceEstimate =>
  S.parseJsonStringOrThrow(rawJson, aiPriceEstimateSchema)

let parseAiDocCheckReportJson = (rawJson: string): Domain.aiDocCheckReport =>
  S.parseJsonStringOrThrow(rawJson, aiDocCheckReportSchema)

let parseAiAssistantReplyJson = (rawJson: string): Domain.aiAssistantReply =>
  S.parseJsonStringOrThrow(rawJson, aiAssistantReplySchema)

let parseWarehouseSlotJson = (rawJson: string): Domain.warehouseSlot =>
  S.parseJsonStringOrThrow(rawJson, warehouseSlotSchema)

let parseWarehouseSlotListJson = (rawJson: string): array<Domain.warehouseSlot> =>
  S.parseJsonStringOrThrow(rawJson, warehouseSlotListSchema)

let parseRoadsideServiceJson = (rawJson: string): Domain.roadsideService =>
  S.parseJsonStringOrThrow(rawJson, roadsideServiceSchema)

let parseRoadsideServiceListJson = (rawJson: string): array<Domain.roadsideService> =>
  S.parseJsonStringOrThrow(rawJson, roadsideServiceListSchema)

let parseCorporateAnalyticsJson = (rawJson: string): Domain.corporateAnalytics =>
  S.parseJsonStringOrThrow(rawJson, corporateAnalyticsSchema)
