import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}

pub type AiParsedCargo {
  AiParsedCargo(
    raw_text: String,
    origin_city: String,
    destination_city: String,
    corridor: String,
    cargo_name: String,
    weight_tons: Float,
    body_type: String,
    load_date: String,
    estimated_price_kzt: Int,
    confidence: Float,
    assistant_notes: String,
    price_disclaimer: String,
  )
}

pub type AiPriceEstimate {
  AiPriceEstimate(
    origin_city: String,
    destination_city: String,
    corridor: String,
    distance_km: Int,
    min_kzt: Int,
    recommended_kzt: Int,
    max_kzt: Int,
    seasonality_note: String,
    backhaul_discount_applied: Bool,
    factors: List(String),
    disclaimer: String,
  )
}

pub type AiDocCheckItem {
  AiDocCheckItem(
    check_code: String,
    title: String,
    status: String,
    detail: String,
  )
}

pub type AiDocCheckReport {
  AiDocCheckReport(
    shipment_code: String,
    overall_status: String,
    score_pct: Int,
    items: List(AiDocCheckItem),
    human_review_disclaimer: String,
  )
}

pub type AiAssistantReply {
  AiAssistantReply(
    answer: String,
    suggested_actions: List(String),
    corridor_hint: Option(String),
  )
}

pub type WarehouseSlot {
  WarehouseSlot(
    id: String,
    warehouse_name: String,
    city: String,
    dock_gate: String,
    slot_date: String,
    time_window: String,
    shipment_code: Option(String),
    status: String,
  )
}

pub type RoadsideService {
  RoadsideService(
    id: String,
    name: String,
    category: String,
    corridor: String,
    highway_km: String,
    phone: String,
    open_24h: Bool,
    partner_perk: Option(String),
    lat: Float,
    lng: Float,
    rating_avg: Float,
  )
}

pub type CorridorStat {
  CorridorStat(
    corridor: String,
    shipments_count: Int,
    total_kzt: Int,
    avg_kzt: Int,
  )
}

pub type CarrierRank {
  CarrierRank(
    carrier_name: String,
    trips_count: Int,
    on_time_pct: Int,
    avg_price_kzt: Int,
  )
}

pub type MonthlySpend {
  MonthlySpend(month: String, total_kzt: Int, trips_count: Int)
}

pub type CorporateAnalytics {
  CorporateAnalytics(
    total_shipments: Int,
    active_shipments: Int,
    delivered_shipments: Int,
    total_spend_kzt: Int,
    avg_price_kzt: Int,
    safe_share_pct: Int,
    on_time_rate_pct: Int,
    corridor_breakdown: List(CorridorStat),
    carrier_ranking: List(CarrierRank),
    monthly_spend: List(MonthlySpend),
  )
}

pub fn ai_parsed_cargo_to_json(c: AiParsedCargo) -> json.Json {
  json.object([
    #("raw_text", json.string(c.raw_text)),
    #("origin_city", json.string(c.origin_city)),
    #("destination_city", json.string(c.destination_city)),
    #("corridor", json.string(c.corridor)),
    #("cargo_name", json.string(c.cargo_name)),
    #("weight_tons", json.float(c.weight_tons)),
    #("body_type", json.string(c.body_type)),
    #("load_date", json.string(c.load_date)),
    #("estimated_price_kzt", json.int(c.estimated_price_kzt)),
    #("confidence", json.float(c.confidence)),
    #("assistant_notes", json.string(c.assistant_notes)),
    #("price_disclaimer", json.string(c.price_disclaimer)),
  ])
}

