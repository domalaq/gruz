import gleam/dynamic/decode
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gruz/adapters/cargoruqsat
import gruz/adapters/insurance_and_permits
import gruz/auth/security
import gruz/domain/stage3.{
  type BorderBooking, type BrokerRequest, type CustomsBroker, type GpsPing,
  type InsurancePolicy, type IntlPermit, type SafeEscrow,
  type ShipmentLogisticsBundle, BorderBooking, BrokerRequest, CustomsBroker,
  GpsPing, InsurancePolicy, IntlPermit, SafeEscrow, ShipmentLogisticsBundle,
}
import pog

fn border_booking_decoder() -> decode.Decoder(BorderBooking) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use shipment_code <- decode.field(2, decode.string)
  use driver_name <- decode.field(3, decode.string)
  use tractor_plate <- decode.field(4, decode.string)
  use checkpoint <- decode.field(5, decode.string)
  use slot_at <- decode.field(6, decode.string)
  use integration_mode <- decode.field(7, decode.string)
  use handoff_url <- decode.field(8, decode.optional(decode.string))
  use external_ticket_no <- decode.field(9, decode.optional(decode.string))
  use status <- decode.field(10, decode.string)
  decode.success(BorderBooking(
    id:,
    shipment_id:,
    shipment_code:,
    driver_name:,
    tractor_plate:,
    checkpoint:,
    slot_at:,
    integration_mode:,
    handoff_url:,
    external_ticket_no:,
    status:,
    disclaimer: cargoruqsat.kz_cn_disclaimer,
  ))
}

fn customs_broker_decoder() -> decode.Decoder(CustomsBroker) {
  use id <- decode.field(0, decode.string)
  use company_name <- decode.field(1, decode.string)
  use bin_iin <- decode.field(2, decode.string)
  use contact_phone <- decode.field(3, decode.string)
  use email <- decode.field(4, decode.optional(decode.string))
  use checkpoints <- decode.field(5, decode.list(decode.string))
  use corridors <- decode.field(6, decode.list(decode.string))
  use specializations <- decode.field(7, decode.list(decode.string))
  use experience_years <- decode.field(8, decode.int)
  use license_ref <- decode.field(9, decode.string)
  use rating_avg <- decode.field(10, decode.float)
  use reviews_count <- decode.field(11, decode.int)
  use base_fee_kzt <- decode.field(12, decode.optional(decode.int))
  use verified <- decode.field(13, decode.bool)
  decode.success(CustomsBroker(
    id:,
    company_name:,
    bin_iin:,
    contact_phone:,
    email:,
    checkpoints:,
    corridors:,
    specializations:,
    experience_years:,
    license_ref:,
    rating_avg:,
    reviews_count:,
    base_fee_kzt:,
    verified:,
  ))
}

fn broker_request_decoder() -> decode.Decoder(BrokerRequest) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use broker_id <- decode.field(2, decode.string)
  use broker_name <- decode.field(3, decode.string)
  use corridor <- decode.field(4, decode.string)
  use notes <- decode.field(5, decode.optional(decode.string))
  use status <- decode.field(6, decode.string)
  use created_at <- decode.field(7, decode.string)
  decode.success(BrokerRequest(
    id:,
    shipment_id:,
    broker_id:,
    broker_name:,
    corridor:,
    notes:,
    status:,
    created_at:,
  ))
}

fn permit_decoder() -> decode.Decoder(IntlPermit) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use shipment_code <- decode.field(2, decode.optional(decode.string))
  use permit_kind <- decode.field(3, decode.string)
  use corridor <- decode.field(4, decode.string)
  use permit_number <- decode.field(5, decode.string)
  use issuer <- decode.field(6, decode.string)
  use expires_at <- decode.field(7, decode.string)
  use status <- decode.field(8, decode.string)
  decode.success(IntlPermit(
    id:,
    organization_id:,
    shipment_code:,
    permit_kind:,
    corridor:,
    permit_number:,
    issuer:,
    expires_at:,
    status:,
  ))
}

