import gleam/dynamic/decode
import gleam/option.{type Option}
import gleam/string
import gruz/domain/stage4.{
  type CorporateAnalytics, type RoadsideService, type WarehouseSlot, CarrierRank,
  CorporateAnalytics, CorridorStat, MonthlySpend, RoadsideService, WarehouseSlot,
}
import pog

fn warehouse_slot_decoder() -> decode.Decoder(WarehouseSlot) {
  use id <- decode.field(0, decode.string)
  use warehouse_name <- decode.field(1, decode.string)
  use city <- decode.field(2, decode.string)
  use dock_gate <- decode.field(3, decode.string)
  use slot_date <- decode.field(4, decode.string)
  use time_window <- decode.field(5, decode.string)
  use shipment_code <- decode.field(6, decode.optional(decode.string))
  use status <- decode.field(7, decode.string)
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

fn roadside_decoder() -> decode.Decoder(RoadsideService) {
  use id <- decode.field(0, decode.string)
  use name <- decode.field(1, decode.string)
  use category <- decode.field(2, decode.string)
  use corridor <- decode.field(3, decode.string)
  use highway_km <- decode.field(4, decode.string)
  use phone <- decode.field(5, decode.string)
  use open_24h <- decode.field(6, decode.bool)
  use partner_perk <- decode.field(7, decode.optional(decode.string))
  use lat <- decode.field(8, decode.float)
  use lng <- decode.field(9, decode.float)
  use rating_avg <- decode.field(10, decode.float)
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

pub fn list_warehouse_slots(conn: pog.Connection) -> List(WarehouseSlot) {
  case
    pog.query(
      "SELECT id::text, warehouse_name, city, dock_gate, slot_date::text,
              time_window, shipment_code, status
       FROM warehouse_slots
       ORDER BY slot_date ASC, time_window ASC",
    )
    |> pog.returning(warehouse_slot_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn create_warehouse_slot(
  conn: pog.Connection,
  org_id: String,
  warehouse_name: String,
  city: String,
  dock_gate: String,
  slot_date: String,
  time_window: String,
  shipment_code: Option(String),
) -> Result(WarehouseSlot, String) {
  case
    pog.query(
      "INSERT INTO warehouse_slots (
         warehouse_name, city, dock_gate, slot_date, time_window, shipment_code, organization_id, status
       ) VALUES ($1, $2, $3, $4::text::date, $5, $6, $7::uuid, 'confirmed')
       RETURNING id::text, warehouse_name, city, dock_gate, slot_date::text,
                 time_window, shipment_code, status",
    )
    |> pog.parameter(pog.text(warehouse_name))
    |> pog.parameter(pog.text(city))
    |> pog.parameter(pog.text(dock_gate))
    |> pog.parameter(pog.text(slot_date))
    |> pog.parameter(pog.text(time_window))
    |> pog.parameter(pog.nullable(pog.text, shipment_code))
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(warehouse_slot_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [slot, ..])) -> Ok(slot)
    _ -> Error("Не удалось забронировать слот на складе")
  }
}

pub fn list_roadside_services(
  conn: pog.Connection,
  category: String,
  corridor: String,
) -> List(RoadsideService) {
  let clean_cat = string.lowercase(string.trim(category))
  let clean_cor = string.uppercase(string.trim(corridor))
  case
    pog.query(
      "SELECT id::text, name, category, corridor, highway_km, phone,
              open_24h, partner_perk, lat::float8, lng::float8, rating_avg::float8
       FROM roadside_services
       WHERE ($1 = '' OR $1 = 'all' OR category = $1)
         AND ($2 = '' OR $2 = 'ALL' OR corridor = $2)
       ORDER BY rating_avg DESC",
    )
    |> pog.parameter(pog.text(clean_cat))
    |> pog.parameter(pog.text(clean_cor))
    |> pog.returning(roadside_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn create_roadside_service(
  conn: pog.Connection,
  name: String,
  category: String,
  corridor: String,
  highway_km: String,
  phone: String,
  partner_perk: Option(String),
  lat: Float,
  lng: Float,
) -> Result(RoadsideService, String) {
  case
    pog.query(
      "INSERT INTO roadside_services (
         name, category, corridor, highway_km, phone, open_24h, partner_perk, point, lat, lng, rating_avg
       ) VALUES (
         $1, $2, $3, $4, $5, true, $6,
         ST_SetSRID(ST_MakePoint($8, $7), 4326)::geography, $7, $8, 4.80
       )
       RETURNING id::text, name, category, corridor, highway_km, phone,
                 open_24h, partner_perk, lat::float8, lng::float8, rating_avg::float8",
    )
    |> pog.parameter(pog.text(name))
    |> pog.parameter(pog.text(category))
    |> pog.parameter(pog.text(corridor))
    |> pog.parameter(pog.text(highway_km))
    |> pog.parameter(pog.text(phone))
    |> pog.parameter(pog.nullable(pog.text, partner_perk))
    |> pog.parameter(pog.float(lat))
    |> pog.parameter(pog.float(lng))
    |> pog.returning(roadside_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [srv, ..])) -> Ok(srv)
    _ -> Error("Не удалось добавить придорожный сервис")
  }
}

