//// Unified Store backed by live PostgreSQL 18 (`pog`) when DATABASE_URL is connected,
//// with an OTP Actor in-memory fallback for zero-DB unit tests & offline dev.

import gleam/dict.{type Dict}
import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/actor
import gleam/string
import gruz/adapters/cargoruqsat
import gruz/adapters/doc_generator
import gruz/adapters/eds_verifier
import gruz/adapters/insurance_and_permits
import gruz/auth/security
import gruz/db/pg_repo.{type NewBidInput, type NewCargoInput, type NewTruckInput}
import gruz/db/stage2_pg_repo.{type NewCrmLeadInput}
import gruz/db/stage3_pg_repo
import gruz/db/stage4_pg_repo
import gruz/domain/bidding.{
  type CargoBid, type ShipmentReview, CargoBid, ShipmentReview,
}
import gruz/domain/document.{type DocumentRecord, DocumentRecord}
import gruz/domain/exchange.{
  type CalendarEntry, type MatchedCargo, type TruckAvailability, CalendarEntry,
  TruckAvailability,
}
import gruz/domain/fleet.{type Driver, type Vehicle, Driver, Vehicle}
import gruz/domain/matching.{type MatchCriteria}
import gruz/domain/organization.{
  type LegalForm, type Organization, type OrganizationRole, type UserProfile,
  type UserSessionInfo, Organization, UserProfile, UserSessionInfo,
}
import gruz/domain/settlement
import gruz/domain/shipment.{
  type CargoSummary, type ShipmentStage, type ShipmentSummary, CargoSummary,
  ShipmentSummary,
}
import gruz/domain/stage2.{
  type ArchiveEntry, type AuditEvent, type ChatMessage, type CrmActivity,
  type CrmLead, type UnifiedShipmentCard, ArchiveEntry, AuditEvent, ChatMessage,
  CrmActivity, CrmLead, UnifiedShipmentCard,
}
import gruz/domain/stage3.{
  type BorderBooking, type BrokerRequest, type CustomsBroker, type GpsPing,
  type InsurancePolicy, type IntlPermit, type SafeEscrow,
  type ShipmentLogisticsBundle, BorderBooking, BrokerRequest, CustomsBroker,
  GpsPing, InsurancePolicy, IntlPermit, SafeEscrow, ShipmentLogisticsBundle,
}
import gruz/domain/stage4.{
  type CorporateAnalytics, type RoadsideService, type WarehouseSlot, CarrierRank,
  CorporateAnalytics, CorridorStat, MonthlySpend, RoadsideService, WarehouseSlot,
}
import gruz/domain/verification.{type VerificationStatus}
import pog

pub type StoredUser {
  StoredUser(profile: UserProfile, password_hash: Option(String))
}

pub type MemOtp {
  MemOtp(
    target: String,
    purpose: String,
    code_hash: String,
    attempts: Int,
    consumed: Bool,
  )
}

pub type MemSession {
  MemSession(
    id: String,
    user_id: String,
    refresh_hash: String,
    device_label: String,
    revoked: Bool,
  )
}

pub type MemShipmentMeta {
  MemShipmentMeta(
    summary: ShipmentSummary,
    shipper_org_id: String,
    carrier_org_id: String,
    corridor: String,
  )
}

pub type StoreState {
  StoreState(
    pg: Option(pog.Connection),
    orgs: Dict(String, Organization),
    users: Dict(String, StoredUser),
    otps: List(MemOtp),
    sessions: List(MemSession),
    vehicles: List(Vehicle),
    drivers: List(Driver),
    calendar: List(CalendarEntry),
    documents: List(DocumentRecord),
    cargos: List(CargoSummary),
    cargo_owners: Dict(String, String),
    trucks: List(TruckAvailability),
    bids: List(CargoBid),
    shipments: List(MemShipmentMeta),
    reviews: List(ShipmentReview),
    shipment_docs: Dict(String, List(String)),
    messages: List(ChatMessage),
    audit_log: List(AuditEvent),
    crm_leads: List(CrmLead),
    crm_activities: List(CrmActivity),
    border_bookings: List(BorderBooking),
    customs_brokers: List(CustomsBroker),
    broker_requests: List(BrokerRequest),
    intl_permits: List(IntlPermit),
    insurance_policies: List(InsurancePolicy),
    gps_pings: List(GpsPing),
    safe_escrows: Dict(String, SafeEscrow),
    gps_share_tokens: Dict(String, String),
    warehouse_slots: List(WarehouseSlot),
    roadside_services: List(RoadsideService),
  )
}

pub type RegisterInput {
  RegisterInput(
    legal_form: LegalForm,
    bin_iin: String,
    company_name: String,
    role_type: OrganizationRole,
    full_name: String,
    phone: String,
    email: Option(String),
    password: String,
  )
}

