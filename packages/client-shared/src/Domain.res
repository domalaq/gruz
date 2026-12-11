// Shared strictly typed domain models mirroring contracts/openapi.yaml
// Used by both frontend/ (Web SPA) and mobile/ (React Native Driver App)

@unboxed
type legalForm =
  | @as("TOO") Too
  | @as("IP") Ip
  | @as("AO") Ao
  | @as("INDIVIDUAL") Individual

@unboxed
type organizationRole =
  | @as("direct_shipper") DirectShipper
  | @as("vehicle_owner") VehicleOwner
  | @as("transport_company") TransportCompany
  | @as("freight_forwarder") FreightForwarder
  | @as("logistics_intermediary") LogisticsIntermediary
  | @as("shipper_representative") ShipperRepresentative
  | @as("customs_broker") CustomsBroker
  | @as("insurance_company") InsuranceCompany

@unboxed
type paymentModel =
  | @as("SAFE") Safe
  | @as("FREE") Free

@unboxed
type verificationStatus =
  | @as("unverified") Unverified
  | @as("documents_uploaded") DocumentsUploaded
  | @as("under_review") UnderReview
  | @as("verified") Verified
  | @as("update_required") UpdateRequired
  | @as("suspended") Suspended
  | @as("rejected") Rejected

@unboxed
type shipmentStage =
  | @as("created") Created
  | @as("carrier_found") CarrierFound
  | @as("agreed") Agreed
  | @as("docs_in_progress") DocsInProgress
  | @as("truck_assigned") TruckAssigned
  | @as("arrived_loading") ArrivedLoading
  | @as("loaded") Loaded
  | @as("departed") Departed
  | @as("border_crossing") BorderCrossing
  | @as("in_transit") InTransit
  | @as("arrived_unloading") ArrivedUnloading
  | @as("delivered") Delivered
  | @as("docs_closed") DocsClosed
  | @as("paid") Paid

type organization = {
  id: string,
  legal_form: legalForm,
  bin_iin: string,
  name: string,
  role_type: organizationRole,
  verification_status: verificationStatus,
  verification_note: option<string>,
}

type userProfile = {
  id: string,
  organization_id: string,
  full_name: string,
  phone: string,
  email: option<string>,
  user_role: string,
}

type authSession = {
  token: string,
  refresh_token: string,
  session_id: string,
  user: userProfile,
  organization: organization,
}

type userSessionInfo = {
  id: string,
  device_label: string,
  created_at: string,
  last_used_at: string,
  revoked: bool,
}

type otpRequestReceipt = {
  challenge_id: string,
  target: string,
  channel: string,
  provider: string,
  expires_in_seconds: int,
  dev_code: option<string>,
}

type vehicle = {
  id: string,
  organization_id: string,
  vehicle_kind: string,
  brand_model: string,
  plate_number: string,
  body_type: string,
  capacity_tons: float,
  volume_m3: float,
  ownership_basis: string,
  owner_name: string,
  intl_permits: array<string>,
  current_status: string,
  verification_status: verificationStatus,
}

type driver = {
  id: string,
  organization_id: string,
  full_name: string,
  iin: string,
  phone: string,
  license_number: string,
  license_categories: array<string>,
  license_expires_at: string,
  passport_expires_at: option<string>,
  verification_status: verificationStatus,
}

type documentRecord = {
  id: string,
  organization_id: string,
  category: string,
  doc_type: string,
  title: string,
  s3_bucket: string,
  s3_key: string,
  mime_type: string,
  eds_signed: bool,
  expires_at: option<string>,
  retention_until: string,
  legal_hold: bool,
}

type cargoSummary = {
  id: string,
  code: string,
  origin_city: string,
  destination_city: string,
  corridor: string,
  cargo_name: string,
  weight_tons: float,
  body_type: string,
  price_kzt: int,
  payment_model: paymentModel,
  shipper_name: string,
  shipper_verification: verificationStatus,
  is_backhaul: bool,
}

type shipmentSummary = {
  id: string,
  code: string,
  origin_city: string,
  destination_city: string,
  stage: shipmentStage,
  payment_model: paymentModel,
  agreed_price_kzt: int,
  platform_fee_kzt: int,
  carrier_payout_kzt: int,
  gps_sharing_enabled: bool,
}

type truckAvailability = {
  id: string,
  carrier_org_id: string,
  carrier_name: string,
  carrier_verification: verificationStatus,
  vehicle_id: string,
  vehicle_label: string,
  plate_number: string,
  body_type: string,
  capacity_tons: float,
  volume_m3: float,
  location_city: string,
  desired_directions: array<string>,
  available_from: string,
  backhaul_ready: bool,
  status: string,
}

type calendarEntry = {
  id: string,
  vehicle_id: string,
  status: string,
  starts_at: string,
  ends_at: string,
  note: option<string>,
}

type matchedCargo = {
  cargo: cargoSummary,
  match_score: int,
  distance_to_origin_km: float,
  reason: string,
}