fn insurance_decoder() -> decode.Decoder(InsurancePolicy) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use insurer_name <- decode.field(2, decode.string)
  use coverage_type <- decode.field(3, decode.string)
  use cargo_value_kzt <- decode.field(4, decode.int)
  use premium_kzt <- decode.field(5, decode.int)
  use status <- decode.field(6, decode.string)
  use policy_number <- decode.field(7, decode.optional(decode.string))
  use valid_until <- decode.field(8, decode.optional(decode.string))
  decode.success(InsurancePolicy(
    id:,
    shipment_id:,
    insurer_name:,
    coverage_type:,
    cargo_value_kzt:,
    premium_kzt:,
    status:,
    policy_number:,
    valid_until:,
    legal_disclaimer: insurance_and_permits.insurance_legal_disclaimer,
  ))
}

fn gps_ping_decoder() -> decode.Decoder(GpsPing) {
  use id <- decode.field(0, decode.int)
  use shipment_id <- decode.field(1, decode.string)
  use lat <- decode.field(2, decode.float)
  use lng <- decode.field(3, decode.float)
  use speed_kmh <- decode.field(4, decode.float)
  use source <- decode.field(5, decode.string)
  use location_label <- decode.field(6, decode.string)
  use recorded_at <- decode.field(7, decode.string)
  decode.success(GpsPing(
    id:,
    shipment_id:,
    lat:,
    lng:,
    speed_kmh:,
    source:,
    location_label:,
    recorded_at:,
  ))
}

fn safe_escrow_decoder() -> decode.Decoder(SafeEscrow) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use provider_name <- decode.field(2, decode.string)
  use provider_ref <- decode.field(3, decode.optional(decode.string))
  use gross_amount_kzt <- decode.field(4, decode.int)
  use platform_fee_kzt <- decode.field(5, decode.int)
  use carrier_payout_kzt <- decode.field(6, decode.int)
  use prepayment_kzt <- decode.field(7, decode.int)
  use status <- decode.field(8, decode.string)
  use loading_confirmed_at <- decode.field(9, decode.optional(decode.string))
  use delivery_confirmed_at <- decode.field(10, decode.optional(decode.string))
  use dispute_reason <- decode.field(11, decode.optional(decode.string))
  decode.success(SafeEscrow(
    id:,
    shipment_id:,
    provider_name:,
    provider_ref:,
    gross_amount_kzt:,
    platform_fee_kzt:,
    carrier_payout_kzt:,
    prepayment_kzt:,
    status:,
    loading_confirmed_at:,
    delivery_confirmed_at:,
    dispute_reason:,
  ))
}

type ShipmentRef {
  ShipmentRef(
    id: String,
    code: String,
    corridor: String,
    gps_sharing_enabled: Bool,
    gps_share_token: Option(String),
    agreed_price_kzt: Int,
    platform_fee_kzt: Int,
    carrier_payout_kzt: Int,
  )
}

fn find_shipment_ref(
  conn: pog.Connection,
  code: String,
) -> Result(ShipmentRef, String) {
  let dec = {
    use id <- decode.field(0, decode.string)
    use scode <- decode.field(1, decode.string)
    use corridor <- decode.field(2, decode.string)
    use gps_on <- decode.field(3, decode.bool)
    use gps_tok <- decode.field(4, decode.optional(decode.string))
    use agreed <- decode.field(5, decode.int)
    use fee <- decode.field(6, decode.int)
    use payout <- decode.field(7, decode.int)
    decode.success(ShipmentRef(
      id:,
      code: scode,
      corridor:,
      gps_sharing_enabled: gps_on,
      gps_share_token: gps_tok,
      agreed_price_kzt: agreed,
      platform_fee_kzt: fee,
      carrier_payout_kzt: payout,
    ))
  }
  case
    pog.query(
      "SELECT s.id::text, s.code, coalesce(c.corridor, 'KZ-CN'),
              s.gps_sharing_enabled, s.gps_share_token,
              s.agreed_price_kzt::int, s.platform_fee_kzt::int, s.carrier_payout_kzt::int
       FROM shipments s
       LEFT JOIN cargos c ON c.id = s.cargo_id
       WHERE s.code = $1",
    )
    |> pog.parameter(pog.text(code))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [ref, ..])) -> Ok(ref)
    _ -> Error("Рейс не найден")
  }
}