pub type Message {
  Register(
    input: RegisterInput,
    reply: Subject(Result(#(UserProfile, Organization), String)),
  )
  Authenticate(
    identifier: String,
    password: String,
    reply: Subject(Result(#(UserProfile, Organization), String)),
  )
  GetSession(
    user_id: String,
    reply: Subject(Result(#(UserProfile, Organization), Nil)),
  )
  ListVehicles(org_id: String, reply: Subject(List(Vehicle)))
  AddVehicle(vehicle: Vehicle, reply: Subject(Result(Vehicle, String)))
  ListDrivers(org_id: String, reply: Subject(List(Driver)))
  AddDriver(driver: Driver, reply: Subject(Result(Driver, String)))
  ListCalendar(org_id: String, reply: Subject(List(CalendarEntry)))
  AddCalendarEntry(
    entry: CalendarEntry,
    reply: Subject(Result(CalendarEntry, String)),
  )
  ListDocuments(org_id: String, reply: Subject(List(DocumentRecord)))
  AddDocument(
    doc: DocumentRecord,
    reply: Subject(Result(DocumentRecord, String)),
  )
  ModerateOrg(
    org_id: String,
    status: VerificationStatus,
    note: Option(String),
    reply: Subject(Result(Organization, String)),
  )
  ListCargos(reply: Subject(List(CargoSummary)))
  AddCargo(input: NewCargoInput, reply: Subject(Result(CargoSummary, String)))
  ListTrucks(reply: Subject(List(TruckAvailability)))
  AddTruck(
    input: NewTruckInput,
    reply: Subject(Result(TruckAvailability, String)),
  )
  MatchBackhaul(criteria: MatchCriteria, reply: Subject(List(MatchedCargo)))
  CreateOtp(
    target: String,
    channel: String,
    purpose: String,
    code_hash: String,
    reply: Subject(Result(String, String)),
  )
  VerifyOtp(
    target: String,
    purpose: String,
    code_hash: String,
    reply: Subject(Result(Nil, String)),
  )
  FindOrProvisionByPhone(
    phone: String,
    reply: Subject(Result(Option(#(UserProfile, Organization)), String)),
  )
  CreateUserSession(
    user_id: String,
    refresh_hash: String,
    device_label: String,
    reply: Subject(Result(String, String)),
  )
  IsSessionActive(session_id: String, reply: Subject(Bool))
  RotateSession(
    old_hash: String,
    new_hash: String,
    reply: Subject(Result(#(String, UserProfile, Organization), String)),
  )
  ListUserSessions(user_id: String, reply: Subject(List(UserSessionInfo)))
  RevokeUserSession(
    user_id: String,
    session_id: String,
    reply: Subject(Result(Nil, String)),
  )
  ListBids(cargo_id: String, reply: Subject(List(CargoBid)))
  PlaceBid(input: NewBidInput, reply: Subject(Result(CargoBid, String)))
  AcceptBid(
    bid_id: String,
    actor_user_id: String,
    actor_org_id: String,
    reply: Subject(Result(#(CargoBid, ShipmentSummary), String)),
  )
  ListShipments(org_id: String, reply: Subject(List(ShipmentSummary)))
  AdvanceShipmentStage(
    code: String,
    target: ShipmentStage,
    actor_user_id: String,
    actor_label: String,
    reply: Subject(Result(#(ShipmentSummary, String, String), String)),
  )
  CreateReview(
    shipment_id: String,
    reviewer_org_id: String,
    score: Int,
    comment: Option(String),
    reply: Subject(Result(ShipmentReview, String)),
  )
  ListReviews(shipment_id: String, reply: Subject(List(ShipmentReview)))
  UpdateShipmentGps(
    code: String,
    enabled: Bool,
    reply: Subject(Result(ShipmentSummary, String)),
  )
  HealthCheck(reply: Subject(#(String, Bool)))
  GetUnifiedCard(
    code: String,
    reply: Subject(Result(UnifiedShipmentCard, String)),
  )
  AddChatMessage(
    code: String,
    sender_user_id: String,
    sender_name: String,
    sender_role_label: String,
    message_kind: String,
    body: String,
    attachment_doc_id: Option(String),
    reply: Subject(Result(#(ChatMessage, String, String), String)),
  )
  GenerateShipmentDoc(
    code: String,
    doc_kind: String,
    actor_user_id: String,
    actor_org_id: String,
    actor_label: String,
    reply: Subject(Result(DocumentRecord, String)),
  )
  SignDocumentEds(
    doc_id: String,
    signer_name: String,
    signer_bin: String,
    cms_b64: String,
    reply: Subject(Result(DocumentRecord, String)),
  )
  SetDocumentLegalHold(
    doc_id: String,
    hold: Bool,
    reply: Subject(Result(DocumentRecord, String)),
  )
  SearchArchive(
    query: String,
    category: String,
    reply: Subject(List(ArchiveEntry)),
  )
  ListCrmLeads(reply: Subject(List(CrmLead)))
  AddCrmLead(input: NewCrmLeadInput, reply: Subject(Result(CrmLead, String)))
  UpdateCrmStage(
    lead_id: String,
    stage: String,
    reply: Subject(Result(CrmLead, String)),
  )
  ListCrmActivities(lead_id: String, reply: Subject(List(CrmActivity)))
  AddCrmActivity(
    lead_id: String,
    activity_kind: String,
    body: String,
    actor_name: String,
    reply: Subject(Result(CrmActivity, String)),
  )
  GetShipmentLogisticsBundle(
    code: String,
    reply: Subject(Result(ShipmentLogisticsBundle, String)),
  )
  CreateBorderBooking(
    code: String,
    org_id: String,
    driver_id: String,
    tractor_id: String,
    checkpoint: String,
    slot_at: String,
    ticket_no: Option(String),
    reply: Subject(Result(BorderBooking, String)),
  )
  ConfirmBorderTicket(
    booking_id: String,
    ticket_no: String,
    reply: Subject(Result(BorderBooking, String)),
  )
  ListCustomsBrokers(corridor: String, reply: Subject(List(CustomsBroker)))
  CreateBrokerRequest(
    code: String,
    broker_id: String,
    requester_org_id: String,
    notes: Option(String),
    reply: Subject(Result(BrokerRequest, String)),
  )
  ListPermits(org_id: String, reply: Subject(List(IntlPermit)))
  CreatePermit(
    org_id: String,
    shipment_code: Option(String),
    permit_kind: String,
    corridor: String,
    permit_number: String,
    issuer: String,
    expires_at: String,
    reply: Subject(Result(IntlPermit, String)),
  )
  CreateInsuranceQuote(
    code: String,
    org_id: String,
    insurer_name: String,
    coverage_type: String,
    cargo_value_kzt: Int,
    reply: Subject(Result(InsurancePolicy, String)),
  )
  ActivateInsurancePolicy(
    policy_id: String,
    reply: Subject(Result(InsurancePolicy, String)),
  )
  ToggleGpsSharing(
    code: String,
    enabled: Bool,
    reply: Subject(Result(#(Bool, Option(String)), String)),
  )
  RecordGpsPing(
    code: String,
    lat: Float,
    lng: Float,
    speed_kmh: Float,
    source: String,
    location_label: String,
    reply: Subject(Result(GpsPing, String)),
  )
  TransitionSafeEscrow(
    code: String,
    action: String,
    prepayment_kzt: Int,
    dispute_reason: Option(String),
    reply: Subject(Result(SafeEscrow, String)),
  )
  ListWarehouseSlots(reply: Subject(List(WarehouseSlot)))
  CreateWarehouseSlot(
    org_id: String,
    warehouse_name: String,
    city: String,
    dock_gate: String,
    slot_date: String,
    time_window: String,
    shipment_code: Option(String),
    reply: Subject(Result(WarehouseSlot, String)),
  )
  ListRoadsideServices(
    category: String,
    corridor: String,
    reply: Subject(List(RoadsideService)),
  )
  CreateRoadsideService(
    name: String,
    category: String,
    corridor: String,
    highway_km: String,
    phone: String,
    partner_perk: Option(String),
    lat: Float,
    lng: Float,
    reply: Subject(Result(RoadsideService, String)),
  )
  GetCorporateAnalytics(org_id: String, reply: Subject(CorporateAnalytics))
  LogAiAction(
    org_id: String,
    user_id: String,
    action_kind: String,
    prompt_text: String,
    result_json: String,
  )
}

pub type Store =
  Subject(Message)

pub fn start(pg: Option(pog.Connection)) -> Result(Store, actor.StartError) {
  let initial = seeded_state(pg)
  case actor.new(initial) |> actor.on_message(handle_message) |> actor.start {
    Ok(started) -> Ok(started.data)
    Error(err) -> Error(err)
  }
}

pub fn register(
  store: Store,
  input: RegisterInput,
) -> Result(#(UserProfile, Organization), String) {
  process.call(store, 5000, fn(reply) { Register(input:, reply:) })
}

pub fn authenticate(
  store: Store,
  identifier: String,
  password: String,
) -> Result(#(UserProfile, Organization), String) {
  process.call(store, 5000, fn(reply) {
    Authenticate(identifier:, password:, reply:)
  })
}

pub fn get_session(
  store: Store,
  user_id: String,
) -> Result(#(UserProfile, Organization), Nil) {
  process.call(store, 5000, fn(reply) { GetSession(user_id:, reply:) })
}

pub fn list_vehicles(store: Store, org_id: String) -> List(Vehicle) {
  process.call(store, 5000, fn(reply) { ListVehicles(org_id:, reply:) })
}

pub fn add_vehicle(store: Store, vehicle: Vehicle) -> Result(Vehicle, String) {
  process.call(store, 5000, fn(reply) { AddVehicle(vehicle:, reply:) })
}

pub fn list_drivers(store: Store, org_id: String) -> List(Driver) {
  process.call(store, 5000, fn(reply) { ListDrivers(org_id:, reply:) })
}

pub fn add_driver(store: Store, driver: Driver) -> Result(Driver, String) {
  process.call(store, 5000, fn(reply) { AddDriver(driver:, reply:) })
}

pub fn list_calendar(store: Store, org_id: String) -> List(CalendarEntry) {
  process.call(store, 5000, fn(reply) { ListCalendar(org_id:, reply:) })
}

pub fn add_calendar_entry(
  store: Store,
  entry: CalendarEntry,
) -> Result(CalendarEntry, String) {
  process.call(store, 5000, fn(reply) { AddCalendarEntry(entry:, reply:) })
}

pub fn list_documents(store: Store, org_id: String) -> List(DocumentRecord) {
  process.call(store, 5000, fn(reply) { ListDocuments(org_id:, reply:) })
}

pub fn add_document(
  store: Store,
  doc: DocumentRecord,
) -> Result(DocumentRecord, String) {
  process.call(store, 5000, fn(reply) { AddDocument(doc:, reply:) })
}

pub fn moderate_org(
  store: Store,
  org_id: String,
  status: VerificationStatus,
  note: Option(String),
) -> Result(Organization, String) {
  process.call(store, 5000, fn(reply) {
    ModerateOrg(org_id:, status:, note:, reply:)
  })
}

pub fn list_cargos(store: Store) -> List(CargoSummary) {
  process.call(store, 5000, fn(reply) { ListCargos(reply:) })
}

pub fn add_cargo(
  store: Store,
  input: NewCargoInput,
) -> Result(CargoSummary, String) {
  process.call(store, 5000, fn(reply) { AddCargo(input:, reply:) })
}

pub fn list_trucks(store: Store) -> List(TruckAvailability) {
  process.call(store, 5000, fn(reply) { ListTrucks(reply:) })
}

pub fn add_truck(
  store: Store,
  input: NewTruckInput,
) -> Result(TruckAvailability, String) {
  process.call(store, 5000, fn(reply) { AddTruck(input:, reply:) })
}

pub fn match_backhaul(
  store: Store,
  criteria: MatchCriteria,
) -> List(MatchedCargo) {
  process.call(store, 5000, fn(reply) { MatchBackhaul(criteria:, reply:) })
}

pub fn create_otp(
  store: Store,
  target: String,
  channel: String,
  purpose: String,
  code_hash: String,
) -> Result(String, String) {
  process.call(store, 5000, fn(reply) {
    CreateOtp(target:, channel:, purpose:, code_hash:, reply:)
  })
}

pub fn verify_otp(
  store: Store,
  target: String,
  purpose: String,
  code_hash: String,
) -> Result(Nil, String) {
  process.call(store, 5000, fn(reply) {
    VerifyOtp(target:, purpose:, code_hash:, reply:)
  })
}

pub fn find_or_provision_by_phone(
  store: Store,
  phone: String,
) -> Result(Option(#(UserProfile, Organization)), String) {
  process.call(store, 5000, fn(reply) { FindOrProvisionByPhone(phone:, reply:) })
}

pub fn create_session(
  store: Store,
  user_id: String,
  refresh_hash: String,
  device_label: String,
) -> Result(String, String) {
  process.call(store, 5000, fn(reply) {
    CreateUserSession(user_id:, refresh_hash:, device_label:, reply:)
  })
}

pub fn is_session_active(store: Store, session_id: String) -> Bool {
  process.call(store, 5000, fn(reply) { IsSessionActive(session_id:, reply:) })
}

pub fn rotate_session(
  store: Store,
  old_hash: String,
  new_hash: String,
) -> Result(#(String, UserProfile, Organization), String) {
  process.call(store, 5000, fn(reply) {
    RotateSession(old_hash:, new_hash:, reply:)
  })
}

pub fn list_sessions(store: Store, user_id: String) -> List(UserSessionInfo) {
  process.call(store, 5000, fn(reply) { ListUserSessions(user_id:, reply:) })
}

pub fn revoke_session(
  store: Store,
  user_id: String,
  session_id: String,
) -> Result(Nil, String) {
  process.call(store, 5000, fn(reply) {
    RevokeUserSession(user_id:, session_id:, reply:)
  })
}

pub fn list_bids(store: Store, cargo_id: String) -> List(CargoBid) {
  process.call(store, 5000, fn(reply) { ListBids(cargo_id:, reply:) })
}

pub fn place_bid(store: Store, input: NewBidInput) -> Result(CargoBid, String) {
  process.call(store, 5000, fn(reply) { PlaceBid(input:, reply:) })
}

pub fn accept_bid(
  store: Store,
  bid_id: String,
  actor_user_id: String,
  actor_org_id: String,
) -> Result(#(CargoBid, ShipmentSummary), String) {
  process.call(store, 5000, fn(reply) {
    AcceptBid(bid_id:, actor_user_id:, actor_org_id:, reply:)
  })
}

pub fn list_shipments(store: Store, org_id: String) -> List(ShipmentSummary) {
  process.call(store, 5000, fn(reply) { ListShipments(org_id:, reply:) })
}

pub fn advance_shipment_stage(
  store: Store,
  code: String,
  target: ShipmentStage,
  actor_user_id: String,
  actor_label: String,
) -> Result(#(ShipmentSummary, String, String), String) {
  process.call(store, 5000, fn(reply) {
    AdvanceShipmentStage(code:, target:, actor_user_id:, actor_label:, reply:)
  })
}

pub fn create_review(
  store: Store,
  shipment_id: String,
  reviewer_org_id: String,
  score: Int,
  comment: Option(String),
) -> Result(ShipmentReview, String) {
  process.call(store, 5000, fn(reply) {
    CreateReview(shipment_id:, reviewer_org_id:, score:, comment:, reply:)
  })
}

pub fn list_reviews(store: Store, shipment_id: String) -> List(ShipmentReview) {
  process.call(store, 5000, fn(reply) { ListReviews(shipment_id:, reply:) })
}

pub fn update_shipment_gps(
  store: Store,
  code: String,
  enabled: Bool,
) -> Result(ShipmentSummary, String) {
  process.call(store, 5000, fn(reply) {
    UpdateShipmentGps(code:, enabled:, reply:)
  })
}

pub fn health_check(store: Store) -> #(String, Bool) {
  process.call(store, 2000, fn(reply) { HealthCheck(reply:) })
}

pub fn get_unified_card(
  store: Store,
  code: String,
) -> Result(UnifiedShipmentCard, String) {
  process.call(store, 5000, fn(reply) { GetUnifiedCard(code:, reply:) })
}

pub fn add_chat_message(
  store: Store,
  code: String,
  sender_user_id: String,
  sender_name: String,
  sender_role_label: String,
  message_kind: String,
  body: String,
  attachment_doc_id: Option(String),
) -> Result(#(ChatMessage, String, String), String) {
  process.call(store, 5000, fn(reply) {
    AddChatMessage(
      code:,
      sender_user_id:,
      sender_name:,
      sender_role_label:,
      message_kind:,
      body:,
      attachment_doc_id:,
      reply:,
    )
  })
}

pub fn generate_shipment_doc(
  store: Store,
  code: String,
  doc_kind: String,
  actor_user_id: String,
  actor_org_id: String,
  actor_label: String,
) -> Result(DocumentRecord, String) {
  process.call(store, 5000, fn(reply) {
    GenerateShipmentDoc(
      code:,
      doc_kind:,
      actor_user_id:,
      actor_org_id:,
      actor_label:,
      reply:,
    )
  })
}

pub fn sign_document_eds(
  store: Store,
  doc_id: String,
  signer_name: String,
  signer_bin: String,
  cms_b64: String,
) -> Result(DocumentRecord, String) {
  process.call(store, 5000, fn(reply) {
    SignDocumentEds(doc_id:, signer_name:, signer_bin:, cms_b64:, reply:)
  })
}

pub fn set_document_legal_hold(
  store: Store,
  doc_id: String,
  hold: Bool,
) -> Result(DocumentRecord, String) {
  process.call(store, 5000, fn(reply) {
    SetDocumentLegalHold(doc_id:, hold:, reply:)
  })
}

pub fn search_archive(
  store: Store,
  query: String,
  category: String,
) -> List(ArchiveEntry) {
  process.call(store, 5000, fn(reply) {
    SearchArchive(query:, category:, reply:)
  })
}

pub fn list_crm_leads(store: Store) -> List(CrmLead) {
  process.call(store, 5000, fn(reply) { ListCrmLeads(reply:) })
}

pub fn add_crm_lead(
  store: Store,
  input: NewCrmLeadInput,
) -> Result(CrmLead, String) {
  process.call(store, 5000, fn(reply) { AddCrmLead(input:, reply:) })
}

pub fn update_crm_stage(
  store: Store,
  lead_id: String,
  stage: String,
) -> Result(CrmLead, String) {
  process.call(store, 5000, fn(reply) {
    UpdateCrmStage(lead_id:, stage:, reply:)
  })
}

pub fn list_crm_activities(store: Store, lead_id: String) -> List(CrmActivity) {
  process.call(store, 5000, fn(reply) { ListCrmActivities(lead_id:, reply:) })
}

pub fn add_crm_activity(
  store: Store,
  lead_id: String,
  activity_kind: String,
  body: String,
  actor_name: String,
) -> Result(CrmActivity, String) {
  process.call(store, 5000, fn(reply) {
    AddCrmActivity(lead_id:, activity_kind:, body:, actor_name:, reply:)
  })
}

pub fn get_shipment_logistics_bundle(
  store: Store,
  code: String,
) -> Result(ShipmentLogisticsBundle, String) {
  process.call(store, 5000, fn(reply) {
    GetShipmentLogisticsBundle(code:, reply:)
  })
}

pub fn create_border_booking(
  store: Store,
  code: String,
  org_id: String,
  driver_id: String,
  tractor_id: String,
  checkpoint: String,
  slot_at: String,
  ticket_no: Option(String),
) -> Result(BorderBooking, String) {
  process.call(store, 5000, fn(reply) {
    CreateBorderBooking(
      code:,
      org_id:,
      driver_id:,
      tractor_id:,
      checkpoint:,
      slot_at:,
      ticket_no:,
      reply:,
    )
  })
}

pub fn confirm_border_ticket(
  store: Store,
  booking_id: String,
  ticket_no: String,
) -> Result(BorderBooking, String) {
  process.call(store, 5000, fn(reply) {
    ConfirmBorderTicket(booking_id:, ticket_no:, reply:)
  })
}

pub fn list_customs_brokers(
  store: Store,
  corridor: String,
) -> List(CustomsBroker) {
  process.call(store, 5000, fn(reply) { ListCustomsBrokers(corridor:, reply:) })
}

pub fn create_broker_request(
  store: Store,
  code: String,
  broker_id: String,
  requester_org_id: String,
  notes: Option(String),
) -> Result(BrokerRequest, String) {
  process.call(store, 5000, fn(reply) {
    CreateBrokerRequest(code:, broker_id:, requester_org_id:, notes:, reply:)
  })
}

pub fn list_permits(store: Store, org_id: String) -> List(IntlPermit) {
  process.call(store, 5000, fn(reply) { ListPermits(org_id:, reply:) })
}

pub fn create_permit(
  store: Store,
  org_id: String,
  shipment_code: Option(String),
  permit_kind: String,
  corridor: String,
  permit_number: String,
  issuer: String,
  expires_at: String,
) -> Result(IntlPermit, String) {
  process.call(store, 5000, fn(reply) {
    CreatePermit(
      org_id:,
      shipment_code:,
      permit_kind:,
      corridor:,
      permit_number:,
      issuer:,
      expires_at:,
      reply:,
    )
  })
}

pub fn create_insurance_quote(
  store: Store,
  code: String,
  org_id: String,
  insurer_name: String,
  coverage_type: String,
  cargo_value_kzt: Int,
) -> Result(InsurancePolicy, String) {
  process.call(store, 5000, fn(reply) {
    CreateInsuranceQuote(
      code:,
      org_id:,
      insurer_name:,
      coverage_type:,
      cargo_value_kzt:,
      reply:,
    )
  })
}

pub fn activate_insurance_policy(
  store: Store,
  policy_id: String,
) -> Result(InsurancePolicy, String) {
  process.call(store, 5000, fn(reply) {
    ActivateInsurancePolicy(policy_id:, reply:)
  })
}

pub fn toggle_gps_sharing(
  store: Store,
  code: String,
  enabled: Bool,
) -> Result(#(Bool, Option(String)), String) {
  process.call(store, 5000, fn(reply) {
    ToggleGpsSharing(code:, enabled:, reply:)
  })
}

pub fn record_gps_ping(
  store: Store,
  code: String,
  lat: Float,
  lng: Float,
  speed_kmh: Float,
  source: String,
  location_label: String,
) -> Result(GpsPing, String) {
  process.call(store, 5000, fn(reply) {
    RecordGpsPing(
      code:,
      lat:,
      lng:,
      speed_kmh:,
      source:,
      location_label:,
      reply:,
    )
  })
}

pub fn transition_safe_escrow(
  store: Store,
  code: String,
  action: String,
  prepayment_kzt: Int,
  dispute_reason: Option(String),
) -> Result(SafeEscrow, String) {
  process.call(store, 5000, fn(reply) {
    TransitionSafeEscrow(
      code:,
      action:,
      prepayment_kzt:,
      dispute_reason:,
      reply:,
    )
  })
}

pub fn list_warehouse_slots(store: Store) -> List(WarehouseSlot) {
  process.call(store, 5000, fn(reply) { ListWarehouseSlots(reply:) })
}

pub fn create_warehouse_slot(
  store: Store,
  org_id: String,
  warehouse_name: String,
  city: String,
  dock_gate: String,
  slot_date: String,
  time_window: String,
  shipment_code: Option(String),
) -> Result(WarehouseSlot, String) {
  process.call(store, 5000, fn(reply) {
    CreateWarehouseSlot(
      org_id:,
      warehouse_name:,
      city:,
      dock_gate:,
      slot_date:,
      time_window:,
      shipment_code:,
      reply:,
    )
  })
}

pub fn list_roadside_services(
  store: Store,
  category: String,
  corridor: String,
) -> List(RoadsideService) {
  process.call(store, 5000, fn(reply) {
    ListRoadsideServices(category:, corridor:, reply:)
  })
}

pub fn create_roadside_service(
  store: Store,
  name: String,
  category: String,
  corridor: String,
  highway_km: String,
  phone: String,
  partner_perk: Option(String),
  lat: Float,
  lng: Float,
) -> Result(RoadsideService, String) {
  process.call(store, 5000, fn(reply) {
    CreateRoadsideService(
      name:,
      category:,
      corridor:,
      highway_km:,
      phone:,
      partner_perk:,
      lat:,
      lng:,
      reply:,
    )
  })
}

pub fn get_corporate_analytics(
  store: Store,
  org_id: String,
) -> CorporateAnalytics {
  process.call(store, 5000, fn(reply) { GetCorporateAnalytics(org_id:, reply:) })
}

pub fn log_ai_action(
  store: Store,
  org_id: String,
  user_id: String,
  action_kind: String,
  prompt_text: String,
  result_json: String,
) -> Nil {
  process.send(
    store,
    LogAiAction(org_id:, user_id:, action_kind:, prompt_text:, result_json:),
  )
}

fn handle_message(
  state: StoreState,
  msg: Message,
) -> actor.Next(StoreState, Message) {
  case msg {
    Register(input, reply) ->
      case state.pg {
        Some(conn) -> {
          let res =
            pg_repo.register_org_and_user(
              conn,
              input.legal_form,
              input.bin_iin,
              input.company_name,
              input.role_type,
              input.full_name,
              input.phone,
              input.email,
              input.password,
            )
          process.send(reply, res)
          actor.continue(state)
        }
        None -> handle_mem_register(state, input, reply)
      }

    Authenticate(identifier, password, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.authenticate_user(conn, identifier, password),
          )
          actor.continue(state)
        }
        None -> handle_mem_auth(state, identifier, password, reply)
      }

    GetSession(user_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.get_session_by_user_id(conn, user_id))
          actor.continue(state)
        }
        None -> {
          let res = case dict.get(state.users, user_id) {
            Ok(stored) ->
              case dict.get(state.orgs, stored.profile.organization_id) {
                Ok(org) -> Ok(#(stored.profile, org))
                Error(Nil) -> Error(Nil)
              }
            Error(Nil) -> Error(Nil)
          }
          process.send(reply, res)
          actor.continue(state)
        }
      }

    ListVehicles(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_vehicles(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.vehicles, fn(v) { v.organization_id == org_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AddVehicle(vehicle, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_vehicle(conn, vehicle))
          actor.continue(state)
        }
        None -> {
          let next = StoreState(..state, vehicles: [vehicle, ..state.vehicles])
          process.send(reply, Ok(vehicle))
          actor.continue(next)
        }
      }

    ListDrivers(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_drivers(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.drivers, fn(d) { d.organization_id == org_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AddDriver(driver, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_driver(conn, driver))
          actor.continue(state)
        }
        None -> {
          let next = StoreState(..state, drivers: [driver, ..state.drivers])
          process.send(reply, Ok(driver))
          actor.continue(next)
        }
      }

    ListCalendar(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_calendar(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let org_veh_ids =
            state.vehicles
            |> list.filter(fn(v) { v.organization_id == org_id })
            |> list.map(fn(v) { v.id })
          let items =
            list.filter(state.calendar, fn(e) {
              list.contains(org_veh_ids, e.vehicle_id)
            })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AddCalendarEntry(entry, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_calendar_entry(conn, entry))
          actor.continue(state)
        }
        None -> {
          let next = StoreState(..state, calendar: [entry, ..state.calendar])
          process.send(reply, Ok(entry))
          actor.continue(next)
        }
      }

    ListDocuments(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_documents(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.documents, fn(d) { d.organization_id == org_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AddDocument(doc, reply) ->
      case state.pg {
        Some(conn) -> {
          let zero_sha = string.repeat("0", 64)
          process.send(reply, pg_repo.insert_document(conn, doc, zero_sha))
          actor.continue(state)
        }
        None -> {
          let updated_orgs = case dict.get(state.orgs, doc.organization_id) {
            Ok(org) if org.verification_status == verification.Unverified ->
              dict.insert(
                state.orgs,
                org.id,
                Organization(
                  ..org,
                  verification_status: verification.DocumentsUploaded,
                ),
              )
            _ -> state.orgs
          }
          let next =
            StoreState(..state, orgs: updated_orgs, documents: [
              doc,
              ..state.documents
            ])
          process.send(reply, Ok(doc))
          actor.continue(next)
        }
      }

    ModerateOrg(org_id, status, note, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.moderate_organization(conn, org_id, status, note),
          )
          actor.continue(state)
        }
        None -> {
          case dict.get(state.orgs, org_id) {
            Error(Nil) -> {
              process.send(reply, Error("Организация не найдена"))
              actor.continue(state)
            }
            Ok(org) -> {
              let updated =
                Organization(
                  ..org,
                  verification_status: status,
                  verification_note: note,
                )
              let next =
                StoreState(
                  ..state,
                  orgs: dict.insert(state.orgs, org_id, updated),
                )
              process.send(reply, Ok(updated))
              actor.continue(next)
            }
          }
        }
      }

    ListCargos(reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_cargos(conn))
          actor.continue(state)
        }
        None -> {
          process.send(reply, state.cargos)
          actor.continue(state)
        }
      }

    AddCargo(input, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_cargo(conn, input))
          actor.continue(state)
        }
        None -> {
          let org = dict.get(state.orgs, input.shipper_org_id)
          let shipper_name = case org {
            Ok(o) -> o.name
            Error(Nil) -> "Заказчик"
          }
          let shipper_ver = case org {
            Ok(o) -> o.verification_status
            Error(Nil) -> verification.Unverified
          }
          let cargo =
            CargoSummary(
              id: security.random_id("crg"),
              code: "CRG-2026-"
                <> string.uppercase(string.slice(security.random_id(""), 1, 5)),
              origin_city: input.origin_city,
              destination_city: input.destination_city,
              corridor: input.corridor,
              cargo_name: input.cargo_name,
              weight_tons: input.weight_tons,
              body_type: input.body_type,
              price_kzt: input.price_kzt,
              payment_model: input.payment_model,
              shipper_name:,
              shipper_verification: shipper_ver,
              is_backhaul: list.contains(
                ["RU-KZ", "CN-KZ", "UZ-KZ"],
                input.corridor,
              ),
            )
          let next =
            StoreState(
              ..state,
              cargos: [cargo, ..state.cargos],
              cargo_owners: dict.insert(
                state.cargo_owners,
                cargo.id,
                input.shipper_org_id,
              ),
            )
          process.send(reply, Ok(cargo))
          actor.continue(next)
        }
      }

    ListTrucks(reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_trucks(conn))
          actor.continue(state)
        }
        None -> {
          process.send(reply, state.trucks)
          actor.continue(state)
        }
      }

    AddTruck(input, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_truck(conn, input))
          actor.continue(state)
        }
        None -> {
          let maybe_veh =
            list.find(state.vehicles, fn(v) { v.id == input.vehicle_id })
          case maybe_veh {
            Error(Nil) -> {
              process.send(reply, Error("Автомобиль не найден в автопарке"))
              actor.continue(state)
            }
            Ok(v) -> {
              let org = dict.get(state.orgs, input.carrier_org_id)
              let carrier_name = case org {
                Ok(o) -> o.name
                Error(Nil) -> v.owner_name
              }
              let carrier_ver = case org {
                Ok(o) -> o.verification_status
                Error(Nil) -> v.verification_status
              }
              let trk =
                TruckAvailability(
                  id: security.random_id("trk"),
                  carrier_org_id: input.carrier_org_id,
                  carrier_name:,
                  carrier_verification: carrier_ver,
                  vehicle_id: v.id,
                  vehicle_label: v.brand_model,
                  plate_number: v.plate_number,
                  body_type: v.body_type,
                  capacity_tons: v.capacity_tons,
                  volume_m3: v.volume_m3,
                  location_city: input.location_city,
                  desired_directions: input.desired_directions,
                  available_from: input.available_from,
                  backhaul_ready: input.backhaul_ready,
                  status: "active",
                )
              let next = StoreState(..state, trucks: [trk, ..state.trucks])
              process.send(reply, Ok(trk))
              actor.continue(next)
            }
          }
        }
      }

    MatchBackhaul(criteria, reply) -> {
      let candidates = case state.pg {
        Some(conn) ->
          pg_repo.find_cargos_with_distance(conn, criteria.truck_city)
        None ->
          list.map(state.cargos, fn(c) {
            let dist = case
              string.lowercase(c.origin_city)
              == string.lowercase(criteria.truck_city)
            {
              True -> 12.0
              False -> 450.0
            }
            #(c, dist)
          })
      }
      process.send(reply, matching.rank_matches(candidates, criteria))
      actor.continue(state)
    }

    CreateOtp(target, channel, purpose, code_hash, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.create_otp_challenge(
              conn,
              target,
              channel,
              purpose,
              code_hash,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let id = security.random_id("otp")
          let entry =
            MemOtp(target:, purpose:, code_hash:, attempts: 0, consumed: False)
          let next = StoreState(..state, otps: [entry, ..state.otps])
          process.send(reply, Ok(id))
          actor.continue(next)
        }
      }

    VerifyOtp(target, purpose, code_hash, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.verify_and_consume_otp(conn, target, purpose, code_hash),
          )
          actor.continue(state)
        }
        None -> {
          let found =
            list.find(state.otps, fn(o) {
              o.target == target && o.purpose == purpose && !o.consumed
            })
          case found {
            Error(Nil) -> {
              process.send(
                reply,
                Error("Код истёк или не найден. Запросите новый код"),
              )
              actor.continue(state)
            }
            Ok(otp) ->
              case otp.attempts >= 5 {
                True -> {
                  process.send(
                    reply,
                    Error("Превышено число попыток. Запросите новый код"),
                  )
                  actor.continue(state)
                }
                False ->
                  case otp.code_hash == code_hash {
                    True -> {
                      let updated =
                        list.map(state.otps, fn(o) {
                          case o == otp {
                            True -> MemOtp(..o, consumed: True)
                            False -> o
                          }
                        })
                      process.send(reply, Ok(Nil))
                      actor.continue(StoreState(..state, otps: updated))
                    }
                    False -> {
                      let updated =
                        list.map(state.otps, fn(o) {
                          case o == otp {
                            True -> MemOtp(..o, attempts: o.attempts + 1)
                            False -> o
                          }
                        })
                      process.send(reply, Error("Неверный код подтверждения"))
                      actor.continue(StoreState(..state, otps: updated))
                    }
                  }
              }
          }
        }
      }

    FindOrProvisionByPhone(phone, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.find_or_provision_user_by_phone(conn, phone),
          )
          actor.continue(state)
        }
        None -> {
          let existing =
            state.users
            |> dict.values
            |> list.find(fn(u) { u.profile.phone == phone })
          case existing {
            Ok(stored) ->
              case dict.get(state.orgs, stored.profile.organization_id) {
                Ok(org) -> {
                  process.send(reply, Ok(Some(#(stored.profile, org))))
                  actor.continue(state)
                }
                Error(Nil) -> {
                  process.send(reply, Ok(None))
                  actor.continue(state)
                }
              }
            Error(Nil) -> {
              case list.find(state.drivers, fn(d) { d.phone == phone }) {
                Ok(drv) ->
                  case dict.get(state.orgs, drv.organization_id) {
                    Ok(org) -> {
                      let uid = security.random_id("usr")
                      let profile =
                        UserProfile(
                          id: uid,
                          organization_id: drv.organization_id,
                          full_name: drv.full_name,
                          phone: drv.phone,
                          email: None,
                          user_role: "driver",
                        )
                      let next =
                        StoreState(
                          ..state,
                          users: dict.insert(
                            state.users,
                            uid,
                            StoredUser(profile:, password_hash: None),
                          ),
                        )
                      process.send(reply, Ok(Some(#(profile, org))))
                      actor.continue(next)
                    }
                    Error(Nil) -> {
                      process.send(reply, Ok(None))
                      actor.continue(state)
                    }
                  }
                Error(Nil) -> {
                  process.send(reply, Ok(None))
                  actor.continue(state)
                }
              }
            }
          }
        }
      }

    CreateUserSession(user_id, refresh_hash, device_label, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.create_user_session(
              conn,
              user_id,
              refresh_hash,
              device_label,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let sid = security.random_id("ses")
          let entry =
            MemSession(
              id: sid,
              user_id:,
              refresh_hash:,
              device_label:,
              revoked: False,
            )
          let next = StoreState(..state, sessions: [entry, ..state.sessions])
          process.send(reply, Ok(sid))
          actor.continue(next)
        }
      }

    IsSessionActive(session_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.is_session_active(conn, session_id))
          actor.continue(state)
        }
        None -> {
          let active =
            list.any(state.sessions, fn(s) { s.id == session_id && !s.revoked })
          process.send(reply, active)
          actor.continue(state)
        }
      }

    RotateSession(old_hash, new_hash, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.rotate_refresh_session(conn, old_hash, new_hash),
          )
          actor.continue(state)
        }
        None -> {
          case
            list.find(state.sessions, fn(s) {
              s.refresh_hash == old_hash && !s.revoked
            })
          {
            Error(Nil) -> {
              process.send(
                reply,
                Error("Сессия отозвана или refresh-токен недействителен"),
              )
              actor.continue(state)
            }
            Ok(ses) ->
              case dict.get(state.users, ses.user_id) {
                Ok(stored) ->
                  case dict.get(state.orgs, stored.profile.organization_id) {
                    Ok(org) -> {
                      let updated =
                        list.map(state.sessions, fn(s) {
                          case s.id == ses.id {
                            True -> MemSession(..s, refresh_hash: new_hash)
                            False -> s
                          }
                        })
                      process.send(reply, Ok(#(ses.id, stored.profile, org)))
                      actor.continue(StoreState(..state, sessions: updated))
                    }
                    Error(Nil) -> {
                      process.send(reply, Error("Организация не найдена"))
                      actor.continue(state)
                    }
                  }
                Error(Nil) -> {
                  process.send(reply, Error("Пользователь не найден"))
                  actor.continue(state)
                }
              }
          }
        }
      }

    ListUserSessions(user_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_user_sessions(conn, user_id))
          actor.continue(state)
        }
        None -> {
          let items =
            state.sessions
            |> list.filter(fn(s) { s.user_id == user_id })
            |> list.map(fn(s) {
              UserSessionInfo(
                id: s.id,
                device_label: s.device_label,
                created_at: "2026-12-10T10:00:00Z",
                last_used_at: "2026-12-10T10:00:00Z",
                revoked: s.revoked,
              )
            })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    RevokeUserSession(user_id, session_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.revoke_user_session(conn, user_id, session_id),
          )
          actor.continue(state)
        }
        None -> {
          let exists =
            list.any(state.sessions, fn(s) {
              s.id == session_id && s.user_id == user_id && !s.revoked
            })
          case exists {
            False -> {
              process.send(reply, Error("Активная сессия не найдена"))
              actor.continue(state)
            }
            True -> {
              let updated =
                list.map(state.sessions, fn(s) {
                  case s.id == session_id && s.user_id == user_id {
                    True -> MemSession(..s, revoked: True)
                    False -> s
                  }
                })
              process.send(reply, Ok(Nil))
              actor.continue(StoreState(..state, sessions: updated))
            }
          }
        }
      }

    ListBids(cargo_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_bids_for_cargo(conn, cargo_id))
          actor.continue(state)
        }
        None -> {
          let items = list.filter(state.bids, fn(b) { b.cargo_id == cargo_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    PlaceBid(input, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.insert_bid(conn, input))
          actor.continue(state)
        }
        None -> {
          let org = dict.get(state.orgs, input.carrier_org_id)
          let carrier_name = case org {
            Ok(o) -> o.name
            Error(Nil) -> "Перевозчик"
          }
          let carrier_ver = case org {
            Ok(o) -> o.verification_status
            Error(Nil) -> verification.Unverified
          }
          let bid =
            CargoBid(
              id: security.random_id("bid"),
              cargo_id: input.cargo_id,
              carrier_org_id: input.carrier_org_id,
              carrier_name:,
              carrier_verification: carrier_ver,
              carrier_rating: 4.8,
              vehicle_id: input.vehicle_id,
              driver_id: input.driver_id,
              offered_price_kzt: input.offered_price_kzt,
              estimated_days: input.estimated_days,
              comment: input.comment,
              status: "pending",
              created_at: "2026-12-10T12:00:00Z",
            )
          let next = StoreState(..state, bids: [bid, ..state.bids])
          process.send(reply, Ok(bid))
          actor.continue(next)
        }
      }

    AcceptBid(bid_id, actor_user_id, actor_org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.accept_bid(conn, bid_id, actor_user_id, actor_org_id),
          )
          actor.continue(state)
        }
        None -> {
          case
            list.find(state.bids, fn(b) {
              b.id == bid_id && b.status == "pending"
            })
          {
            Error(Nil) -> {
              process.send(reply, Error("Ставка не найдена или уже обработана"))
              actor.continue(state)
            }
            Ok(bid) -> {
              let owner_id = case dict.get(state.cargo_owners, bid.cargo_id) {
                Ok(oid) -> oid
                Error(Nil) -> actor_org_id
              }
              case owner_id == actor_org_id {
                False -> {
                  process.send(
                    reply,
                    Error("Принять ставку может только заказчик груза"),
                  )
                  actor.continue(state)
                }
                True -> {
                  let cargo_opt =
                    list.find(state.cargos, fn(c) { c.id == bid.cargo_id })
                  let #(origin, dest, corridor, pay_model) = case cargo_opt {
                    Ok(c) -> #(
                      c.origin_city,
                      c.destination_city,
                      c.corridor,
                      c.payment_model,
                    )
                    Error(Nil) -> #("Алматы", "Астана", "KZ", settlement.Safe)
                  }
                  let bd =
                    settlement.calculate(pay_model, bid.offered_price_kzt)
                  let ship =
                    ShipmentSummary(
                      id: security.random_id("shp"),
                      code: "GRZ-2026-"
                        <> string.uppercase(string.slice(
                        security.random_id(""),
                        1,
                        5,
                      )),
                      origin_city: origin,
                      destination_city: dest,
                      stage: shipment.Agreed,
                      payment_model: bd.model,
                      agreed_price_kzt: bd.agreed_price_kzt,
                      platform_fee_kzt: bd.platform_fee_kzt,
                      carrier_payout_kzt: bd.carrier_payout_kzt,
                      gps_sharing_enabled: False,
                    )
                  let accepted = CargoBid(..bid, status: "accepted")
                  let next_bids =
                    list.map(state.bids, fn(b) {
                      case b.id == bid.id, b.cargo_id == bid.cargo_id {
                        True, _ -> accepted
                        False, True -> CargoBid(..b, status: "rejected")
                        False, False -> b
                      }
                    })
                  let meta =
                    MemShipmentMeta(
                      summary: ship,
                      shipper_org_id: owner_id,
                      carrier_org_id: bid.carrier_org_id,
                      corridor:,
                    )
                  let next =
                    StoreState(..state, bids: next_bids, shipments: [
                      meta,
                      ..state.shipments
                    ])
                  process.send(reply, Ok(#(accepted, ship)))
                  actor.continue(next)
                }
              }
            }
          }
        }
      }

    ListShipments(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.list_shipments_for_org(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let items =
            state.shipments
            |> list.filter(fn(m) {
              m.shipper_org_id == org_id || m.carrier_org_id == org_id
            })
            |> list.map(fn(m) { m.summary })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AdvanceShipmentStage(code, target, actor_user_id, actor_label, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.advance_shipment_stage(
              conn,
              code,
              target,
              actor_user_id,
              actor_label,
            ),
          )
          actor.continue(state)
        }
        None -> {
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let is_intl = meta.corridor != "KZ"
              case shipment.transition(meta.summary.stage, target, is_intl) {
                Error(shipment.BorderStageNotApplicableForDomestic) -> {
                  process.send(
                    reply,
                    Error(
                      "Этап прохождения границы не применяется для внутренних рейсов по РК",
                    ),
                  )
                  actor.continue(state)
                }
                Error(shipment.InvalidStageTransition(_, _)) -> {
                  process.send(
                    reply,
                    Error("Недопустимый переход статуса рейса"),
                  )
                  actor.continue(state)
                }
                Ok(next_stage) -> {
                  let updated_sum =
                    ShipmentSummary(..meta.summary, stage: next_stage)
                  let updated_list =
                    list.map(state.shipments, fn(m) {
                      case m.summary.code == code {
                        True -> MemShipmentMeta(..m, summary: updated_sum)
                        False -> m
                      }
                    })
                  process.send(
                    reply,
                    Ok(#(updated_sum, meta.shipper_org_id, meta.carrier_org_id)),
                  )
                  actor.continue(StoreState(..state, shipments: updated_list))
                }
              }
            }
          }
        }
      }

    CreateReview(shipment_id, reviewer_org_id, score, comment, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.create_shipment_review(
              conn,
              shipment_id,
              reviewer_org_id,
              score,
              comment,
            ),
          )
          actor.continue(state)
        }
        None -> {
          case score >= 1 && score <= 5 {
            False -> {
              process.send(reply, Error("Оценка должна быть от 1 до 5"))
              actor.continue(state)
            }
            True ->
              case
                list.find(state.shipments, fn(m) { m.summary.id == shipment_id })
              {
                Error(Nil) -> {
                  process.send(reply, Error("Рейс не найден"))
                  actor.continue(state)
                }
                Ok(meta) -> {
                  let confirmed = case meta.summary.stage {
                    shipment.Delivered | shipment.DocsClosed | shipment.Paid ->
                      True
                    _ -> False
                  }
                  case confirmed {
                    False -> {
                      process.send(
                        reply,
                        Error(
                          "Отзывы доступны только по подтверждённым сделкам (после доставки груза)",
                        ),
                      )
                      actor.continue(state)
                    }
                    True -> {
                      let dup =
                        list.any(state.reviews, fn(r) {
                          r.shipment_id == shipment_id
                          && r.reviewer_org_id == reviewer_org_id
                        })
                      case dup {
                        True -> {
                          process.send(
                            reply,
                            Error("Отзыв по этому рейсу уже оставлен"),
                          )
                          actor.continue(state)
                        }
                        False -> {
                          let target_org_id = case
                            reviewer_org_id == meta.shipper_org_id
                          {
                            True -> meta.carrier_org_id
                            False -> meta.shipper_org_id
                          }
                          let rev =
                            ShipmentReview(
                              id: security.random_id("rev"),
                              shipment_id:,
                              reviewer_org_id:,
                              target_org_id:,
                              score:,
                              comment:,
                              dispute_status: "none",
                              created_at: "2026-12-10T14:00:00Z",
                            )
                          process.send(reply, Ok(rev))
                          actor.continue(
                            StoreState(..state, reviews: [rev, ..state.reviews]),
                          )
                        }
                      }
                    }
                  }
                }
              }
          }
        }
      }

    ListReviews(shipment_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            pg_repo.list_reviews_for_shipment(conn, shipment_id),
          )
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.reviews, fn(r) { r.shipment_id == shipment_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    UpdateShipmentGps(code, enabled, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, pg_repo.update_shipment_gps(conn, code, enabled))
          actor.continue(state)
        }
        None -> {
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let updated =
                ShipmentSummary(..meta.summary, gps_sharing_enabled: enabled)
              let next_list =
                list.map(state.shipments, fn(m) {
                  case m.summary.code == code {
                    True -> MemShipmentMeta(..m, summary: updated)
                    False -> m
                  }
                })
              process.send(reply, Ok(updated))
              actor.continue(StoreState(..state, shipments: next_list))
            }
          }
        }
      }

    HealthCheck(reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, #("postgresql", pg_repo.ping(conn)))
          actor.continue(state)
        }
        None -> {
          process.send(reply, #("memory_otp", True))
          actor.continue(state)
        }
      }

    GetUnifiedCard(code, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage2_pg_repo.get_unified_card(conn, code))
          actor.continue(state)
        }
        None -> {
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Карточка перевозки не найдена"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let #(sh_name, sh_bin) = case
                dict.get(state.orgs, meta.shipper_org_id)
              {
                Ok(o) -> #(o.name, o.bin_iin)
                Error(Nil) -> #("Заказчик", "000000000000")
              }
              let #(cr_name, cr_bin) = case
                dict.get(state.orgs, meta.carrier_org_id)
              {
                Ok(o) -> #(o.name, o.bin_iin)
                Error(Nil) -> #("Перевозчик", "000000000000")
              }
              let doc_ids = case
                dict.get(state.shipment_docs, meta.summary.id)
              {
                Ok(ids) -> ids
                Error(Nil) -> []
              }
              let docs =
                list.filter(state.documents, fn(d) {
                  list.contains(doc_ids, d.id)
                })
              let msgs =
                list.filter(state.messages, fn(m) {
                  m.shipment_id == meta.summary.id
                })
                |> list.reverse
              let audit =
                list.filter(state.audit_log, fn(a) {
                  a.shipment_id == meta.summary.id
                })
              let revs =
                list.filter(state.reviews, fn(r) {
                  r.shipment_id == meta.summary.id
                })
              process.send(
                reply,
                Ok(UnifiedShipmentCard(
                  shipment: meta.summary,
                  shipper_name: sh_name,
                  shipper_bin: sh_bin,
                  carrier_name: cr_name,
                  carrier_bin: cr_bin,
                  documents: docs,
                  messages: msgs,
                  audit_log: audit,
                  reviews: revs,
                )),
              )
              actor.continue(state)
            }
          }
        }
      }

    AddChatMessage(
      code,
      sender_user_id,
      sender_name,
      sender_role_label,
      message_kind,
      body,
      attachment_doc_id,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.add_chat_message(
              conn,
              code,
              sender_user_id,
              sender_name,
              sender_role_label,
              message_kind,
              body,
              attachment_doc_id,
            ),
          )
          actor.continue(state)
        }
        None -> {
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let msg =
                ChatMessage(
                  id: security.random_id("msg"),
                  shipment_id: meta.summary.id,
                  sender_name:,
                  sender_role_label:,
                  message_kind:,
                  body:,
                  attachment_doc_id:,
                  created_at: "2026-12-10T16:10:00Z",
                )
              let next = StoreState(..state, messages: [msg, ..state.messages])
              process.send(
                reply,
                Ok(#(msg, meta.shipper_org_id, meta.carrier_org_id)),
              )
              actor.continue(next)
            }
          }
        }
      }

    GenerateShipmentDoc(
      code,
      doc_kind,
      actor_user_id,
      actor_org_id,
      actor_label,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.generate_shipment_document(
              conn,
              code,
              doc_kind,
              actor_user_id,
              actor_org_id,
              actor_label,
            ),
          )
          actor.continue(state)
        }
        None -> {
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let #(sh_name, sh_bin) = case
                dict.get(state.orgs, meta.shipper_org_id)
              {
                Ok(o) -> #(o.name, o.bin_iin)
                Error(Nil) -> #("Заказчик", "000000000000")
              }
              let #(cr_name, cr_bin) = case
                dict.get(state.orgs, meta.carrier_org_id)
              {
                Ok(o) -> #(o.name, o.bin_iin)
                Error(Nil) -> #("Перевозчик", "000000000000")
              }
              case
                doc_generator.generate(
                  doc_kind,
                  meta.summary,
                  sh_name,
                  sh_bin,
                  cr_name,
                  cr_bin,
                  "2026-12-10",
                )
              {
                Error(e) -> {
                  process.send(reply, Error(e))
                  actor.continue(state)
                }
                Ok(gen) -> {
                  let doc =
                    DocumentRecord(
                      id: security.random_id("doc"),
                      organization_id: actor_org_id,
                      category: gen.category,
                      doc_type: gen.doc_type,
                      title: gen.title,
                      s3_bucket: "gruz-legal-archive-5y",
                      s3_key: gen.s3_key,
                      mime_type: "application/pdf",
                      eds_signed: False,
                      expires_at: None,
                      retention_until: gen.retention_until,
                      legal_hold: False,
                    )
                  let prev_ids = case
                    dict.get(state.shipment_docs, meta.summary.id)
                  {
                    Ok(ids) -> ids
                    Error(Nil) -> []
                  }
                  let ev =
                    AuditEvent(
                      id: list.length(state.audit_log) + 1,
                      shipment_id: meta.summary.id,
                      actor_label:,
                      event_type: "document_generated",
                      summary: "Сформирован документ: " <> doc.title,
                      created_at: "2026-12-10T16:15:00Z",
                    )
                  let next =
                    StoreState(
                      ..state,
                      documents: [doc, ..state.documents],
                      shipment_docs: dict.insert(
                        state.shipment_docs,
                        meta.summary.id,
                        [doc.id, ..prev_ids],
                      ),
                      audit_log: [ev, ..state.audit_log],
                    )
                  process.send(reply, Ok(doc))
                  actor.continue(next)
                }
              }
            }
          }
        }
      }

    SignDocumentEds(doc_id, signer_name, signer_bin, cms_b64, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.sign_document_eds(
              conn,
              doc_id,
              signer_name,
              signer_bin,
              cms_b64,
            ),
          )
          actor.continue(state)
        }
        None -> {
          case
            eds_verifier.verify_cms_signature(
              cms_b64,
              signer_name,
              signer_bin,
              "2026-12-10",
            )
          {
            Error(e) -> {
              process.send(reply, Error(e))
              actor.continue(state)
            }
            Ok(_) ->
              case list.find(state.documents, fn(d) { d.id == doc_id }) {
                Error(Nil) -> {
                  process.send(reply, Error("Документ не найден"))
                  actor.continue(state)
                }
                Ok(doc) -> {
                  let signed_doc = DocumentRecord(..doc, eds_signed: True)
                  let next_docs =
                    list.map(state.documents, fn(d) {
                      case d.id == doc_id {
                        True -> signed_doc
                        False -> d
                      }
                    })
                  let linked_ship =
                    state.shipment_docs
                    |> dict.to_list
                    |> list.find(fn(pair) { list.contains(pair.1, doc_id) })
                  let next_audit = case linked_ship {
                    Ok(#(sid, _)) -> [
                      AuditEvent(
                        id: list.length(state.audit_log) + 1,
                        shipment_id: sid,
                        actor_label: signer_name,
                        event_type: "document_signed_eds",
                        summary: "Подписан ЭЦП: " <> doc.title,
                        created_at: "2026-12-10T16:16:00Z",
                      ),
                      ..state.audit_log
                    ]
                    Error(Nil) -> state.audit_log
                  }
                  process.send(reply, Ok(signed_doc))
                  actor.continue(
                    StoreState(
                      ..state,
                      documents: next_docs,
                      audit_log: next_audit,
                    ),
                  )
                }
              }
          }
        }
      }

    SetDocumentLegalHold(doc_id, hold, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.set_document_legal_hold(conn, doc_id, hold),
          )
          actor.continue(state)
        }
        None -> {
          case list.find(state.documents, fn(d) { d.id == doc_id }) {
            Error(Nil) -> {
              process.send(reply, Error("Документ не найден"))
              actor.continue(state)
            }
            Ok(doc) -> {
              let updated = DocumentRecord(..doc, legal_hold: hold)
              let next_docs =
                list.map(state.documents, fn(d) {
                  case d.id == doc_id {
                    True -> updated
                    False -> d
                  }
                })
              let linked_ship =
                state.shipment_docs
                |> dict.to_list
                |> list.find(fn(pair) { list.contains(pair.1, doc_id) })
              let next_audit = case linked_ship {
                Ok(#(sid, _)) -> [
                  AuditEvent(
                    id: list.length(state.audit_log) + 1,
                    shipment_id: sid,
                    actor_label: "Архив 5 лет",
                    event_type: "document_legal_hold",
                    summary: case hold {
                      True -> "Активирован Legal Hold: " <> doc.title
                      False -> "Снят Legal Hold: " <> doc.title
                    },
                    created_at: "2026-12-10T16:17:00Z",
                  ),
                  ..state.audit_log
                ]
                Error(Nil) -> state.audit_log
              }
              process.send(reply, Ok(updated))
              actor.continue(
                StoreState(..state, documents: next_docs, audit_log: next_audit),
              )
            }
          }
        }
      }

    SearchArchive(query, category, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.search_archive(conn, query, category),
          )
          actor.continue(state)
        }
        None -> {
          let q = string.lowercase(string.trim(query))
          let entries =
            state.documents
            |> list.filter(fn(d) {
              let ok_cat =
                category == "" || category == "ALL" || d.category == category
              let org = dict.get(state.orgs, d.organization_id)
              let org_str = case org {
                Ok(o) -> string.lowercase(o.name <> " " <> o.bin_iin)
                Error(Nil) -> ""
              }
              let ok_q =
                q == ""
                || string.contains(string.lowercase(d.title), q)
                || string.contains(string.lowercase(d.s3_key), q)
                || string.contains(org_str, q)
              ok_cat && ok_q
            })
            |> list.map(fn(d) {
              let #(org_name, org_bin) = case
                dict.get(state.orgs, d.organization_id)
              {
                Ok(o) -> #(o.name, o.bin_iin)
                Error(Nil) -> #("Компания", "")
              }
              ArchiveEntry(
                document: d,
                shipment_code: Some("GRZ-2026-0842"),
                org_name:,
                org_bin:,
                route_label: Some("Алматы → Урумчи"),
              )
            })
          process.send(reply, entries)
          actor.continue(state)
        }
      }

    ListCrmLeads(reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage2_pg_repo.list_crm_leads(conn))
          actor.continue(state)
        }
        None -> {
          process.send(reply, state.crm_leads)
          actor.continue(state)
        }
      }

    AddCrmLead(input, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage2_pg_repo.insert_crm_lead(conn, input))
          actor.continue(state)
        }
        None -> {
          let lead =
            CrmLead(
              id: security.random_id("lead"),
              company_name: input.company_name,
              bin_iin: input.bin_iin,
              segment: input.segment,
              industry: input.industry,
              contact_name: input.contact_name,
              phone: input.phone,
              email: input.email,
              stage: "new",
              manager_name: input.manager_name,
              proposal_summary: input.proposal_summary,
              next_action_at: Some("2026-12-12T10:00:00Z"),
              created_at: "2026-12-10T16:20:00Z",
            )
          let next = StoreState(..state, crm_leads: [lead, ..state.crm_leads])
          process.send(reply, Ok(lead))
          actor.continue(next)
        }
      }

    UpdateCrmStage(lead_id, stage, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.update_crm_lead_stage(conn, lead_id, stage),
          )
          actor.continue(state)
        }
        None -> {
          case list.find(state.crm_leads, fn(l) { l.id == lead_id }) {
            Error(Nil) -> {
              process.send(reply, Error("Клиент в CRM не найден"))
              actor.continue(state)
            }
            Ok(lead) -> {
              let updated = CrmLead(..lead, stage: stage)
              let next_leads =
                list.map(state.crm_leads, fn(l) {
                  case l.id == lead_id {
                    True -> updated
                    False -> l
                  }
                })
              process.send(reply, Ok(updated))
              actor.continue(StoreState(..state, crm_leads: next_leads))
            }
          }
        }
      }

    ListCrmActivities(lead_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage2_pg_repo.list_crm_activities(conn, lead_id))
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.crm_activities, fn(a) { a.lead_id == lead_id })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    AddCrmActivity(lead_id, activity_kind, body, actor_name, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage2_pg_repo.insert_crm_activity(
              conn,
              lead_id,
              activity_kind,
              body,
              actor_name,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let act =
            CrmActivity(
              id: security.random_id("act"),
              lead_id:,
              activity_kind:,
              body:,
              actor_name:,
              created_at: "2026-12-10T16:25:00Z",
            )
          let next =
            StoreState(..state, crm_activities: [act, ..state.crm_activities])
          process.send(reply, Ok(act))
          actor.continue(next)
        }
      }

    GetShipmentLogisticsBundle(code, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.get_shipment_logistics_bundle(conn, code),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let sid = meta.summary.id
              let share_url = case
                meta.summary.gps_sharing_enabled,
                dict.get(state.gps_share_tokens, sid)
              {
                True, Ok(tok) -> Some("/track/" <> tok)
                _, _ -> None
              }
              let bundle =
                ShipmentLogisticsBundle(
                  shipment_code: meta.summary.code,
                  corridor: meta.corridor,
                  gps_sharing_enabled: meta.summary.gps_sharing_enabled,
                  gps_share_url: share_url,
                  border_bookings: list.filter(state.border_bookings, fn(b) {
                    b.shipment_id == sid
                  }),
                  broker_requests: list.filter(state.broker_requests, fn(r) {
                    r.shipment_id == sid
                  }),
                  insurance_policies: list.filter(
                    state.insurance_policies,
                    fn(p) { p.shipment_id == sid },
                  ),
                  gps_pings: list.filter(state.gps_pings, fn(g) {
                    g.shipment_id == sid
                  }),
                  safe_escrow: case dict.get(state.safe_escrows, sid) {
                    Ok(e) -> Some(e)
                    Error(Nil) -> None
                  },
                  required_permits: insurance_and_permits.required_permits_for_corridor(
                    meta.corridor,
                  ),
                )
              process.send(reply, Ok(bundle))
              actor.continue(state)
            }
          }
      }

    CreateBorderBooking(
      code,
      org_id,
      driver_id,
      tractor_id,
      checkpoint,
      slot_at,
      ticket_no,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.create_border_booking(
              conn,
              code,
              org_id,
              driver_id,
              tractor_id,
              checkpoint,
              slot_at,
              ticket_no,
            ),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let drv =
                list.find(state.drivers, fn(d) { d.id == driver_id })
                |> option.from_result
              let veh =
                list.find(state.vehicles, fn(v) { v.id == tractor_id })
                |> option.from_result
              let #(drv_name, lic_exp, pass_exp) = case drv {
                Some(d) -> #(
                  d.full_name,
                  d.license_expires_at,
                  d.passport_expires_at,
                )
                None -> #("Серик Нурланов", "2029-05-14", Some("2031-11-20"))
              }
              let plate = case veh {
                Some(v) -> v.plate_number
                None -> "02 745 KZ 02"
              }
              case
                cargoruqsat.prepare_booking(
                  checkpoint,
                  slot_at,
                  lic_exp,
                  pass_exp,
                  plate,
                )
              {
                Error(err) -> {
                  process.send(reply, Error(err))
                  actor.continue(state)
                }
                Ok(prefill) -> {
                  let status = case ticket_no {
                    Some(t) if t != "" -> "booked"
                    _ -> "prepared"
                  }
                  let booking =
                    BorderBooking(
                      id: security.random_id("cgr"),
                      shipment_id: meta.summary.id,
                      shipment_code: meta.summary.code,
                      driver_name: drv_name,
                      tractor_plate: plate,
                      checkpoint:,
                      slot_at:,
                      integration_mode: prefill.integration_mode,
                      handoff_url: Some(prefill.handoff_url),
                      external_ticket_no: ticket_no,
                      status:,
                      disclaimer: prefill.disclaimer,
                    )
                  let audit =
                    AuditEvent(
                      id: list.length(state.audit_log) + 1,
                      shipment_id: meta.summary.id,
                      actor_label: "CarGoRuqsat",
                      event_type: "border_queue_prepared",
                      summary: "Подготовлена очередь CarGoRuqsat: "
                        <> checkpoint,
                      created_at: "2026-12-10T17:10:00Z",
                    )
                  let next =
                    StoreState(
                      ..state,
                      border_bookings: [booking, ..state.border_bookings],
                      audit_log: [audit, ..state.audit_log],
                    )
                  process.send(reply, Ok(booking))
                  actor.continue(next)
                }
              }
            }
          }
      }

    ConfirmBorderTicket(booking_id, ticket_no, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.confirm_border_ticket(conn, booking_id, ticket_no),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.border_bookings, fn(b) { b.id == booking_id }) {
            Error(Nil) -> {
              process.send(reply, Error("Бронирование CarGoRuqsat не найдено"))
              actor.continue(state)
            }
            Ok(b) -> {
              let clean = string.trim(ticket_no)
              let updated =
                BorderBooking(
                  ..b,
                  external_ticket_no: Some(clean),
                  status: "booked",
                )
              let next_bookings =
                list.map(state.border_bookings, fn(item) {
                  case item.id == booking_id {
                    True -> updated
                    False -> item
                  }
                })
              let doc =
                DocumentRecord(
                  id: security.random_id("doc"),
                  organization_id: "org-demo-carrier",
                  category: "border",
                  doc_type: "cargoruqsat_ticket",
                  title: "Талон CarGoRuqsat №"
                    <> clean
                    <> " ("
                    <> b.checkpoint
                    <> ")",
                  s3_bucket: "gruz-legal-archive-5y",
                  s3_key: "shipments/"
                    <> b.shipment_code
                    <> "/border/"
                    <> clean
                    <> ".pdf",
                  mime_type: "application/pdf",
                  eds_signed: False,
                  expires_at: None,
                  retention_until: "2031-12-10",
                  legal_hold: False,
                )
              let prev_ids = case dict.get(state.shipment_docs, b.shipment_id) {
                Ok(ids) -> ids
                Error(Nil) -> []
              }
              let audit =
                AuditEvent(
                  id: list.length(state.audit_log) + 1,
                  shipment_id: b.shipment_id,
                  actor_label: "CarGoRuqsat",
                  event_type: "border_ticket_attached",
                  summary: "Прикреплён талон CarGoRuqsat №" <> clean,
                  created_at: "2026-12-10T17:12:00Z",
                )
              let next =
                StoreState(
                  ..state,
                  border_bookings: next_bookings,
                  documents: [doc, ..state.documents],
                  shipment_docs: dict.insert(
                    state.shipment_docs,
                    b.shipment_id,
                    [doc.id, ..prev_ids],
                  ),
                  audit_log: [audit, ..state.audit_log],
                )
              process.send(reply, Ok(updated))
              actor.continue(next)
            }
          }
      }

    ListCustomsBrokers(corridor, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.list_customs_brokers(conn, corridor),
          )
          actor.continue(state)
        }
        None -> {
          let clean = string.uppercase(string.trim(corridor))
          let items = case clean == "" || clean == "ALL" {
            True -> state.customs_brokers
            False ->
              list.filter(state.customs_brokers, fn(b) {
                list.contains(b.corridors, clean)
              })
          }
          process.send(reply, items)
          actor.continue(state)
        }
      }

    CreateBrokerRequest(code, broker_id, requester_org_id, notes, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.create_broker_request(
              conn,
              code,
              broker_id,
              requester_org_id,
              notes,
            ),
          )
          actor.continue(state)
        }
        None ->
          case
            list.find(state.shipments, fn(m) { m.summary.code == code }),
            list.find(state.customs_brokers, fn(b) { b.id == broker_id })
          {
            Ok(meta), Ok(broker) -> {
              let req =
                BrokerRequest(
                  id: security.random_id("brk"),
                  shipment_id: meta.summary.id,
                  broker_id: broker.id,
                  broker_name: broker.company_name,
                  corridor: meta.corridor,
                  notes:,
                  status: "requested",
                  created_at: "2026-12-10T17:15:00Z",
                )
              let audit =
                AuditEvent(
                  id: list.length(state.audit_log) + 1,
                  shipment_id: meta.summary.id,
                  actor_label: "Таможня",
                  event_type: "broker_requested",
                  summary: "Запрос таможенному брокеру: " <> broker.company_name,
                  created_at: "2026-12-10T17:15:00Z",
                )
              let next =
                StoreState(
                  ..state,
                  broker_requests: [req, ..state.broker_requests],
                  audit_log: [audit, ..state.audit_log],
                )
              process.send(reply, Ok(req))
              actor.continue(next)
            }
            _, _ -> {
              process.send(reply, Error("Рейс или таможенный брокер не найден"))
              actor.continue(state)
            }
          }
      }

    ListPermits(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage3_pg_repo.list_permits(conn, org_id))
          actor.continue(state)
        }
        None -> {
          let items =
            list.filter(state.intl_permits, fn(p) {
              p.organization_id == org_id
            })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    CreatePermit(
      org_id,
      shipment_code,
      permit_kind,
      corridor,
      permit_number,
      issuer,
      expires_at,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.create_permit(
              conn,
              org_id,
              shipment_code,
              permit_kind,
              corridor,
              permit_number,
              issuer,
              expires_at,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let p =
            IntlPermit(
              id: security.random_id("prm"),
              organization_id: org_id,
              shipment_code:,
              permit_kind:,
              corridor:,
              permit_number:,
              issuer:,
              expires_at:,
              status: "active",
            )
          let next =
            StoreState(..state, intl_permits: [p, ..state.intl_permits])
          process.send(reply, Ok(p))
          actor.continue(next)
        }
      }

    CreateInsuranceQuote(
      code,
      org_id,
      insurer_name,
      coverage_type,
      cargo_value_kzt,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.create_insurance_quote(
              conn,
              code,
              org_id,
              insurer_name,
              coverage_type,
              cargo_value_kzt,
            ),
          )
          actor.continue(state)
        }
        None ->
          case
            list.find(state.shipments, fn(m) { m.summary.code == code }),
            insurance_and_permits.calculate_quote(
              insurer_name,
              coverage_type,
              cargo_value_kzt,
            )
          {
            Ok(meta), Ok(q) -> {
              let pol =
                InsurancePolicy(
                  id: security.random_id("ins"),
                  shipment_id: meta.summary.id,
                  insurer_name: q.insurer_name,
                  coverage_type: q.coverage_type,
                  cargo_value_kzt: q.cargo_value_kzt,
                  premium_kzt: q.premium_kzt,
                  status: "quoted",
                  policy_number: None,
                  valid_until: None,
                  legal_disclaimer: q.legal_disclaimer,
                )
              let next =
                StoreState(..state, insurance_policies: [
                  pol,
                  ..state.insurance_policies
                ])
              process.send(reply, Ok(pol))
              actor.continue(next)
            }
            _, Error(e) -> {
              process.send(reply, Error(e))
              actor.continue(state)
            }
            Error(Nil), _ -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
          }
      }

    ActivateInsurancePolicy(policy_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.activate_insurance_policy(conn, policy_id),
          )
          actor.continue(state)
        }
        None ->
          case
            list.find(state.insurance_policies, fn(p) { p.id == policy_id })
          {
            Error(Nil) -> {
              process.send(reply, Error("Заявка на страхование не найдена"))
              actor.continue(state)
            }
            Ok(pol) -> {
              let pol_no =
                "POL-KZ-2026-"
                <> string.uppercase(string.slice(security.random_id(""), 1, 6))
              let active =
                InsurancePolicy(
                  ..pol,
                  status: "active_policy",
                  policy_number: Some(pol_no),
                  valid_until: Some("2027-01-10"),
                )
              let next_pols =
                list.map(state.insurance_policies, fn(item) {
                  case item.id == policy_id {
                    True -> active
                    False -> item
                  }
                })
              let doc =
                DocumentRecord(
                  id: security.random_id("doc"),
                  organization_id: "org-demo-carrier",
                  category: "insurance",
                  doc_type: "cargo_insurance_policy",
                  title: "Страховой полис №"
                    <> pol_no
                    <> " ("
                    <> pol.insurer_name
                    <> ")",
                  s3_bucket: "gruz-legal-archive-5y",
                  s3_key: "shipments/"
                    <> pol.shipment_id
                    <> "/insurance/"
                    <> pol_no
                    <> ".pdf",
                  mime_type: "application/pdf",
                  eds_signed: True,
                  expires_at: Some("2027-01-10"),
                  retention_until: "2031-12-10",
                  legal_hold: False,
                )
              let prev_ids = case
                dict.get(state.shipment_docs, pol.shipment_id)
              {
                Ok(ids) -> ids
                Error(Nil) -> []
              }
              let audit =
                AuditEvent(
                  id: list.length(state.audit_log) + 1,
                  shipment_id: pol.shipment_id,
                  actor_label: pol.insurer_name,
                  event_type: "insurance_policy_issued",
                  summary: "Выпущен страховой полис №" <> pol_no,
                  created_at: "2026-12-10T17:18:00Z",
                )
              let next =
                StoreState(
                  ..state,
                  insurance_policies: next_pols,
                  documents: [doc, ..state.documents],
                  shipment_docs: dict.insert(
                    state.shipment_docs,
                    pol.shipment_id,
                    [doc.id, ..prev_ids],
                  ),
                  audit_log: [audit, ..state.audit_log],
                )
              process.send(reply, Ok(active))
              actor.continue(next)
            }
          }
      }

    ToggleGpsSharing(code, enabled, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.toggle_gps_sharing(conn, code, enabled),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let next_ships =
                list.map(state.shipments, fn(m) {
                  case m.summary.code == code {
                    True ->
                      MemShipmentMeta(
                        ..m,
                        summary: ShipmentSummary(
                          ..m.summary,
                          gps_sharing_enabled: enabled,
                        ),
                      )
                    False -> m
                  }
                })
              let #(next_tokens, url) = case enabled {
                True -> {
                  let tok = security.random_id("gps")
                  #(
                    dict.insert(state.gps_share_tokens, meta.summary.id, tok),
                    Some("/track/" <> tok),
                  )
                }
                False -> #(
                  dict.delete(state.gps_share_tokens, meta.summary.id),
                  None,
                )
              }
              process.send(reply, Ok(#(enabled, url)))
              actor.continue(
                StoreState(
                  ..state,
                  shipments: next_ships,
                  gps_share_tokens: next_tokens,
                ),
              )
            }
          }
      }

    RecordGpsPing(code, lat, lng, speed_kmh, source, location_label, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.record_gps_ping(
              conn,
              code,
              lat,
              lng,
              speed_kmh,
              source,
              location_label,
            ),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let ping =
                GpsPing(
                  id: list.length(state.gps_pings) + 1,
                  shipment_id: meta.summary.id,
                  lat:,
                  lng:,
                  speed_kmh:,
                  source:,
                  location_label:,
                  recorded_at: "2026-12-10T17:20:00Z",
                )
              let next =
                StoreState(..state, gps_pings: [ping, ..state.gps_pings])
              process.send(reply, Ok(ping))
              actor.continue(next)
            }
          }
      }

    TransitionSafeEscrow(code, action, prepayment_kzt, dispute_reason, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage3_pg_repo.transition_safe_escrow(
              conn,
              code,
              action,
              prepayment_kzt,
              dispute_reason,
            ),
          )
          actor.continue(state)
        }
        None ->
          case list.find(state.shipments, fn(m) { m.summary.code == code }) {
            Error(Nil) -> {
              process.send(reply, Error("Рейс не найден"))
              actor.continue(state)
            }
            Ok(meta) -> {
              let sid = meta.summary.id
              let current = case dict.get(state.safe_escrows, sid) {
                Ok(e) -> e
                Error(Nil) ->
                  SafeEscrow(
                    id: security.random_id("safe"),
                    shipment_id: sid,
                    provider_name: "Kaspi / Halyk Escrow Partner KZ",
                    provider_ref: Some("SAFE-" <> meta.summary.code),
                    gross_amount_kzt: meta.summary.agreed_price_kzt,
                    platform_fee_kzt: meta.summary.platform_fee_kzt,
                    carrier_payout_kzt: meta.summary.carrier_payout_kzt,
                    prepayment_kzt:,
                    status: "pending_deposit",
                    loading_confirmed_at: None,
                    delivery_confirmed_at: None,
                    dispute_reason: None,
                  )
              }
              let updated = case action {
                "reserve" ->
                  SafeEscrow(..current, status: "reserved", prepayment_kzt:)
                "confirm_loading" ->
                  SafeEscrow(
                    ..current,
                    loading_confirmed_at: Some("2026-12-10T17:22:00Z"),
                  )
                "confirm_delivery_and_release" ->
                  SafeEscrow(
                    ..current,
                    delivery_confirmed_at: Some("2026-12-10T17:25:00Z"),
                    status: "released",
                  )
                "dispute" ->
                  SafeEscrow(
                    ..current,
                    status: "disputed",
                    dispute_reason: Some(option.unwrap(
                      dispute_reason,
                      "Претензия по срокам/сохранности",
                    )),
                  )
                _ -> current
              }
              let audit =
                AuditEvent(
                  id: list.length(state.audit_log) + 1,
                  shipment_id: sid,
                  actor_label: "SAFE Escrow",
                  event_type: "safe_" <> action,
                  summary: "SAFE-расчёт: статус «" <> updated.status <> "»",
                  created_at: "2026-12-10T17:25:00Z",
                )
              let next =
                StoreState(
                  ..state,
                  safe_escrows: dict.insert(state.safe_escrows, sid, updated),
                  audit_log: [audit, ..state.audit_log],
                )
              process.send(reply, Ok(updated))
              actor.continue(next)
            }
          }
      }

    ListWarehouseSlots(reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(reply, stage4_pg_repo.list_warehouse_slots(conn))
          actor.continue(state)
        }
        None -> {
          process.send(reply, state.warehouse_slots)
          actor.continue(state)
        }
      }

    CreateWarehouseSlot(
      org_id,
      warehouse_name,
      city,
      dock_gate,
      slot_date,
      time_window,
      shipment_code,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage4_pg_repo.create_warehouse_slot(
              conn,
              org_id,
              warehouse_name,
              city,
              dock_gate,
              slot_date,
              time_window,
              shipment_code,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let slot =
            WarehouseSlot(
              id: security.random_id("whs"),
              warehouse_name:,
              city:,
              dock_gate:,
              slot_date:,
              time_window:,
              shipment_code:,
              status: "confirmed",
            )
          let next =
            StoreState(..state, warehouse_slots: [slot, ..state.warehouse_slots])
          process.send(reply, Ok(slot))
          actor.continue(next)
        }
      }

    ListRoadsideServices(category, corridor, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage4_pg_repo.list_roadside_services(conn, category, corridor),
          )
          actor.continue(state)
        }
        None -> {
          let cat = string.lowercase(string.trim(category))
          let cor = string.uppercase(string.trim(corridor))
          let items =
            list.filter(state.roadside_services, fn(s) {
              let ok_cat = cat == "" || cat == "all" || s.category == cat
              let ok_cor = cor == "" || cor == "ALL" || s.corridor == cor
              ok_cat && ok_cor
            })
          process.send(reply, items)
          actor.continue(state)
        }
      }

    CreateRoadsideService(
      name,
      category,
      corridor,
      highway_km,
      phone,
      partner_perk,
      lat,
      lng,
      reply,
    ) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage4_pg_repo.create_roadside_service(
              conn,
              name,
              category,
              corridor,
              highway_km,
              phone,
              partner_perk,
              lat,
              lng,
            ),
          )
          actor.continue(state)
        }
        None -> {
          let srv =
            RoadsideService(
              id: security.random_id("rds"),
              name:,
              category:,
              corridor:,
              highway_km:,
              phone:,
              open_24h: True,
              partner_perk:,
              lat:,
              lng:,
              rating_avg: 4.8,
            )
          let next =
            StoreState(..state, roadside_services: [
              srv,
              ..state.roadside_services
            ])
          process.send(reply, Ok(srv))
          actor.continue(next)
        }
      }

    GetCorporateAnalytics(org_id, reply) ->
      case state.pg {
        Some(conn) -> {
          process.send(
            reply,
            stage4_pg_repo.get_corporate_analytics(conn, org_id),
          )
          actor.continue(state)
        }
        None -> {
          let mine =
            list.filter(state.shipments, fn(m) {
              m.shipper_org_id == org_id || m.carrier_org_id == org_id
            })
          let total = list.length(mine)
          let delivered =
            list.count(mine, fn(m) {
              m.summary.stage == shipment.Delivered
              || m.summary.stage == shipment.DocsClosed
              || m.summary.stage == shipment.Paid
            })
          let active = total - delivered
          let total_spend =
            list.fold(mine, 0, fn(acc, m) { acc + m.summary.agreed_price_kzt })
          let avg_price = case total {
            0 -> 0
            n -> total_spend / n
          }
          let safe_count =
            list.count(mine, fn(m) {
              m.summary.payment_model == settlement.Safe
            })
          let safe_pct = case total {
            0 -> 100
            n -> safe_count * 100 / n
          }
          let cn_list = list.filter(mine, fn(m) { m.corridor == "KZ-CN" })
          let kz_list = list.filter(mine, fn(m) { m.corridor == "KZ" })
          let cn_tot =
            list.fold(cn_list, 0, fn(a, m) { a + m.summary.agreed_price_kzt })
          let kz_tot =
            list.fold(kz_list, 0, fn(a, m) { a + m.summary.agreed_price_kzt })
          let cor_stats = [
            CorridorStat(
              corridor: "KZ-CN",
              shipments_count: list.length(cn_list),
              total_kzt: cn_tot,
              avg_kzt: case list.length(cn_list) {
                0 -> 0
                n -> cn_tot / n
              },
            ),
            CorridorStat(
              corridor: "KZ",
              shipments_count: list.length(kz_list),
              total_kzt: kz_tot,
              avg_kzt: case list.length(kz_list) {
                0 -> 0
                n -> kz_tot / n
              },
            ),
          ]
          let analytics =
            CorporateAnalytics(
              total_shipments: total,
              active_shipments: active,
              delivered_shipments: delivered,
              total_spend_kzt: total_spend,
              avg_price_kzt: avg_price,
              safe_share_pct: safe_pct,
              on_time_rate_pct: 96,
              corridor_breakdown: cor_stats,
              carrier_ranking: [
                CarrierRank(
                  carrier_name: "ТОО «АлматыТрансЛогистик»",
                  trips_count: total,
                  on_time_pct: 96,
                  avg_price_kzt: avg_price,
                ),
              ],
              monthly_spend: [
                MonthlySpend(
                  month: "2026-12",
                  total_kzt: total_spend,
                  trips_count: total,
                ),
                MonthlySpend(
                  month: "2026-11",
                  total_kzt: 2_140_000,
                  trips_count: 3,
                ),
                MonthlySpend(
                  month: "2026-10",
                  total_kzt: 1_890_000,
                  trips_count: 3,
                ),
              ],
            )
          process.send(reply, analytics)
          actor.continue(state)
        }
      }

    LogAiAction(org_id, user_id, action_kind, prompt_text, result_json) -> {
      case state.pg {
        Some(conn) ->
          stage4_pg_repo.log_ai_action(
            conn,
            org_id,
            user_id,
            action_kind,
            prompt_text,
            result_json,
          )
        None -> Nil
      }
      actor.continue(state)
    }
  }
}