type cargoBid = {
  id: string,
  cargo_id: string,
  carrier_org_id: string,
  carrier_name: string,
  carrier_verification: verificationStatus,
  carrier_rating: float,
  vehicle_id: option<string>,
  driver_id: option<string>,
  offered_price_kzt: int,
  estimated_days: option<int>,
  comment: option<string>,
  status: string,
  created_at: string,
}

type shipmentReview = {
  id: string,
  shipment_id: string,
  reviewer_org_id: string,
  target_org_id: string,
  score: int,
  comment: option<string>,
  dispute_status: string,
  created_at: string,
}

type platformNotification = {
  id: string,
  org_id: string,
  kind: string,
  title: string,
  body: string,
  entity_id: option<string>,
  created_at: string,
}

type chatMessage = {
  id: string,
  shipment_id: string,
  sender_name: string,
  sender_role_label: string,
  message_kind: string,
  body: string,
  attachment_doc_id: option<string>,
  created_at: string,
}

type auditEvent = {
  id: int,
  shipment_id: string,
  actor_label: string,
  event_type: string,
  summary: string,
  created_at: string,
}

type unifiedShipmentCard = {
  shipment: shipmentSummary,
  shipper_name: string,
  shipper_bin: string,
  carrier_name: string,
  carrier_bin: string,
  documents: array<documentRecord>,
  messages: array<chatMessage>,
  audit_log: array<auditEvent>,
  reviews: array<shipmentReview>,
}

type archiveEntry = {
  document: documentRecord,
  shipment_code: option<string>,
  org_name: string,
  org_bin: string,
  route_label: option<string>,
}

type crmLead = {
  id: string,
  company_name: string,
  bin_iin: option<string>,
  segment: string,
  industry: string,
  contact_name: string,
  phone: string,
  email: option<string>,
  stage: string,
  manager_name: string,
  proposal_summary: option<string>,
  next_action_at: option<string>,
  created_at: string,
}

type crmActivity = {
  id: string,
  lead_id: string,
  activity_kind: string,
  body: string,
  actor_name: string,
  created_at: string,
}

type borderBooking = {
  id: string,
  shipment_id: string,
  shipment_code: string,
  driver_name: string,
  tractor_plate: string,
  checkpoint: string,
  slot_at: string,
  integration_mode: string,
  handoff_url: option<string>,
  external_ticket_no: option<string>,
  status: string,
  disclaimer: string,
}

type customsBroker = {
  id: string,
  company_name: string,
  bin_iin: string,
  contact_phone: string,
  email: option<string>,
  checkpoints: array<string>,
  corridors: array<string>,
  specializations: array<string>,
  experience_years: int,
  license_ref: string,
  rating_avg: float,
  reviews_count: int,
  base_fee_kzt: option<int>,
  verified: bool,
}

type brokerRequest = {
  id: string,
  shipment_id: string,
  broker_id: string,
  broker_name: string,
  corridor: string,
  notes: option<string>,
  status: string,
  created_at: string,
}

type intlPermit = {
  id: string,
  organization_id: string,
  shipment_code: option<string>,
  permit_kind: string,
  corridor: string,
  permit_number: string,
  issuer: string,
  expires_at: string,
  status: string,
}

type insurancePolicy = {
  id: string,
  shipment_id: string,
  insurer_name: string,
  coverage_type: string,
  cargo_value_kzt: int,
  premium_kzt: int,
  status: string,
  policy_number: option<string>,
  valid_until: option<string>,
  legal_disclaimer: string,
}

type gpsPing = {
  id: int,
  shipment_id: string,
  lat: float,
  lng: float,
  speed_kmh: float,
  source: string,
  location_label: string,
  recorded_at: string,
}

type safeEscrow = {
  id: string,
  shipment_id: string,
  provider_name: string,
  provider_ref: option<string>,
  gross_amount_kzt: int,
  platform_fee_kzt: int,
  carrier_payout_kzt: int,
  prepayment_kzt: int,
  status: string,
  loading_confirmed_at: option<string>,
  delivery_confirmed_at: option<string>,
  dispute_reason: option<string>,
}

type shipmentLogisticsBundle = {
  shipment_code: string,
  corridor: string,
  gps_sharing_enabled: bool,
  gps_share_url: option<string>,
  border_bookings: array<borderBooking>,
  broker_requests: array<brokerRequest>,
  insurance_policies: array<insurancePolicy>,
  gps_pings: array<gpsPing>,
  safe_escrow: option<safeEscrow>,
  required_permits: array<string>,
}

let permitKindLabelRu = (kind: string): string =>
  switch kind {
  | "dozvol_bilateral" => "Двусторонний дозвол"
  | "dozvol_transit" => "Транзитный дозвол"
  | "oversize_special" => "Спецразрешение (негабарит)"
  | "adr_dangerous" => "Разрешение ADR (опасный груз)"
  | "tir_carnet" => "Книжка МДП (TIR Carnet)"
  | "cmr_intl" => "Допуск к международным CMR"
  | other => other
  }