pub fn get_shipment_logistics_bundle(
  conn: pog.Connection,
  code: String,
) -> Result(ShipmentLogisticsBundle, String) {
  use ref <- result.try(find_shipment_ref(conn, code))

  let bookings = case
    pog.query(
      "SELECT b.id::text, b.shipment_id::text, s.code, d.full_name, v.plate_number,
              b.checkpoint, to_char(b.slot_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
              b.integration_mode, b.handoff_url, b.external_ticket_no, b.status
       FROM cargoruqsat_bookings b
       JOIN shipments s ON s.id = b.shipment_id
       JOIN drivers d ON d.id = b.driver_id
       JOIN vehicles v ON v.id = b.tractor_id
       WHERE b.shipment_id = $1::uuid
       ORDER BY b.created_at DESC",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.returning(border_booking_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let broker_reqs = case
    pog.query(
      "SELECT r.id::text, r.shipment_id::text, r.broker_id::text, b.company_name,
              r.corridor, r.notes, r.status,
              to_char(r.created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"')
       FROM broker_requests r
       JOIN customs_brokers b ON b.id = r.broker_id
       WHERE r.shipment_id = $1::uuid
       ORDER BY r.created_at DESC",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.returning(broker_request_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let policies = case
    pog.query(
      "SELECT id::text, shipment_id::text, insurer_name, coverage_type,
              cargo_value_kzt::int, premium_kzt::int, status, policy_number, valid_until::text
       FROM insurance_policies
       WHERE shipment_id = $1::uuid
       ORDER BY created_at DESC",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.returning(insurance_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let pings = case
    pog.query(
      "SELECT id::int, shipment_id::text, lat::float8, lng::float8, speed_kmh::float8,
              source, location_label,
              to_char(recorded_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"')
       FROM gps_pings
       WHERE shipment_id = $1::uuid
       ORDER BY recorded_at DESC
       LIMIT 20",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.returning(gps_ping_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }

  let escrow = case
    pog.query(
      "SELECT id::text, shipment_id::text, provider_name, provider_ref,
              gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
              prepayment_kzt::int, status,
              to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
              to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
              dispute_reason
       FROM safe_transactions
       WHERE shipment_id = $1::uuid",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.returning(safe_escrow_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [e, ..])) -> Some(e)
    _ -> None
  }

  let share_url = case ref.gps_sharing_enabled, ref.gps_share_token {
    True, Some(tok) -> Some("/track/" <> tok)
    _, _ -> None
  }

  Ok(ShipmentLogisticsBundle(
    shipment_code: ref.code,
    corridor: ref.corridor,
    gps_sharing_enabled: ref.gps_sharing_enabled,
    gps_share_url: share_url,
    border_bookings: bookings,
    broker_requests: broker_reqs,
    insurance_policies: policies,
    gps_pings: pings,
    safe_escrow: escrow,
    required_permits: insurance_and_permits.required_permits_for_corridor(
      ref.corridor,
    ),
  ))
}

pub fn create_border_booking(
  conn: pog.Connection,
  code: String,
  carrier_org_id: String,
  driver_id: String,
  tractor_id: String,
  checkpoint: String,
  slot_at: String,
  ticket_no: Option(String),
) -> Result(BorderBooking, String) {
  use ref <- result.try(find_shipment_ref(conn, code))

  let drv_dec = {
    use full_name <- decode.field(0, decode.string)
    use lic_exp <- decode.field(1, decode.string)
    use pass_exp <- decode.field(2, decode.optional(decode.string))
    decode.success(#(full_name, lic_exp, pass_exp))
  }
  use #(driver_name, lic_exp, pass_exp) <- result.try(
    case
      pog.query(
        "SELECT full_name, license_expires_at::text, passport_expires_at::text
       FROM drivers WHERE id = $1::uuid",
      )
      |> pog.parameter(pog.text(driver_id))
      |> pog.returning(drv_dec)
      |> pog.execute(conn)
    {
      Ok(pog.Returned(_, [row, ..])) -> Ok(row)
      _ -> Error("Водитель не найден")
    },
  )

  let plate_dec = {
    use p <- decode.field(0, decode.string)
    decode.success(p)
  }
  use tractor_plate <- result.try(
    case
      pog.query("SELECT plate_number FROM vehicles WHERE id = $1::uuid")
      |> pog.parameter(pog.text(tractor_id))
      |> pog.returning(plate_dec)
      |> pog.execute(conn)
    {
      Ok(pog.Returned(_, [p, ..])) -> Ok(p)
      _ -> Error("Тягач не найден")
    },
  )

  use prefill <- result.try(cargoruqsat.prepare_booking(
    checkpoint,
    slot_at,
    lic_exp,
    pass_exp,
    tractor_plate,
  ))

  let status = case ticket_no {
    Some(t) if t != "" -> "booked"
    _ -> "prepared"
  }

  let sql =
    "INSERT INTO cargoruqsat_bookings (
       shipment_id, carrier_org_id, driver_id, tractor_id, checkpoint, slot_at,
       external_ticket_no, status, integration_mode, handoff_url
     ) VALUES (
       $1::uuid, $2::uuid, $3::uuid, $4::uuid, $5, $6::text::timestamptz,
       $7, $8, $9, $10
     )
     RETURNING id::text"
  let id_dec = {
    use id <- decode.field(0, decode.string)
    decode.success(id)
  }
  case
    pog.query(sql)
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.text(carrier_org_id))
    |> pog.parameter(pog.text(driver_id))
    |> pog.parameter(pog.text(tractor_id))
    |> pog.parameter(pog.text(checkpoint))
    |> pog.parameter(pog.text(slot_at))
    |> pog.parameter(pog.nullable(pog.text, ticket_no))
    |> pog.parameter(pog.text(status))
    |> pog.parameter(pog.text(prefill.integration_mode))
    |> pog.parameter(pog.text(prefill.handoff_url))
    |> pog.returning(id_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [booking_id, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           VALUES ($1::uuid, 'CarGoRuqsat', 'border_queue_prepared', jsonb_build_object('checkpoint', $2::text))",
        )
        |> pog.parameter(pog.text(ref.id))
        |> pog.parameter(pog.text(checkpoint))
        |> pog.execute(conn)
      Ok(BorderBooking(
        id: booking_id,
        shipment_id: ref.id,
        shipment_code: ref.code,
        driver_name:,
        tractor_plate:,
        checkpoint:,
        slot_at:,
        integration_mode: prefill.integration_mode,
        handoff_url: Some(prefill.handoff_url),
        external_ticket_no: ticket_no,
        status:,
        disclaimer: prefill.disclaimer,
      ))
    }
    _ -> Error("Не удалось сохранить заявку CarGoRuqsat")
  }
}

pub fn confirm_border_ticket(
  conn: pog.Connection,
  booking_id: String,
  ticket_no: String,
) -> Result(BorderBooking, String) {
  let clean = string.trim(ticket_no)
  case clean == "" {
    True -> Error("Укажите номер талона CarGoRuqsat")
    False ->
      case
        pog.query(
          "UPDATE cargoruqsat_bookings b
           SET external_ticket_no = $2, status = 'booked'
           FROM shipments s, drivers d, vehicles v
           WHERE b.id = $1::uuid
             AND s.id = b.shipment_id AND d.id = b.driver_id AND v.id = b.tractor_id
           RETURNING b.id::text, b.shipment_id::text, s.code, d.full_name, v.plate_number,
                     b.checkpoint, to_char(b.slot_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                     b.integration_mode, b.handoff_url, b.external_ticket_no, b.status",
        )
        |> pog.parameter(pog.text(booking_id))
        |> pog.parameter(pog.text(clean))
        |> pog.returning(border_booking_decoder())
        |> pog.execute(conn)
      {
        Ok(pog.Returned(_, [updated, ..])) -> {
          let _ =
            pog.query(
              "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
               VALUES ($1::uuid, 'CarGoRuqsat', 'border_ticket_attached', jsonb_build_object('ticket', $2::text))",
            )
            |> pog.parameter(pog.text(updated.shipment_id))
            |> pog.parameter(pog.text(clean))
            |> pog.execute(conn)
          Ok(updated)
        }
        _ -> Error("Бронирование CarGoRuqsat не найдено")
      }
  }
}

pub fn list_customs_brokers(
  conn: pog.Connection,
  corridor: String,
) -> List(CustomsBroker) {
  let clean = string.uppercase(string.trim(corridor))
  let all = case
    pog.query(
      "SELECT id::text, company_name, bin_iin, contact_phone, email,
              checkpoints, corridors, specializations, experience_years,
              license_ref, rating_avg::float8, reviews_count, base_fee_kzt::int, verified
       FROM customs_brokers
       ORDER BY rating_avg DESC, reviews_count DESC",
    )
    |> pog.returning(customs_broker_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
  case clean == "" || clean == "ALL" {
    True -> all
    False -> list.filter(all, fn(b) { list.contains(b.corridors, clean) })
  }
}

pub fn create_broker_request(
  conn: pog.Connection,
  code: String,
  broker_id: String,
  requester_org_id: String,
  notes: Option(String),
) -> Result(BrokerRequest, String) {
  use ref <- result.try(find_shipment_ref(conn, code))
  case
    pog.query(
      "INSERT INTO broker_requests (shipment_id, broker_id, requester_org_id, corridor, notes, status)
       VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, 'requested')
       RETURNING id::text, shipment_id::text, broker_id::text,
                 (SELECT company_name FROM customs_brokers WHERE id = $2::uuid),
                 corridor, notes, status,
                 to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"')",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.text(broker_id))
    |> pog.parameter(pog.text(requester_org_id))
    |> pog.parameter(pog.text(ref.corridor))
    |> pog.parameter(pog.nullable(pog.text, notes))
    |> pog.returning(broker_request_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [req, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           VALUES ($1::uuid, 'Таможня', 'broker_requested', jsonb_build_object('broker', $2::text))",
        )
        |> pog.parameter(pog.text(ref.id))
        |> pog.parameter(pog.text(req.broker_name))
        |> pog.execute(conn)
      Ok(req)
    }
    _ -> Error("Не удалось отправить запрос таможенному брокеру")
  }
}

pub fn list_permits(conn: pog.Connection, org_id: String) -> List(IntlPermit) {
  case
    pog.query(
      "SELECT p.id::text, p.organization_id::text, s.code, p.permit_kind, p.corridor,
              p.permit_number, p.issuer, p.expires_at::text, p.status
       FROM intl_permits p
       LEFT JOIN shipments s ON s.id = p.shipment_id
       WHERE p.organization_id = $1::uuid
       ORDER BY p.expires_at ASC",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(permit_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn create_permit(
  conn: pog.Connection,
  org_id: String,
  shipment_code: Option(String),
  permit_kind: String,
  corridor: String,
  permit_number: String,
  issuer: String,
  expires_at: String,
) -> Result(IntlPermit, String) {
  let ship_id = case shipment_code {
    Some(c) if c != "" ->
      case find_shipment_ref(conn, c) {
        Ok(r) -> Some(r.id)
        Error(_) -> None
      }
    _ -> None
  }
  case
    pog.query(
      "INSERT INTO intl_permits (
         organization_id, shipment_id, permit_kind, corridor, permit_number, issuer, expires_at, status
       ) VALUES (
         $1::uuid, $2::text::uuid, $3, $4, $5, $6, $7::text::date, 'active'
       )
       RETURNING id::text, organization_id::text, $8::text, permit_kind, corridor,
                 permit_number, issuer, expires_at::text, status",
    )
    |> pog.parameter(pog.text(org_id))
    |> pog.parameter(pog.nullable(pog.text, ship_id))
    |> pog.parameter(pog.text(permit_kind))
    |> pog.parameter(pog.text(corridor))
    |> pog.parameter(pog.text(permit_number))
    |> pog.parameter(pog.text(issuer))
    |> pog.parameter(pog.text(expires_at))
    |> pog.parameter(pog.nullable(pog.text, shipment_code))
    |> pog.returning(permit_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [p, ..])) -> Ok(p)
    _ -> Error("Не удалось зарегистрировать дозвол / разрешение")
  }
}

pub fn create_insurance_quote(
  conn: pog.Connection,
  code: String,
  org_id: String,
  insurer_name: String,
  coverage_type: String,
  cargo_value_kzt: Int,
) -> Result(InsurancePolicy, String) {
  use ref <- result.try(find_shipment_ref(conn, code))
  use quote <- result.try(insurance_and_permits.calculate_quote(
    insurer_name,
    coverage_type,
    cargo_value_kzt,
  ))
  case
    pog.query(
      "INSERT INTO insurance_policies (
         shipment_id, organization_id, insurer_name, coverage_type,
         cargo_value_kzt, premium_kzt, status, disclaimer_acknowledged
       ) VALUES ($1::uuid, $2::uuid, $3, $4, $5, $6, 'quoted', true)
       RETURNING id::text, shipment_id::text, insurer_name, coverage_type,
                 cargo_value_kzt::int, premium_kzt::int, status, policy_number, valid_until::text",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.text(org_id))
    |> pog.parameter(pog.text(quote.insurer_name))
    |> pog.parameter(pog.text(quote.coverage_type))
    |> pog.parameter(pog.int(quote.cargo_value_kzt))
    |> pog.parameter(pog.int(quote.premium_kzt))
    |> pog.returning(insurance_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [pol, ..])) -> Ok(pol)
    _ -> Error("Не удалось рассчитать заявку на страхование")
  }
}