pub fn ai_parsed_cargo_decoder() -> decode.Decoder(AiParsedCargo) {
  use raw_text <- decode.field("raw_text", decode.string)
  use origin_city <- decode.field("origin_city", decode.string)
  use destination_city <- decode.field("destination_city", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use cargo_name <- decode.field("cargo_name", decode.string)
  use weight_tons <- decode.field("weight_tons", decode.float)
  use body_type <- decode.field("body_type", decode.string)
  use load_date <- decode.field("load_date", decode.string)
  use estimated_price_kzt <- decode.field("estimated_price_kzt", decode.int)
  use confidence <- decode.field("confidence", decode.float)
  use assistant_notes <- decode.field("assistant_notes", decode.string)
  use price_disclaimer <- decode.field("price_disclaimer", decode.string)
  decode.success(AiParsedCargo(
    raw_text:,
    origin_city:,
    destination_city:,
    corridor:,
    cargo_name:,
    weight_tons:,
    body_type:,
    load_date:,
    estimated_price_kzt:,
    confidence:,
    assistant_notes:,
    price_disclaimer:,
  ))
}

pub fn ai_price_estimate_to_json(e: AiPriceEstimate) -> json.Json {
  json.object([
    #("origin_city", json.string(e.origin_city)),
    #("destination_city", json.string(e.destination_city)),
    #("corridor", json.string(e.corridor)),
    #("distance_km", json.int(e.distance_km)),
    #("min_kzt", json.int(e.min_kzt)),
    #("recommended_kzt", json.int(e.recommended_kzt)),
    #("max_kzt", json.int(e.max_kzt)),
    #("seasonality_note", json.string(e.seasonality_note)),
    #("backhaul_discount_applied", json.bool(e.backhaul_discount_applied)),
    #("factors", json.array(e.factors, json.string)),
    #("disclaimer", json.string(e.disclaimer)),
  ])
}

pub fn ai_price_estimate_decoder() -> decode.Decoder(AiPriceEstimate) {
  use origin_city <- decode.field("origin_city", decode.string)
  use destination_city <- decode.field("destination_city", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use distance_km <- decode.field("distance_km", decode.int)
  use min_kzt <- decode.field("min_kzt", decode.int)
  use recommended_kzt <- decode.field("recommended_kzt", decode.int)
  use max_kzt <- decode.field("max_kzt", decode.int)
  use seasonality_note <- decode.field("seasonality_note", decode.string)
  use backhaul_discount_applied <- decode.field(
    "backhaul_discount_applied",
    decode.bool,
  )
  use factors <- decode.field("factors", decode.list(decode.string))
  use disclaimer <- decode.field("disclaimer", decode.string)
  decode.success(AiPriceEstimate(
    origin_city:,
    destination_city:,
    corridor:,
    distance_km:,
    min_kzt:,
    recommended_kzt:,
    max_kzt:,
    seasonality_note:,
    backhaul_discount_applied:,
    factors:,
    disclaimer:,
  ))
}

pub fn ai_doc_check_item_to_json(i: AiDocCheckItem) -> json.Json {
  json.object([
    #("check_code", json.string(i.check_code)),
    #("title", json.string(i.title)),
    #("status", json.string(i.status)),
    #("detail", json.string(i.detail)),
  ])
}

pub fn ai_doc_check_item_decoder() -> decode.Decoder(AiDocCheckItem) {
  use check_code <- decode.field("check_code", decode.string)
  use title <- decode.field("title", decode.string)
  use status <- decode.field("status", decode.string)
  use detail <- decode.field("detail", decode.string)
  decode.success(AiDocCheckItem(check_code:, title:, status:, detail:))
}

pub fn ai_doc_check_report_to_json(r: AiDocCheckReport) -> json.Json {
  json.object([
    #("shipment_code", json.string(r.shipment_code)),
    #("overall_status", json.string(r.overall_status)),
    #("score_pct", json.int(r.score_pct)),
    #("items", json.array(r.items, ai_doc_check_item_to_json)),
    #("human_review_disclaimer", json.string(r.human_review_disclaimer)),
  ])
}

pub fn ai_doc_check_report_decoder() -> decode.Decoder(AiDocCheckReport) {
  use shipment_code <- decode.field("shipment_code", decode.string)
  use overall_status <- decode.field("overall_status", decode.string)
  use score_pct <- decode.field("score_pct", decode.int)
  use items <- decode.field("items", decode.list(ai_doc_check_item_decoder()))
  use human_review_disclaimer <- decode.field(
    "human_review_disclaimer",
    decode.string,
  )
  decode.success(AiDocCheckReport(
    shipment_code:,
    overall_status:,
    score_pct:,
    items:,
    human_review_disclaimer:,
  ))
}

pub fn ai_assistant_reply_to_json(r: AiAssistantReply) -> json.Json {
  json.object([
    #("answer", json.string(r.answer)),
    #("suggested_actions", json.array(r.suggested_actions, json.string)),
    #("corridor_hint", json.nullable(r.corridor_hint, json.string)),
  ])
}

pub fn warehouse_slot_to_json(w: WarehouseSlot) -> json.Json {
  json.object([
    #("id", json.string(w.id)),
    #("warehouse_name", json.string(w.warehouse_name)),
    #("city", json.string(w.city)),
    #("dock_gate", json.string(w.dock_gate)),
    #("slot_date", json.string(w.slot_date)),
    #("time_window", json.string(w.time_window)),
    #("shipment_code", json.nullable(w.shipment_code, json.string)),
    #("status", json.string(w.status)),
  ])
}

pub fn warehouse_slot_decoder() -> decode.Decoder(WarehouseSlot) {
  use id <- decode.field("id", decode.string)
  use warehouse_name <- decode.field("warehouse_name", decode.string)
  use city <- decode.field("city", decode.string)
  use dock_gate <- decode.field("dock_gate", decode.string)
  use slot_date <- decode.field("slot_date", decode.string)
  use time_window <- decode.field("time_window", decode.string)
  use shipment_code <- decode.field(
    "shipment_code",
    decode.optional(decode.string),
  )
  use status <- decode.field("status", decode.string)
  decode.success(WarehouseSlot(
    id:,
    warehouse_name:,
    city:,
    dock_gate:,
    slot_date:,
    time_window:,
    shipment_code:,
    status:,
  ))
}

pub fn roadside_service_to_json(s: RoadsideService) -> json.Json {
  json.object([
    #("id", json.string(s.id)),
    #("name", json.string(s.name)),
    #("category", json.string(s.category)),
    #("corridor", json.string(s.corridor)),
    #("highway_km", json.string(s.highway_km)),
    #("phone", json.string(s.phone)),
    #("open_24h", json.bool(s.open_24h)),
    #("partner_perk", json.nullable(s.partner_perk, json.string)),
    #("lat", json.float(s.lat)),
    #("lng", json.float(s.lng)),
    #("rating_avg", json.float(s.rating_avg)),
  ])
}

pub fn roadside_service_decoder() -> decode.Decoder(RoadsideService) {
  use id <- decode.field("id", decode.string)
  use name <- decode.field("name", decode.string)
  use category <- decode.field("category", decode.string)
  use corridor <- decode.field("corridor", decode.string)
  use highway_km <- decode.field("highway_km", decode.string)
  use phone <- decode.field("phone", decode.string)
  use open_24h <- decode.field("open_24h", decode.bool)
  use partner_perk <- decode.field(
    "partner_perk",
    decode.optional(decode.string),
  )
  use lat <- decode.field("lat", decode.float)
  use lng <- decode.field("lng", decode.float)
  use rating_avg <- decode.field("rating_avg", decode.float)
  decode.success(RoadsideService(
    id:,
    name:,
    category:,
    corridor:,
    highway_km:,
    phone:,
    open_24h:,
    partner_perk:,
    lat:,
    lng:,
    rating_avg:,
  ))
}

pub fn corridor_stat_to_json(c: CorridorStat) -> json.Json {
  json.object([
    #("corridor", json.string(c.corridor)),
    #("shipments_count", json.int(c.shipments_count)),
    #("total_kzt", json.int(c.total_kzt)),
    #("avg_kzt", json.int(c.avg_kzt)),
  ])
}

pub fn corridor_stat_decoder() -> decode.Decoder(CorridorStat) {
  use corridor <- decode.field("corridor", decode.string)
  use shipments_count <- decode.field("shipments_count", decode.int)
  use total_kzt <- decode.field("total_kzt", decode.int)
  use avg_kzt <- decode.field("avg_kzt", decode.int)
  decode.success(CorridorStat(corridor:, shipments_count:, total_kzt:, avg_kzt:))
}

pub fn carrier_rank_to_json(c: CarrierRank) -> json.Json {
  json.object([
    #("carrier_name", json.string(c.carrier_name)),
    #("trips_count", json.int(c.trips_count)),
    #("on_time_pct", json.int(c.on_time_pct)),
    #("avg_price_kzt", json.int(c.avg_price_kzt)),
  ])
}

pub fn carrier_rank_decoder() -> decode.Decoder(CarrierRank) {
  use carrier_name <- decode.field("carrier_name", decode.string)
  use trips_count <- decode.field("trips_count", decode.int)
  use on_time_pct <- decode.field("on_time_pct", decode.int)
  use avg_price_kzt <- decode.field("avg_price_kzt", decode.int)
  decode.success(CarrierRank(
    carrier_name:,
    trips_count:,
    on_time_pct:,
    avg_price_kzt:,
  ))
}

pub fn monthly_spend_to_json(m: MonthlySpend) -> json.Json {
  json.object([
    #("month", json.string(m.month)),
    #("total_kzt", json.int(m.total_kzt)),
    #("trips_count", json.int(m.trips_count)),
  ])
}

pub fn monthly_spend_decoder() -> decode.Decoder(MonthlySpend) {
  use month <- decode.field("month", decode.string)
  use total_kzt <- decode.field("total_kzt", decode.int)
  use trips_count <- decode.field("trips_count", decode.int)
  decode.success(MonthlySpend(month:, total_kzt:, trips_count:))
}

pub fn corporate_analytics_to_json(a: CorporateAnalytics) -> json.Json {
  json.object([
    #("total_shipments", json.int(a.total_shipments)),
    #("active_shipments", json.int(a.active_shipments)),
    #("delivered_shipments", json.int(a.delivered_shipments)),
    #("total_spend_kzt", json.int(a.total_spend_kzt)),
    #("avg_price_kzt", json.int(a.avg_price_kzt)),
    #("safe_share_pct", json.int(a.safe_share_pct)),
    #("on_time_rate_pct", json.int(a.on_time_rate_pct)),
    #(
      "corridor_breakdown",
      json.array(a.corridor_breakdown, corridor_stat_to_json),
    ),
    #("carrier_ranking", json.array(a.carrier_ranking, carrier_rank_to_json)),
    #("monthly_spend", json.array(a.monthly_spend, monthly_spend_to_json)),
  ])
}

pub fn corporate_analytics_decoder() -> decode.Decoder(CorporateAnalytics) {
  use total_shipments <- decode.field("total_shipments", decode.int)
  use active_shipments <- decode.field("active_shipments", decode.int)
  use delivered_shipments <- decode.field("delivered_shipments", decode.int)
  use total_spend_kzt <- decode.field("total_spend_kzt", decode.int)
  use avg_price_kzt <- decode.field("avg_price_kzt", decode.int)
  use safe_share_pct <- decode.field("safe_share_pct", decode.int)
  use on_time_rate_pct <- decode.field("on_time_rate_pct", decode.int)
  use corridor_breakdown <- decode.field(
    "corridor_breakdown",
    decode.list(corridor_stat_decoder()),
  )
  use carrier_ranking <- decode.field(
    "carrier_ranking",
    decode.list(carrier_rank_decoder()),
  )
  use monthly_spend <- decode.field(
    "monthly_spend",
    decode.list(monthly_spend_decoder()),
  )
  decode.success(CorporateAnalytics(
    total_shipments:,
    active_shipments:,
    delivered_shipments:,
    total_spend_kzt:,
    avg_price_kzt:,
    safe_share_pct:,
    on_time_rate_pct:,
    corridor_breakdown:,
    carrier_ranking:,
    monthly_spend:,
  ))
}
