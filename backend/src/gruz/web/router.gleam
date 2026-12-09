//// HTTP API router & SSR corridor pages for ГРУЗ.КОМ (Sprint 0 scaffold).

import gleam/http
import gleam/json
import gruz/domain/settlement
import gruz/domain/shipment.{CargoSummary, ShipmentSummary}
import gruz/domain/verification
import wisp.{type Request, type Response}

pub fn handle_request(req: Request, cors_origin: String) -> Response {
  use <- wisp.log_request(req)
  use <- wisp.rescue_crashes

  let response = case req.method, wisp.path_segments(req) {
    http.Options, _ -> wisp.no_content()
    http.Get, ["health"] -> health_handler()
    http.Get, ["api", "v1", "cargos"] -> list_cargos_handler()
    http.Get, ["api", "v1", "shipments", code] -> get_shipment_handler(code)
    http.Get, ["routes", corridor] -> seo_corridor_page(corridor)
    _, _ -> wisp.not_found()
  }

  response
  |> wisp.set_header("access-control-allow-origin", cors_origin)
  |> wisp.set_header(
    "access-control-allow-methods",
    "GET, POST, PUT, PATCH, DELETE, OPTIONS",
  )
  |> wisp.set_header(
    "access-control-allow-headers",
    "content-type, authorization",
  )
}

fn health_handler() -> Response {
  json.object([
    #("status", json.string("ok")),
    #("service", json.string("gruz-backend")),
    #("version", json.string("0.1.0")),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn list_cargos_handler() -> Response {
  let items = [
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

  json.object([
    #("items", json.array(items, of: shipment.cargo_summary_encoder)),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn get_shipment_handler(code: String) -> Response {
  let breakdown = settlement.calculate(settlement.Safe, 880_000)
  let card =
    ShipmentSummary(
      id: "019b04e8-7c10-7000-8000-000000000842",
      code: code,
      origin_city: "Алматы",
      destination_city: "Урумчи",
      stage: shipment.BorderCrossing,
      payment_model: breakdown.model,
      agreed_price_kzt: breakdown.agreed_price_kzt,
      platform_fee_kzt: breakdown.platform_fee_kzt,
      carrier_payout_kzt: breakdown.carrier_payout_kzt,
      gps_sharing_enabled: True,
    )

  card
  |> shipment.shipment_summary_encoder
  |> json.to_string
  |> wisp.json_response(200)
}

/// Server-rendered SEO landing pages for major freight corridors (Spec Section 23.4).
fn seo_corridor_page(corridor: String) -> Response {
  let title = case corridor {
    "kz-ru" -> "Грузоперевозки Казахстан — Россия"
    "kz-cn" -> "Грузоперевозки Казахстан — Китай (Хоргос / Достык)"
    "kz-uz" -> "Грузоперевозки Казахстан — Узбекистан"
    _ -> "Грузоперевозки по Казахстану и международные маршруты"
  }

  let html =
    "<!doctype html><html lang=\"ru\"><head><meta charset=\"utf-8\">"
    <> "<title>"
    <> title
    <> " | ГРУЗ.КОМ</title></head><body>"
    <> "<h1>"
    <> title
    <> "</h1>"
    <> "<p>ГРУЗ.КОМ — Вся логистика в одном месте. Проверенные перевозчики, SAFE-расчёты и электронный документооборот.</p>"
    <> "</body></html>"

  wisp.html_response(html, 200)
}