fn handle_mem_register(
  state: StoreState,
  input: RegisterInput,
  reply: Subject(Result(#(UserProfile, Organization), String)),
) -> actor.Next(StoreState, Message) {
  let phone_taken =
    state.users
    |> dict.values
    |> list.any(fn(u) { u.profile.phone == input.phone })

  let bin_taken =
    state.orgs
    |> dict.values
    |> list.any(fn(o) { o.bin_iin == input.bin_iin })

  case phone_taken, bin_taken {
    True, _ -> {
      process.send(
        reply,
        Error("Пользователь с таким телефоном уже зарегистрирован"),
      )
      actor.continue(state)
    }
    _, True -> {
      process.send(
        reply,
        Error("Организация с таким БИН/ИИН уже зарегистрирована"),
      )
      actor.continue(state)
    }
    False, False -> {
      let org_id = security.random_id("org")
      let user_id = security.random_id("usr")
      let org =
        Organization(
          id: org_id,
          legal_form: input.legal_form,
          bin_iin: input.bin_iin,
          name: input.company_name,
          role_type: input.role_type,
          verification_status: verification.Unverified,
          verification_note: None,
        )
      let profile =
        UserProfile(
          id: user_id,
          organization_id: org_id,
          full_name: input.full_name,
          phone: input.phone,
          email: input.email,
          user_role: "owner",
        )
      let stored =
        StoredUser(
          profile: profile,
          password_hash: Some(security.hash_password(input.password)),
        )
      let next =
        StoreState(
          ..state,
          orgs: dict.insert(state.orgs, org_id, org),
          users: dict.insert(state.users, user_id, stored),
        )
      process.send(reply, Ok(#(profile, org)))
      actor.continue(next)
    }
  }
}

fn handle_mem_auth(
  state: StoreState,
  identifier: String,
  password: String,
  reply: Subject(Result(#(UserProfile, Organization), String)),
) -> actor.Next(StoreState, Message) {
  let found =
    state.users
    |> dict.values
    |> list.find(fn(u) {
      u.profile.phone == identifier || u.profile.email == Some(identifier)
    })

  case found {
    Error(Nil) -> {
      process.send(reply, Error("Неверный телефон/email или пароль"))
      actor.continue(state)
    }
    Ok(stored) -> {
      case stored.password_hash {
        None -> {
          process.send(
            reply,
            Error("Для этого аккаунта настроен вход по SMS-коду (OTP)"),
          )
          actor.continue(state)
        }
        Some(pw_hash) ->
          case security.verify_password(password, pw_hash) {
            False -> {
              process.send(reply, Error("Неверный телефон/email или пароль"))
              actor.continue(state)
            }
            True -> {
              case dict.get(state.orgs, stored.profile.organization_id) {
                Ok(org) -> {
                  process.send(reply, Ok(#(stored.profile, org)))
                  actor.continue(state)
                }
                Error(Nil) -> {
                  process.send(
                    reply,
                    Error("Организация пользователя не найдена"),
                  )
                  actor.continue(state)
                }
              }
            }
          }
      }
    }
  }
}

fn seeded_state(pg: Option(pog.Connection)) -> StoreState {
  let org_id = "org-demo-carrier"
  let user_id = "usr-demo-carrier"

  let demo_org =
    Organization(
      id: org_id,
      legal_form: organization.Too,
      bin_iin: "000000000000",
      name: "ТОО «АлматыТрансЛогистик»",
      role_type: organization.TransportCompany,
      verification_status: verification.Verified,
      verification_note: None,
    )

  let demo_user =
    StoredUser(
      profile: UserProfile(
        id: user_id,
        organization_id: org_id,
        full_name: "Даурен Искаков",
        phone: "+77773194420",
        email: Some("dispatch@almatytrans.kz"),
        user_role: "owner",
      ),
      password_hash: Some(security.hash_password("demo1234")),
    )

  let demo_vehicle =
    Vehicle(
      id: "veh-demo-1",
      organization_id: org_id,
      vehicle_kind: "tractor",
      brand_model: "Volvo FH 500",
      plate_number: "02 745 KZ 02",
      body_type: "tent",
      capacity_tons: 22.0,
      volume_m3: 92.0,
      ownership_basis: "owned",
      owner_name: "ТОО «АлматыТрансЛогистик»",
      intl_permits: ["RU", "CN-C", "UZ"],
      current_status: "free",
      verification_status: verification.Verified,
    )

  let demo_driver =
    Driver(
      id: "drv-demo-1",
      organization_id: org_id,
      full_name: "Серик Нурланов",
      iin: "860714301928",
      phone: "+77058123309",
      license_number: "KZ 04918273",
      license_categories: ["B", "C", "CE", "ADR"],
      license_expires_at: "2029-05-14",
      passport_expires_at: Some("2031-11-20"),
      verification_status: verification.Verified,
    )

  let demo_cal =
    CalendarEntry(
      id: "cal-demo-1",
      vehicle_id: "veh-demo-1",
      status: "free",
      starts_at: "2026-12-10T08:00:00Z",
      ends_at: "2026-12-14T18:00:00Z",
      note: Some("Свободен в Алматы, готов на РФ / КНР"),
    )

  let demo_doc =
    DocumentRecord(
      id: "doc-demo-1",
      organization_id: org_id,
      category: "verification",
      doc_type: "company_registration",
      title: "Справка о государственной регистрации ТОО",
      s3_bucket: "gruz-active-docs",
      s3_key: "orgs/org-demo-carrier/verification/2026-12-09/reg_cert.pdf",
      mime_type: "application/pdf",
      eds_signed: True,
      expires_at: None,
      retention_until: "2031-12-09",
      legal_hold: False,
    )

  let demo_cargos = [
    CargoSummary(
      id: "019b04e8-7c10-7000-8000-000000000901",
      code: "CRG-2026-0901",
      origin_city: "Алматы",
      destination_city: "Новосибирск",
      corridor: "KZ-RU",
      cargo_name: "Строительные материалы (профлист, паллеты)",
      weight_tons: 20.0,
      body_type: "tent",
      price_kzt: 720_000,
      payment_model: settlement.Safe,
      shipper_name: "ТОО «КазСтройМеталл»",
      shipper_verification: verification.Verified,
      is_backhaul: False,
    ),
    CargoSummary(
      id: "019b04e8-7c10-7000-8000-000000000902",
      code: "CRG-2026-0902",
      origin_city: "Москва",
      destination_city: "Астана",
      corridor: "RU-KZ",
      cargo_name: "Промышленное оборудование (в ящиках)",
      weight_tons: 18.5,
      body_type: "tent",
      price_kzt: 1_180_000,
      payment_model: settlement.Safe,
      shipper_name: "АО «ТехноИмпорт Астана»",
      shipper_verification: verification.Verified,
      is_backhaul: True,
    ),
  ]

  let demo_trucks = [
    TruckAvailability(
      id: "trk-demo-1",
      carrier_org_id: org_id,
      carrier_name: "ТОО «АлматыТрансЛогистик»",
      carrier_verification: verification.Verified,
      vehicle_id: "veh-demo-1",
      vehicle_label: "Volvo FH 500",
      plate_number: "02 745 KZ 02",
      body_type: "tent",
      capacity_tons: 22.0,
      volume_m3: 92.0,
      location_city: "Алматы",
      desired_directions: ["KZ-RU", "KZ-CN"],
      available_from: "2026-12-11",
      backhaul_ready: True,
      status: "active",
    ),
  ]

  let demo_ship =
    MemShipmentMeta(
      summary: ShipmentSummary(
        id: "019b04e8-7c10-7000-8000-000000000842",
        code: "GRZ-2026-0842",
        origin_city: "Алматы",
        destination_city: "Урумчи",
        stage: shipment.BorderCrossing,
        payment_model: settlement.Safe,
        agreed_price_kzt: 880_000,
        platform_fee_kzt: 18_000,
        carrier_payout_kzt: 862_000,
        gps_sharing_enabled: True,
      ),
      shipper_org_id: org_id,
      carrier_org_id: org_id,
      corridor: "KZ-CN",
    )

  let demo_delivered_ship =
    MemShipmentMeta(
      summary: ShipmentSummary(
        id: "019b04e8-7c10-7000-8000-000000000815",
        code: "GRZ-2026-0815",
        origin_city: "Караганда",
        destination_city: "Алматы",
        stage: shipment.Delivered,
        payment_model: settlement.Safe,
        agreed_price_kzt: 500_000,
        platform_fee_kzt: 10_000,
        carrier_payout_kzt: 490_000,
        gps_sharing_enabled: False,
      ),
      shipper_org_id: org_id,
      carrier_org_id: org_id,
      corridor: "KZ",
    )

  let demo_contract =
    DocumentRecord(
      id: "doc-demo-contract-0842",
      organization_id: org_id,
      category: "contract",
      doc_type: "dogovor_zayavka",
      title: "Договор-заявка №DZ-GRZ-2026-0842 (Алматы → Урумчи)",
      s3_bucket: "gruz-legal-archive-5y",
      s3_key: "shipments/GRZ-2026-0842/contract/DZ-GRZ-2026-0842.pdf",
      mime_type: "application/pdf",
      eds_signed: True,
      expires_at: None,
      retention_until: "2031-12-10",
      legal_hold: False,
    )

  let demo_msg =
    ChatMessage(
      id: "msg-demo-1",
      shipment_id: "019b04e8-7c10-7000-8000-000000000842",
      sender_name: "Серик Нурланов",
      sender_role_label: "Водитель",
      message_kind: "text",
      body: "Прибыл на ПП «Нур Жолы», талон CarGoRuqsat подтверждён.",
      attachment_doc_id: None,
      created_at: "2026-12-10T09:50:00Z",
    )

  let demo_audit =
    AuditEvent(
      id: 1,
      shipment_id: "019b04e8-7c10-7000-8000-000000000842",
      actor_label: "Система ГРУЗ.КОМ",
      event_type: "document_signed_eds",
      summary: "Договор-заявка №DZ-GRZ-2026-0842 подписан ЭЦП с двух сторон",
      created_at: "2026-12-09T16:05:00Z",
    )

  let demo_lead =
    CrmLead(
      id: "lead-demo-1",
      company_name: "АО «КазМеталлПром»",
      bin_iin: Some("040240000122"),
      segment: "shipper",
      industry: "Металлургия",
      contact_name: "Ермек Касымов",
      phone: "+77012223344",
      email: Some("logistics@kazmetall.kz"),
      stage: "proposal_sent",
      manager_name: "Алия Нурпеисова",
      proposal_summary: Some(
        "40 рейсов/мес Алматы ↔ Новосибирск по модели SAFE",
      ),
      next_action_at: Some("2026-12-11T11:00:00Z"),
      created_at: "2026-12-09T10:00:00Z",
    )

  let demo_crm_act =
    CrmActivity(
      id: "act-demo-1",
      lead_id: "lead-demo-1",
      activity_kind: "proposal",
      body: "Отправлено КП на корпоративный тариф и расчёты SAFE.",
      actor_name: "Алия Нурпеисова",
      created_at: "2026-12-09T14:30:00Z",
    )

  let demo_brokers = [
    CustomsBroker(
      id: "brk-demo-khorgos",
      company_name: "ТОО «Хоргос Брокер Сервис»",
      bin_iin: "140540018291",
      contact_phone: "+77273112201",
      email: Some("broker@khorgos-service.kz"),
      checkpoints: ["ПП «Нур Жолы» — Хоргос", "ПП «Достык» — Алашанькоу"],
      corridors: ["KZ-CN", "CN-KZ"],
      specializations: ["Импорт из КНР", "Транзит ЕАЭС", "Оформление ДТ и СНТ"],
      experience_years: 11,
      license_ref: "Реестр таможенных представителей КГД МФ РК №0148-Т",
      rating_avg: 4.92,
      reviews_count: 84,
      base_fee_kzt: Some(85_000),
      verified: True,
    ),
    CustomsBroker(
      id: "brk-demo-eurasia",
      company_name: "ТОО «Евразия Таможня Консалт»",
      bin_iin: "110940004712",
      contact_phone: "+77172445510",
      email: Some("ops@eurasia-customs.kz"),
      checkpoints: ["ПП «Жайсан»", "ПП «Кайрак»", "ПП «Бахты» — Покиту"],
      corridors: ["KZ-RU", "RU-KZ", "KZ-EU"],
      specializations: [
        "Сборные и промышленные грузы",
        "ADR / опасные грузы",
        "Негабаритные разрешения",
      ],
      experience_years: 14,
      license_ref: "Реестр таможенных представителей КГД МФ РК №0092-Т",
      rating_avg: 4.86,
      reviews_count: 62,
      base_fee_kzt: Some(65_000),
      verified: True,
    ),
    CustomsBroker(
      id: "brk-demo-silkroad",
      company_name: "ТОО «Шелковый Путь Декларант»",
      bin_iin: "160340029104",
      contact_phone: "+77252991140",
      email: Some("info@silkroad-decl.kz"),
      checkpoints: [
        "ПП «Жибек Жолы»",
        "ПП «Кордай»",
        "ПП «Нур Жолы» — Хоргос",
      ],
      corridors: ["KZ-UZ", "KZ-KG", "KZ-CN"],
      specializations: [
        "Скоропортящиеся грузы (рефрижератор)",
        "Фитосанитарный и ветконтроль",
        "TIR / CMR",
      ],
      experience_years: 9,
      license_ref: "Реестр таможенных представителей КГД МФ РК №0215-Т",
      rating_avg: 4.89,
      reviews_count: 51,
      base_fee_kzt: Some(55_000),
      verified: True,
    ),
  ]

  let demo_booking =
    BorderBooking(
      id: "cgr-demo-0842",
      shipment_id: "019b04e8-7c10-7000-8000-000000000842",
      shipment_code: "GRZ-2026-0842",
      driver_name: "Серик Нурланов",
      tractor_plate: "02 745 KZ 02",
      checkpoint: "ПП «Нур Жолы» — Хоргос",
      slot_at: "2026-12-11T08:30:00Z",
      integration_mode: "handoff_prefill",
      handoff_url: Some(
        "https://cgr.qoldau.kz/ru/queue/new?plate=02%20745%20KZ%2002&date=2026-12-11",
      ),
      external_ticket_no: Some("CGR-KZ-2026-1211-8841"),
      status: "booked",
      disclaimer: cargoruqsat.kz_cn_disclaimer,
    )

  let demo_permit =
    IntlPermit(
      id: "prm-demo-1",
      organization_id: org_id,
      shipment_code: Some("GRZ-2026-0842"),
      permit_kind: "dozvol_bilateral",
      corridor: "KZ-CN",
      permit_number: "DOZ-KZ-CN-2026-04192",
      issuer: "Комитет транспорта МИИР РК",
      expires_at: "2026-12-31",
      status: "active",
    )

  let demo_ping =
    GpsPing(
      id: 1,
      shipment_id: "019b04e8-7c10-7000-8000-000000000842",
      lat: 44.1422,
      lng: 80.3881,
      speed_kmh: 0.0,
      source: "driver_app",
      location_label: "ПП «Нур Жолы» — Хоргос (зона ожидания CarGoRuqsat)",
      recorded_at: "2026-12-10T10:15:00Z",
    )

  let demo_escrow =
    SafeEscrow(
      id: "safe-demo-0842",
      shipment_id: "019b04e8-7c10-7000-8000-000000000842",
      provider_name: "Kaspi / Halyk Escrow Partner KZ",
      provider_ref: Some("SAFE-GRZ-2026-0842"),
      gross_amount_kzt: 880_000,
      platform_fee_kzt: 18_000,
      carrier_payout_kzt: 862_000,
      prepayment_kzt: 150_000,
      status: "reserved",
      loading_confirmed_at: Some("2026-12-09T18:20:00Z"),
      delivery_confirmed_at: None,
      dispute_reason: None,
    )

  StoreState(
    pg: pg,
    orgs: dict.from_list([#(org_id, demo_org)]),
    users: dict.from_list([#(user_id, demo_user)]),
    otps: [],
    sessions: [],
    vehicles: [demo_vehicle],
    drivers: [demo_driver],
    calendar: [demo_cal],
    documents: [demo_contract, demo_doc],
    cargos: demo_cargos,
    cargo_owners: dict.from_list([
      #("019b04e8-7c10-7000-8000-000000000901", org_id),
      #("019b04e8-7c10-7000-8000-000000000902", org_id),
    ]),
    trucks: demo_trucks,
    bids: [],
    shipments: [demo_ship, demo_delivered_ship],
    reviews: [],
    shipment_docs: dict.from_list([
      #("019b04e8-7c10-7000-8000-000000000842", ["doc-demo-contract-0842"]),
    ]),
    messages: [demo_msg],
    audit_log: [demo_audit],
    crm_leads: [demo_lead],
    crm_activities: [demo_crm_act],
    border_bookings: [demo_booking],
    customs_brokers: demo_brokers,
    broker_requests: [],
    intl_permits: [demo_permit],
    insurance_policies: [],
    gps_pings: [demo_ping],
    safe_escrows: dict.from_list([
      #("019b04e8-7c10-7000-8000-000000000842", demo_escrow),
    ]),
    gps_share_tokens: dict.from_list([
      #("019b04e8-7c10-7000-8000-000000000842", "trk-demo-0842"),
    ]),
    warehouse_slots: [
      WarehouseSlot(
        id: "whs-demo-1",
        warehouse_name: "СВХ «Алматы-Логистик Парк»",
        city: "Алматы",
        dock_gate: "Рампа №4 (Еврофура)",
        slot_date: "2026-12-12",
        time_window: "10:00–12:00",
        shipment_code: Some("GRZ-2026-0842"),
        status: "confirmed",
      ),
      WarehouseSlot(
        id: "whs-demo-2",
        warehouse_name: "Терминал «Хоргос — Восточные Ворота»",
        city: "Хоргос",
        dock_gate: "Док №2 (Кросс-докинг КНР)",
        slot_date: "2026-12-13",
        time_window: "14:00–16:00",
        shipment_code: Some("GRZ-2026-0842"),
        status: "confirmed",
      ),
    ],
    roadside_services: [
      RoadsideService(
        id: "rds-demo-1",
        name: "TIR-Стоянка и отель «Хоргос Трак Парк»",
        category: "parking",
        corridor: "KZ-CN",
        highway_km: "Трасса Алматы — Хоргос, 298 км (у ПП «Нур Жолы»)",
        phone: "+77273901122",
        open_24h: True,
        partner_perk: Some("Скидка 15% и бесплатный душ для водителей ГРУЗ.КОМ"),
        lat: 44.139,
        lng: 80.351,
        rating_avg: 4.88,
      ),
      RoadsideService(
        id: "rds-demo-2",
        name: "Грузовое СТО «ТракСервис Алматы» (Volvo / MAN / DAF)",
        category: "sto",
        corridor: "KZ-RU",
        highway_km: "БАКАД / Кульджинский тракт, 14 км",
        phone: "+77019884411",
        open_24h: True,
        partner_perk: Some("Приоритетная компьютерная диагностика без очереди"),
        lat: 43.3418,
        lng: 77.0412,
        rating_avg: 4.91,
      ),
      RoadsideService(
        id: "rds-demo-3",
        name: "АЗС «Qazaq Oil Truck Hub» + столовая и душ",
        category: "fuel",
        corridor: "KZ",
        highway_km: "Трасса М-36 Алматы — Караганда — Астана, 512 км (Балхаш)",
        phone: "+77103641200",
        open_24h: True,
        partner_perk: Some("Корпоративная топливная карта -4 ₸/л дизеля"),
        lat: 46.842,
        lng: 74.985,
        rating_avg: 4.76,
      ),
      RoadsideService(
        id: "rds-demo-4",
        name: "Шиномонтаж и эвакуация 24/7 «СтепьАссист»",
        category: "evacuation",
        corridor: "KZ-RU",
        highway_km: "Трасса Астана — Костанай — граница РФ (ПП «Кайрак»)",
        phone: "+77052109900",
        open_24h: True,
        partner_perk: Some("Выезд эвакуатора за 40 мин, оплата по безналу"),
        lat: 53.214,
        lng: 64.21,
        rating_avg: 4.84,
      ),
      RoadsideService(
        id: "rds-demo-5",
        name: "Кемпинг, мойка фур и кафе «Жибек Жолы»",
        category: "hotel_shower",
        corridor: "KZ-UZ",
        highway_km: "Трасса Шымкент — Ташкент, 98 км (у ПП «Жибек Жолы»)",
        phone: "+77252778899",
        open_24h: True,
        partner_perk: Some("Бесплатная стоянка на 6 часов при заказе обеда"),
        lat: 41.481,
        lng: 69.342,
        rating_avg: 4.82,
      ),
    ],
  )
}