let escrowStatusLabelRu = (st: string): string =>
  switch st {
  | "pending_deposit" => "Ожидает резервирования"
  | "reserved" => "Средства зарезервированы (Эскроу)"
  | "released" => "Выплачено перевозчику"
  | "disputed" => "Открыта претензия / спор"
  | "refunded" => "Возврат заказчику"
  | other => other
  }

type aiParsedCargo = {
  raw_text: string,
  origin_city: string,
  destination_city: string,
  corridor: string,
  cargo_name: string,
  weight_tons: float,
  body_type: string,
  load_date: string,
  estimated_price_kzt: int,
  confidence: float,
  assistant_notes: string,
  price_disclaimer: string,
}

type aiPriceEstimate = {
  origin_city: string,
  destination_city: string,
  corridor: string,
  distance_km: int,
  min_kzt: int,
  recommended_kzt: int,
  max_kzt: int,
  seasonality_note: string,
  backhaul_discount_applied: bool,
  factors: array<string>,
  disclaimer: string,
}

type aiDocCheckItem = {
  check_code: string,
  title: string,
  status: string,
  detail: string,
}

type aiDocCheckReport = {
  shipment_code: string,
  overall_status: string,
  score_pct: int,
  items: array<aiDocCheckItem>,
  human_review_disclaimer: string,
}

type aiAssistantReply = {
  answer: string,
  suggested_actions: array<string>,
  corridor_hint: option<string>,
}

type warehouseSlot = {
  id: string,
  warehouse_name: string,
  city: string,
  dock_gate: string,
  slot_date: string,
  time_window: string,
  shipment_code: option<string>,
  status: string,
}

type roadsideService = {
  id: string,
  name: string,
  category: string,
  corridor: string,
  highway_km: string,
  phone: string,
  open_24h: bool,
  partner_perk: option<string>,
  lat: float,
  lng: float,
  rating_avg: float,
}

type corridorStat = {
  corridor: string,
  shipments_count: int,
  total_kzt: int,
  avg_kzt: int,
}

type carrierRank = {
  carrier_name: string,
  trips_count: int,
  on_time_pct: int,
  avg_price_kzt: int,
}

type monthlySpend = {
  month: string,
  total_kzt: int,
  trips_count: int,
}

type corporateAnalytics = {
  total_shipments: int,
  active_shipments: int,
  delivered_shipments: int,
  total_spend_kzt: int,
  avg_price_kzt: int,
  safe_share_pct: int,
  on_time_rate_pct: int,
  corridor_breakdown: array<corridorStat>,
  carrier_ranking: array<carrierRank>,
  monthly_spend: array<monthlySpend>,
}

let roadsideCategoryLabelRu = (cat: string): string =>
  switch cat {
  | "parking" => "Стоянка TIR"
  | "fuel" => "АЗС"
  | "sto" => "Грузовое СТО"
  | "tire" => "Шиномонтаж"
  | "hotel_shower" => "Гостиница / Душ"
  | "cafe" => "Кафе"
  | "wash" => "Мойка фур"
  | "evacuation" => "Эвакуация 24/7"
  | other => other
  }

let roleLabelRu = (role: organizationRole): string =>
  switch role {
  | DirectShipper => "Прямой грузовладелец"
  | VehicleOwner => "Собственник ТС"
  | TransportCompany => "Транспортная компания"
  | FreightForwarder => "Экспедитор"
  | LogisticsIntermediary => "Логистический посредник"
  | ShipperRepresentative => "Представитель заказчика"
  | CustomsBroker => "Таможенный брокер"
  | InsuranceCompany => "Страховая организация"
  }

let stageLabelRu = (stage: shipmentStage): string =>
  switch stage {
  | Created => "Заявка создана"
  | CarrierFound => "Перевозчик найден"
  | Agreed => "Перевозка согласована"
  | DocsInProgress => "Документы оформляются"
  | TruckAssigned => "Машина назначена"
  | ArrivedLoading => "Прибыла на загрузку"
  | Loaded => "Загрузка завершена"
  | Departed => "Машина выехала"
  | BorderCrossing => "Проходит границу"
  | InTransit => "В пути"
  | ArrivedUnloading => "Прибыла на выгрузку"
  | Delivered => "Доставка подтверждена"
  | DocsClosed => "Документы закрыты"
  | Paid => "Расчёт завершён"
  }

let verificationLabelRu = (status: verificationStatus): string =>
  switch status {
  | Unverified => "Не проверен"
  | DocumentsUploaded => "Документы загружены"
  | UnderReview => "Проверяется"
  | Verified => "Проверен"
  | UpdateRequired => "Требуется обновление"
  | Suspended => "Проверка приостановлена"
  | Rejected => "Отклонён"
  }

let formatKzt = (amount: int): string => Int.toString(amount) ++ " ₸"