pub fn log_ai_action(
  conn: pog.Connection,
  org_id: String,
  user_id: String,
  action_kind: String,
  prompt_text: String,
  result_json: String,
) -> Nil {
  let _ =
    pog.query(
      "INSERT INTO ai_dispatch_logs (organization_id, user_id, action_kind, prompt_text, result_json)
       VALUES ($1::uuid, $2::uuid, $3, $4, $5::text::jsonb)",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.parameter(pog.text(user_id))
    |> pog.parameter(pog.text(action_kind))
    |> pog.parameter(pog.text(prompt_text))
    |> pog.parameter(pog.text(result_json))
    |> pog.execute(conn)
  Nil
}

pub fn get_corporate_analytics(
  conn: pog.Connection,
  org_id: String,
) -> CorporateAnalytics {
  let totals_dec = {
    use total <- decode.field(0, decode.int)
    use active <- decode.field(1, decode.int)
    use delivered <- decode.field(2, decode.int)
    use spend <- decode.field(3, decode.int)
    use avg_p <- decode.field(4, decode.int)
    use safe_pct <- decode.field(5, decode.int)
    decode.success(#(total, active, delivered, spend, avg_p, safe_pct))
  }
  let #(total, active, delivered, spend, avg_p, safe_pct) = case
    pog.query(
      "SELECT count(*)::int,
              count(*) FILTER (WHERE stage NOT IN ('delivered', 'docs_closed', 'paid'))::int,
              count(*) FILTER (WHERE stage IN ('delivered', 'docs_closed', 'paid'))::int,
              coalesce(sum(agreed_price_kzt), 0)::int,
              coalesce(avg(agreed_price_kzt), 0)::int,
              CASE WHEN count(*) = 0 THEN 100
                   ELSE (count(*) FILTER (WHERE payment_model = 'SAFE') * 100 / count(*))::int
              END
       FROM shipments
       WHERE shipper_org_id = $1::uuid OR carrier_org_id = $1::uuid",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(totals_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [row, ..])) -> row
    _ -> #(0, 0, 0, 0, 0, 100)
  }

  let cor_dec = {
    use corridor <- decode.field(0, decode.string)
    use cnt <- decode.field(1, decode.int)
    use tot <- decode.field(2, decode.int)
    use avg_k <- decode.field(3, decode.int)
    decode.success(CorridorStat(
      corridor:,
      shipments_count: cnt,
      total_kzt: tot,
      avg_kzt: avg_k,
    ))
  }
  let corridors = case
    pog.query(
      "SELECT coalesce(c.corridor, 'KZ'), count(*)::int,
              coalesce(sum(s.agreed_price_kzt), 0)::int,
              coalesce(avg(s.agreed_price_kzt), 0)::int
       FROM shipments s
       LEFT JOIN cargos c ON c.id = s.cargo_id
       WHERE s.shipper_org_id = $1::uuid OR s.carrier_org_id = $1::uuid
       GROUP BY 1
       ORDER BY 3 DESC",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(cor_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let car_dec = {
    use name <- decode.field(0, decode.string)
    use cnt <- decode.field(1, decode.int)
    use avg_k <- decode.field(2, decode.int)
    decode.success(CarrierRank(
      carrier_name: name,
      trips_count: cnt,
      on_time_pct: 96,
      avg_price_kzt: avg_k,
    ))
  }
  let carriers = case
    pog.query(
      "SELECT o.name, count(*)::int, coalesce(avg(s.agreed_price_kzt), 0)::int
       FROM shipments s
       JOIN organizations o ON o.id = s.carrier_org_id
       WHERE s.shipper_org_id = $1::uuid OR s.carrier_org_id = $1::uuid
       GROUP BY o.name
       ORDER BY 2 DESC
       LIMIT 10",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(car_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let month_dec = {
    use m <- decode.field(0, decode.string)
    use tot <- decode.field(1, decode.int)
    use cnt <- decode.field(2, decode.int)
    decode.success(MonthlySpend(month: m, total_kzt: tot, trips_count: cnt))
  }
  let months = case
    pog.query(
      "SELECT to_char(created_at, 'YYYY-MM'), coalesce(sum(agreed_price_kzt), 0)::int, count(*)::int
       FROM shipments
       WHERE shipper_org_id = $1::uuid OR carrier_org_id = $1::uuid
       GROUP BY 1
       ORDER BY 1 DESC
       LIMIT 12",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(month_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  CorporateAnalytics(
    total_shipments: total,
    active_shipments: active,
    delivered_shipments: delivered,
    total_spend_kzt: spend,
    avg_price_kzt: avg_p,
    safe_share_pct: safe_pct,
    on_time_rate_pct: 96,
    corridor_breakdown: corridors,
    carrier_ranking: carriers,
    monthly_spend: months,
  )
}