pub fn activate_insurance_policy(
  conn: pog.Connection,
  policy_id: String,
) -> Result(InsurancePolicy, String) {
  let pol_no =
    "POL-KZ-2026-"
    <> string.uppercase(string.slice(security.random_id(""), 1, 6))
  case
    pog.query(
      "UPDATE insurance_policies
       SET status = 'active_policy', policy_number = $2, valid_until = (CURRENT_DATE + INTERVAL '30 days')::date
       WHERE id = $1::uuid
       RETURNING id::text, shipment_id::text, insurer_name, coverage_type,
                 cargo_value_kzt::int, premium_kzt::int, status, policy_number, valid_until::text",
    )
    |> pog.parameter(pog.text(policy_id))
    |> pog.parameter(pog.text(pol_no))
    |> pog.returning(insurance_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [pol, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           VALUES ($1::uuid, $2, 'insurance_policy_issued', jsonb_build_object('policy_number', $3::text))",
        )
        |> pog.parameter(pog.text(pol.shipment_id))
        |> pog.parameter(pog.text(pol.insurer_name))
        |> pog.parameter(pog.text(pol_no))
        |> pog.execute(conn)
      Ok(pol)
    }
    _ -> Error("Заявка на страхование не найдена")
  }
}

pub fn toggle_gps_sharing(
  conn: pog.Connection,
  code: String,
  enabled: Bool,
) -> Result(#(Bool, Option(String)), String) {
  use ref <- result.try(find_shipment_ref(conn, code))
  let tok = case enabled {
    True -> Some(security.random_id("gps"))
    False -> None
  }
  case
    pog.query(
      "UPDATE shipments
       SET gps_sharing_enabled = $2,
           gps_share_token = $3,
           gps_share_expires_at = CASE WHEN $2 THEN now() + INTERVAL '72 hours' ELSE NULL END
       WHERE id = $1::uuid",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.bool(enabled))
    |> pog.parameter(pog.nullable(pog.text, tok))
    |> pog.execute(conn)
  {
    Ok(_) -> Ok(#(enabled, option.map(tok, fn(t) { "/track/" <> t })))
    Error(_) -> Error("Не удалось изменить режим передачи геолокации")
  }
}

pub fn record_gps_ping(
  conn: pog.Connection,
  code: String,
  lat: Float,
  lng: Float,
  speed_kmh: Float,
  source: String,
  location_label: String,
) -> Result(GpsPing, String) {
  use ref <- result.try(find_shipment_ref(conn, code))
  let clean_src = case source {
    "temp_link" | "telematics_api" -> source
    _ -> "driver_app"
  }
  case
    pog.query(
      "INSERT INTO gps_pings (shipment_id, point, lat, lng, speed_kmh, source, location_label)
       VALUES ($1::uuid, ST_SetSRID(ST_MakePoint($3, $2), 4326)::geography, $2, $3, $4, $5, $6)
       RETURNING id::int, shipment_id::text, lat::float8, lng::float8, speed_kmh::float8,
                 source, location_label,
                 to_char(recorded_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"')",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.float(lat))
    |> pog.parameter(pog.float(lng))
    |> pog.parameter(pog.float(speed_kmh))
    |> pog.parameter(pog.text(clean_src))
    |> pog.parameter(pog.text(location_label))
    |> pog.returning(gps_ping_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [ping, ..])) -> {
      let _ =
        pog.query(
          "UPDATE shipments
           SET last_gps_point = ST_SetSRID(ST_MakePoint($3, $2), 4326)::geography,
               last_gps_at = now(),
               gps_sharing_enabled = true
           WHERE id = $1::uuid",
        )
        |> pog.parameter(pog.text(ref.id))
        |> pog.parameter(pog.float(lat))
        |> pog.parameter(pog.float(lng))
        |> pog.execute(conn)
      Ok(ping)
    }
    _ -> Error("Не удалось записать GPS-координаты")
  }
}

pub fn transition_safe_escrow(
  conn: pog.Connection,
  code: String,
  action: String,
  prepayment_kzt: Int,
  dispute_reason: Option(String),
) -> Result(SafeEscrow, String) {
  use ref <- result.try(find_shipment_ref(conn, code))

  // Ensure safe_transactions row exists for this shipment
  let _ =
    pog.query(
      "INSERT INTO safe_transactions (
         shipment_id, provider_name, provider_ref, gross_amount_kzt,
         platform_fee_kzt, carrier_payout_kzt, prepayment_kzt, status
       ) VALUES ($1::uuid, 'Kaspi / Halyk Escrow Partner KZ', $2, $3, $4, $5, $6, 'pending_deposit')
       ON CONFLICT (shipment_id) DO NOTHING",
    )
    |> pog.parameter(pog.text(ref.id))
    |> pog.parameter(pog.text("SAFE-" <> ref.code))
    |> pog.parameter(pog.int(ref.agreed_price_kzt))
    |> pog.parameter(pog.int(ref.platform_fee_kzt))
    |> pog.parameter(pog.int(ref.carrier_payout_kzt))
    |> pog.parameter(pog.int(prepayment_kzt))
    |> pog.execute(conn)

  let sql = case action {
    "reserve" ->
      "UPDATE safe_transactions SET status = 'reserved', prepayment_kzt = $2, updated_at = now()
       WHERE shipment_id = $1::uuid
       RETURNING id::text, shipment_id::text, provider_name, provider_ref,
                 gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
                 prepayment_kzt::int, status,
                 to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 dispute_reason"
    "confirm_loading" ->
      "UPDATE safe_transactions SET loading_confirmed_at = now(), updated_at = now()
       WHERE shipment_id = $1::uuid
       RETURNING id::text, shipment_id::text, provider_name, provider_ref,
                 gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
                 prepayment_kzt::int, status,
                 to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 dispute_reason"
    "confirm_delivery_and_release" ->
      "UPDATE safe_transactions SET delivery_confirmed_at = now(), status = 'released', updated_at = now()
       WHERE shipment_id = $1::uuid
       RETURNING id::text, shipment_id::text, provider_name, provider_ref,
                 gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
                 prepayment_kzt::int, status,
                 to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 dispute_reason"
    "dispute" ->
      "UPDATE safe_transactions SET status = 'disputed', dispute_reason = $2, updated_at = now()
       WHERE shipment_id = $1::uuid
       RETURNING id::text, shipment_id::text, provider_name, provider_ref,
                 gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
                 prepayment_kzt::int, status,
                 to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
                 dispute_reason"
    _ ->
      "SELECT id::text, shipment_id::text, provider_name, provider_ref,
              gross_amount_kzt::int, platform_fee_kzt::int, carrier_payout_kzt::int,
              prepayment_kzt::int, status,
              to_char(loading_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
              to_char(delivery_confirmed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS\"Z\"'),
              dispute_reason
       FROM safe_transactions WHERE shipment_id = $1::uuid"
  }

  let q = case action {
    "reserve" ->
      pog.query(sql)
      |> pog.parameter(pog.text(ref.id))
      |> pog.parameter(pog.int(prepayment_kzt))
    "dispute" ->
      pog.query(sql)
      |> pog.parameter(pog.text(ref.id))
      |> pog.parameter(
        pog.text(option.unwrap(
          dispute_reason,
          "Претензия по срокам/сохранности",
        )),
      )
    _ -> pog.query(sql) |> pog.parameter(pog.text(ref.id))
  }

  case q |> pog.returning(safe_escrow_decoder()) |> pog.execute(conn) {
    Ok(pog.Returned(_, [escrow, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           VALUES ($1::uuid, 'SAFE Escrow', $2, jsonb_build_object('status', $3::text))",
        )
        |> pog.parameter(pog.text(ref.id))
        |> pog.parameter(pog.text("safe_" <> action))
        |> pog.parameter(pog.text(escrow.status))
        |> pog.execute(conn)
      Ok(escrow)
    }
    _ -> Error("Не удалось обновить статус SAFE-сделки")
  }
}
