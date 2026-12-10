//// Live PostgreSQL 18 + PostGIS 3.7 repository powered by `pog`.

import gleam/dynamic/decode
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import gruz/auth/security
import gruz/domain/bidding.{
  type CargoBid, type ShipmentReview, CargoBid, ShipmentReview,
}
import gruz/domain/document.{type DocumentRecord, DocumentRecord}
import gruz/domain/exchange.{
  type CalendarEntry, type TruckAvailability, CalendarEntry, TruckAvailability,
}
import gruz/domain/fleet.{type Driver, type Vehicle, Driver, Vehicle}
import gruz/domain/organization.{
  type LegalForm, type Organization, type OrganizationRole, type UserProfile,
  type UserSessionInfo, Organization, UserProfile, UserSessionInfo,
}
import gruz/domain/settlement
import gruz/domain/shipment.{
  type CargoSummary, type ShipmentStage, type ShipmentSummary, CargoSummary,
  ShipmentSummary,
}
import gruz/domain/verification.{type VerificationStatus}
import pog

pub type NewCargoInput {
  NewCargoInput(
    shipper_org_id: String,
    origin_city: String,
    origin_address: Option(String),
    destination_city: String,
    destination_address: Option(String),
    corridor: String,
    load_date: String,
    cargo_name: String,
    weight_tons: Float,
    body_type: String,
    price_kzt: Int,
    payment_model: settlement.PaymentModel,
    insurance_requested: Bool,
    notes: Option(String),
  )
}

pub type NewTruckInput {
  NewTruckInput(
    carrier_org_id: String,
    vehicle_id: String,
    location_city: String,
    desired_directions: List(String),
    available_from: String,
    backhaul_ready: Bool,
  )
}

pub fn register_org_and_user(
  conn: pog.Connection,
  legal_form: LegalForm,
  bin_iin: String,
  company_name: String,
  role_type: OrganizationRole,
  full_name: String,
  phone: String,
  email: Option(String),
  password: String,
) -> Result(#(UserProfile, Organization), String) {
  let password_hash = security.hash_password(password)

  let tx_res =
    pog.transaction(conn, fn(tx) {
      let org_sql =
        "INSERT INTO organizations (legal_form, bin_iin, name, role_type, verification_status)
         VALUES ($1, $2, $3, $4, 'unverified')
         RETURNING id::text, legal_form, bin_iin, name, role_type, verification_status, verification_note"

      use org_ret <- result.try(
        pog.query(org_sql)
        |> pog.parameter(
          pog.text(organization.legal_form_to_string(legal_form)),
        )
        |> pog.parameter(pog.text(bin_iin))
        |> pog.parameter(pog.text(company_name))
        |> pog.parameter(pog.text(organization.role_to_string(role_type)))
        |> pog.returning(org_row_decoder())
        |> pog.execute(tx)
        |> result.map_error(format_pg_error),
      )

      use org <- result.try(case org_ret.rows {
        [first, ..] -> Ok(first)
        [] -> Error("Не удалось создать организацию")
      })

      let user_sql =
        "INSERT INTO users (organization_id, full_name, phone, email, password_hash, user_role)
         VALUES ($1::uuid, $2, $3, $4, $5, 'owner')
         RETURNING id::text, organization_id::text, full_name, phone, email, user_role"

      use user_ret <- result.try(
        pog.query(user_sql)
        |> pog.parameter(pog.text(org.id))
        |> pog.parameter(pog.text(full_name))
        |> pog.parameter(pog.text(phone))
        |> pog.parameter(pog.nullable(pog.text, email))
        |> pog.parameter(pog.text(password_hash))
        |> pog.returning(user_row_decoder())
        |> pog.execute(tx)
        |> result.map_error(format_pg_error),
      )

      case user_ret.rows {
        [user, ..] -> Ok(#(user, org))
        [] -> Error("Не удалось создать пользователя")
      }
    })

  case tx_res {
    Ok(pair) -> Ok(pair)
    Error(pog.TransactionRolledBack(msg)) -> Error(msg)
    Error(pog.TransactionQueryError(err)) -> Error(format_pg_error(err))
  }
}

pub fn authenticate_user(
  conn: pog.Connection,
  identifier: String,
  password: String,
) -> Result(#(UserProfile, Organization), String) {
  let sql =
    "SELECT u.id::text, u.organization_id::text, u.full_name, u.phone, u.email, u.user_role, u.password_hash,
            o.id::text, o.legal_form, o.bin_iin, o.name, o.role_type, o.verification_status, o.verification_note
     FROM users u
     JOIN organizations o ON o.id = u.organization_id
     WHERE u.phone = $1 OR u.email = $1
     LIMIT 1"

  let decoder = {
    use uid <- decode.field(0, decode.string)
    use oid <- decode.field(1, decode.string)
    use full_name <- decode.field(2, decode.string)
    use phone <- decode.field(3, decode.string)
    use email <- decode.field(4, decode.optional(decode.string))
    use user_role <- decode.field(5, decode.string)
    use pw_hash <- decode.field(6, decode.optional(decode.string))
    use org_id <- decode.field(7, decode.string)
    use lf_s <- decode.field(8, decode.string)
    use bin_iin <- decode.field(9, decode.string)
    use org_name <- decode.field(10, decode.string)
    use role_s <- decode.field(11, decode.string)
    use ver_s <- decode.field(12, decode.string)
    use ver_note <- decode.field(13, decode.optional(decode.string))
    let org =
      Organization(
        id: org_id,
        legal_form: result.unwrap(
          organization.legal_form_from_string(lf_s),
          organization.Too,
        ),
        bin_iin:,
        name: org_name,
        role_type: result.unwrap(
          organization.role_from_string(role_s),
          organization.DirectShipper,
        ),
        verification_status: result.unwrap(
          verification.from_string(ver_s),
          verification.Unverified,
        ),
        verification_note: ver_note,
      )
    let user =
      UserProfile(
        id: uid,
        organization_id: oid,
        full_name:,
        phone:,
        email:,
        user_role:,
      )
    decode.success(#(user, org, pw_hash))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(identifier))
    |> pog.returning(decoder)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(user, org, option.Some(pw_hash)), ..])) ->
      case security.verify_password(password, pw_hash) {
        True -> Ok(#(user, org))
        False -> Error("Неверный телефон/email или пароль")
      }
    Ok(pog.Returned(_, [#(_, _, option.None), ..])) ->
      Error("Для этого аккаунта настроен вход по SMS-коду (OTP)")
    Ok(_) -> Error("Неверный телефон/email или пароль")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn create_otp_challenge(
  conn: pog.Connection,
  target: String,
  channel: String,
  purpose: String,
  code_hash: String,
) -> Result(String, String) {
  let sql =
    "INSERT INTO otp_challenges (target, channel, purpose, code_hash, expires_at)
     VALUES ($1, $2, $3, $4, now() + interval '5 minutes')
     RETURNING id::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(target))
    |> pog.parameter(pog.text(channel))
    |> pog.parameter(pog.text(purpose))
    |> pog.parameter(pog.text(code_hash))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [id, ..])) -> Ok(id)
    Ok(_) -> Error("Не удалось создать OTP-код")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn verify_and_consume_otp(
  conn: pog.Connection,
  target: String,
  purpose: String,
  code_hash: String,
) -> Result(Nil, String) {
  let find_sql =
    "SELECT id::text, code_hash, attempts, max_attempts
     FROM otp_challenges
     WHERE target = $1 AND purpose = $2
       AND consumed_at IS NULL
       AND expires_at > now()
     ORDER BY created_at DESC
     LIMIT 1"

  let decoder = {
    use id <- decode.field(0, decode.string)
    use stored_hash <- decode.field(1, decode.string)
    use attempts <- decode.field(2, decode.int)
    use max_attempts <- decode.field(3, decode.int)
    decode.success(#(id, stored_hash, attempts, max_attempts))
  }

  case
    pog.query(find_sql)
    |> pog.parameter(pog.text(target))
    |> pog.parameter(pog.text(purpose))
    |> pog.returning(decoder)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(id, stored_hash, attempts, max_attempts), ..])) -> {
      case attempts >= max_attempts {
        True -> Error("Превышено число попыток. Запросите новый код")
        False ->
          case stored_hash == code_hash {
            True -> {
              let _ =
                pog.query(
                  "UPDATE otp_challenges SET consumed_at = now() WHERE id = $1::uuid",
                )
                |> pog.parameter(pog.text(id))
                |> pog.execute(conn)
              Ok(Nil)
            }
            False -> {
              let _ =
                pog.query(
                  "UPDATE otp_challenges SET attempts = attempts + 1 WHERE id = $1::uuid",
                )
                |> pog.parameter(pog.text(id))
                |> pog.execute(conn)
              Error("Неверный код подтверждения")
            }
          }
      }
    }
    Ok(_) -> Error("Код истёк или не найден. Запросите новый код")
    Error(err) -> Error(format_pg_error(err))
  }
}

/// Finds an existing user by phone (marking phone verified), OR automatically
/// provisions a passwordless driver account if the phone matches an invited driver.
pub fn find_or_provision_user_by_phone(
  conn: pog.Connection,
  phone: String,
) -> Result(Option(#(UserProfile, Organization)), String) {
  let sql =
    "UPDATE users
     SET phone_verified_at = coalesce(phone_verified_at, now())
     WHERE phone = $1
     RETURNING id::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(phone))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [uid, ..])) ->
      case get_session_by_user_id(conn, uid) {
        Ok(pair) -> Ok(Some(pair))
        Error(Nil) -> Ok(None)
      }
    Ok(_) -> {
      // Check if this phone belongs to a driver registered by a carrier
      let drv_sql =
        "SELECT id::text, organization_id::text, full_name
         FROM drivers
         WHERE phone = $1
         LIMIT 1"
      let drv_dec = {
        use did <- decode.field(0, decode.string)
        use oid <- decode.field(1, decode.string)
        use full_name <- decode.field(2, decode.string)
        decode.success(#(did, oid, full_name))
      }
      case
        pog.query(drv_sql)
        |> pog.parameter(pog.text(phone))
        |> pog.returning(drv_dec)
        |> pog.execute(conn)
      {
        Ok(pog.Returned(_, [#(did, oid, full_name), ..])) -> {
          let create_u =
            "INSERT INTO users (organization_id, full_name, phone, phone_verified_at, user_role)
             VALUES ($1::uuid, $2, $3, now(), 'driver')
             RETURNING id::text"
          case
            pog.query(create_u)
            |> pog.parameter(pog.text(oid))
            |> pog.parameter(pog.text(full_name))
            |> pog.parameter(pog.text(phone))
            |> pog.returning(decode.at([0], decode.string))
            |> pog.execute(conn)
          {
            Ok(pog.Returned(_, [new_uid, ..])) -> {
              let _ =
                pog.query(
                  "UPDATE drivers SET user_id = $1::uuid WHERE id = $2::uuid",
                )
                |> pog.parameter(pog.text(new_uid))
                |> pog.parameter(pog.text(did))
                |> pog.execute(conn)
              case get_session_by_user_id(conn, new_uid) {
                Ok(pair) -> Ok(Some(pair))
                Error(Nil) -> Ok(None)
              }
            }
            _ -> Ok(None)
          }
        }
        _ -> Ok(None)
      }
    }
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn create_user_session(
  conn: pog.Connection,
  user_id: String,
  refresh_token_hash: String,
  device_label: String,
) -> Result(String, String) {
  let sql =
    "INSERT INTO user_sessions (user_id, refresh_token_hash, device_label, expires_at)
     VALUES ($1::uuid, $2, $3, now() + interval '30 days')
     RETURNING id::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(user_id))
    |> pog.parameter(pog.text(refresh_token_hash))
    |> pog.parameter(pog.text(device_label))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [sid, ..])) -> Ok(sid)
    Ok(_) -> Error("Не удалось создать сессию")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn is_session_active(conn: pog.Connection, session_id: String) -> Bool {
  let sql =
    "SELECT 1 FROM user_sessions
     WHERE id = $1::uuid AND revoked_at IS NULL AND expires_at > now()
     LIMIT 1"
  case
    pog.query(sql)
    |> pog.parameter(pog.text(session_id))
    |> pog.returning(decode.at([0], decode.int))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [1, ..])) -> True
    _ -> False
  }
}

pub fn rotate_refresh_session(
  conn: pog.Connection,
  old_hash: String,
  new_hash: String,
) -> Result(#(String, UserProfile, Organization), String) {
  let sql =
    "UPDATE user_sessions
     SET refresh_token_hash = $2, last_used_at = now()
     WHERE refresh_token_hash = $1 AND revoked_at IS NULL AND expires_at > now()
     RETURNING id::text, user_id::text"

  let dec = {
    use sid <- decode.field(0, decode.string)
    use uid <- decode.field(1, decode.string)
    decode.success(#(sid, uid))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(old_hash))
    |> pog.parameter(pog.text(new_hash))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(sid, uid), ..])) ->
      case get_session_by_user_id(conn, uid) {
        Ok(#(user, org)) -> Ok(#(sid, user, org))
        Error(Nil) -> Error("Пользователь сессии не найден")
      }
    Ok(_) -> Error("Сессия отозвана или refresh-токен недействителен")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_user_sessions(
  conn: pog.Connection,
  user_id: String,
) -> List(UserSessionInfo) {
  let sql =
    "SELECT id::text, device_label, created_at::text, last_used_at::text, (revoked_at IS NOT NULL)
     FROM user_sessions
     WHERE user_id = $1::uuid
     ORDER BY created_at DESC
     LIMIT 20"

  let dec = {
    use id <- decode.field(0, decode.string)
    use device_label <- decode.field(1, decode.string)
    use created_at <- decode.field(2, decode.string)
    use last_used_at <- decode.field(3, decode.string)
    use revoked <- decode.field(4, decode.bool)
    decode.success(UserSessionInfo(
      id:,
      device_label:,
      created_at:,
      last_used_at:,
      revoked:,
    ))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(user_id))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn revoke_user_session(
  conn: pog.Connection,
  user_id: String,
  session_id: String,
) -> Result(Nil, String) {
  let sql =
    "UPDATE user_sessions
     SET revoked_at = now()
     WHERE id = $1::uuid AND user_id = $2::uuid AND revoked_at IS NULL
     RETURNING id::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(session_id))
    |> pog.parameter(pog.text(user_id))
    |> pog.returning(decode.at([0], decode.string))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [_, ..])) -> Ok(Nil)
    Ok(_) -> Error("Активная сессия не найдена")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn get_session_by_user_id(
  conn: pog.Connection,
  user_id: String,
) -> Result(#(UserProfile, Organization), Nil) {
  let sql =
    "SELECT u.id::text, u.organization_id::text, u.full_name, u.phone, u.email, u.user_role,
            o.id::text, o.legal_form, o.bin_iin, o.name, o.role_type, o.verification_status, o.verification_note
     FROM users u
     JOIN organizations o ON o.id = u.organization_id
     WHERE u.id = $1::uuid"

  let decoder = {
    use uid <- decode.field(0, decode.string)
    use oid <- decode.field(1, decode.string)
    use full_name <- decode.field(2, decode.string)
    use phone <- decode.field(3, decode.string)
    use email <- decode.field(4, decode.optional(decode.string))
    use user_role <- decode.field(5, decode.string)
    use org_id <- decode.field(6, decode.string)
    use lf_s <- decode.field(7, decode.string)
    use bin_iin <- decode.field(8, decode.string)
    use org_name <- decode.field(9, decode.string)
    use role_s <- decode.field(10, decode.string)
    use ver_s <- decode.field(11, decode.string)
    use ver_note <- decode.field(12, decode.optional(decode.string))
    decode.success(#(
      UserProfile(
        id: uid,
        organization_id: oid,
        full_name:,
        phone:,
        email:,
        user_role:,
      ),
      Organization(
        id: org_id,
        legal_form: result.unwrap(
          organization.legal_form_from_string(lf_s),
          organization.Too,
        ),
        bin_iin:,
        name: org_name,
        role_type: result.unwrap(
          organization.role_from_string(role_s),
          organization.DirectShipper,
        ),
        verification_status: result.unwrap(
          verification.from_string(ver_s),
          verification.Unverified,
        ),
        verification_note: ver_note,
      ),
    ))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(user_id))
    |> pog.returning(decoder)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [pair, ..])) -> Ok(pair)
    _ -> Error(Nil)
  }
}

pub fn moderate_organization(
  conn: pog.Connection,
  org_id: String,
  status: VerificationStatus,
  note: Option(String),
) -> Result(Organization, String) {
  let sql =
    "UPDATE organizations
     SET verification_status = $2,
         verification_note = $3,
         verified_at = CASE WHEN $2 = 'verified' THEN now() ELSE verified_at END,
         updated_at = now()
     WHERE id = $1::uuid
     RETURNING id::text, legal_form, bin_iin, name, role_type, verification_status, verification_note"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.parameter(pog.text(verification.to_string(status)))
    |> pog.parameter(pog.nullable(pog.text, note))
    |> pog.returning(org_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [org, ..])) -> Ok(org)
    Ok(_) -> Error("Организация не найдена")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_vehicles(conn: pog.Connection, org_id: String) -> List(Vehicle) {
  let sql =
    "SELECT id::text, organization_id::text, vehicle_kind, brand_model, plate_number, body_type,
            coalesce(capacity_tons, 0)::float8, coalesce(volume_m3, 0)::float8,
            ownership_basis, owner_name, intl_permits, current_status, verification_status
     FROM vehicles
     WHERE organization_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(vehicle_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_vehicle(
  conn: pog.Connection,
  v: Vehicle,
) -> Result(Vehicle, String) {
  let sql =
    "INSERT INTO vehicles (
       organization_id, vehicle_kind, brand_model, plate_number, body_type,
       capacity_tons, volume_m3, ownership_basis, owner_name, intl_permits,
       current_status, verification_status
     ) VALUES ($1::uuid, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
     RETURNING id::text, organization_id::text, vehicle_kind, brand_model, plate_number, body_type,
               coalesce(capacity_tons, 0)::float8, coalesce(volume_m3, 0)::float8,
               ownership_basis, owner_name, intl_permits, current_status, verification_status"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(v.organization_id))
    |> pog.parameter(pog.text(v.vehicle_kind))
    |> pog.parameter(pog.text(v.brand_model))
    |> pog.parameter(pog.text(v.plate_number))
    |> pog.parameter(pog.text(v.body_type))
    |> pog.parameter(pog.float(v.capacity_tons))
    |> pog.parameter(pog.float(v.volume_m3))
    |> pog.parameter(pog.text(v.ownership_basis))
    |> pog.parameter(pog.text(v.owner_name))
    |> pog.parameter(pog.array(pog.text, v.intl_permits))
    |> pog.parameter(pog.text(v.current_status))
    |> pog.parameter(pog.text(verification.to_string(v.verification_status)))
    |> pog.returning(vehicle_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось сохранить ТС")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_drivers(conn: pog.Connection, org_id: String) -> List(Driver) {
  let sql =
    "SELECT id::text, organization_id::text, full_name, iin, phone, license_number,
            license_categories, license_expires_at::text, passport_expires_at::text, verification_status
     FROM drivers
     WHERE organization_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(driver_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_driver(
  conn: pog.Connection,
  d: Driver,
) -> Result(Driver, String) {
  let sql =
    "INSERT INTO drivers (
       organization_id, full_name, iin, phone, license_number,
       license_categories, license_expires_at, passport_expires_at, verification_status
     ) VALUES ($1::uuid, $2, $3, $4, $5, $6, $7::text::date, $8::text::date, $9)
     RETURNING id::text, organization_id::text, full_name, iin, phone, license_number,
               license_categories, license_expires_at::text, passport_expires_at::text, verification_status"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(d.organization_id))
    |> pog.parameter(pog.text(d.full_name))
    |> pog.parameter(pog.text(d.iin))
    |> pog.parameter(pog.text(d.phone))
    |> pog.parameter(pog.text(d.license_number))
    |> pog.parameter(pog.array(pog.text, d.license_categories))
    |> pog.parameter(pog.text(d.license_expires_at))
    |> pog.parameter(pog.nullable(pog.text, d.passport_expires_at))
    |> pog.parameter(pog.text(verification.to_string(d.verification_status)))
    |> pog.returning(driver_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось добавить водителя")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_calendar(
  conn: pog.Connection,
  org_id: String,
) -> List(CalendarEntry) {
  let sql =
    "SELECT c.id::text, c.vehicle_id::text, c.status, c.starts_at::text, c.ends_at::text, c.note
     FROM vehicle_calendar c
     JOIN vehicles v ON v.id = c.vehicle_id
     WHERE v.organization_id = $1::uuid
     ORDER BY c.starts_at ASC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(calendar_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_calendar_entry(
  conn: pog.Connection,
  entry: CalendarEntry,
) -> Result(CalendarEntry, String) {
  let sql =
    "INSERT INTO vehicle_calendar (vehicle_id, status, starts_at, ends_at, note)
     VALUES ($1::uuid, $2, $3::text::timestamptz, $4::text::timestamptz, $5)
     RETURNING id::text, vehicle_id::text, status, starts_at::text, ends_at::text, note"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(entry.vehicle_id))
    |> pog.parameter(pog.text(entry.status))
    |> pog.parameter(pog.text(entry.starts_at))
    |> pog.parameter(pog.text(entry.ends_at))
    |> pog.parameter(pog.nullable(pog.text, entry.note))
    |> pog.returning(calendar_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось добавить запись в календарь")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_documents(
  conn: pog.Connection,
  org_id: String,
) -> List(DocumentRecord) {
  let sql =
    "SELECT id::text, organization_id::text, category, doc_type, title, s3_bucket, s3_key,
            mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold
     FROM documents
     WHERE organization_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(document_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_document(
  conn: pog.Connection,
  doc: DocumentRecord,
  sha256_hex: String,
) -> Result(DocumentRecord, String) {
  let sql =
    "INSERT INTO documents (
       organization_id, category, doc_type, title, s3_bucket, s3_key,
       sha256_hex, mime_type, size_bytes, eds_signed, expires_at, retention_until, legal_hold
     ) VALUES ($1::uuid, $2, $3, $4, $5, $6, $7, $8, 0, $9, $10::text::date, $11::text::date, $12)
     RETURNING id::text, organization_id::text, category, doc_type, title, s3_bucket, s3_key,
               mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(doc.organization_id))
    |> pog.parameter(pog.text(doc.category))
    |> pog.parameter(pog.text(doc.doc_type))
    |> pog.parameter(pog.text(doc.title))
    |> pog.parameter(pog.text(doc.s3_bucket))
    |> pog.parameter(pog.text(doc.s3_key))
    |> pog.parameter(pog.text(sha256_hex))
    |> pog.parameter(pog.text(doc.mime_type))
    |> pog.parameter(pog.bool(doc.eds_signed))
    |> pog.parameter(pog.nullable(pog.text, doc.expires_at))
    |> pog.parameter(pog.text(doc.retention_until))
    |> pog.parameter(pog.bool(doc.legal_hold))
    |> pog.returning(document_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось сохранить документ")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_cargos(conn: pog.Connection) -> List(CargoSummary) {
  let sql =
    "SELECT c.id::text, c.code, c.origin_city, c.destination_city, c.corridor,
            c.cargo_name, c.weight_tons::float8, c.body_type, coalesce(c.price_kzt, 0)::int8,
            c.payment_model, o.name, o.verification_status,
            (c.corridor IN ('RU-KZ', 'CN-KZ', 'UZ-KZ')) AS is_backhaul
     FROM cargos c
     JOIN organizations o ON o.id = c.shipper_org_id
     WHERE c.status = 'open'
     ORDER BY c.created_at DESC
     LIMIT 100"

  case
    pog.query(sql)
    |> pog.returning(cargo_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_cargo(
  conn: pog.Connection,
  input: NewCargoInput,
) -> Result(CargoSummary, String) {
  let code =
    "CRG-2026-" <> string.uppercase(string.slice(security.random_id(""), 1, 5))
  let sql =
    "INSERT INTO cargos (
       code, shipper_org_id, origin_city, origin_address, origin_point,
       destination_city, destination_address, destination_point,
       corridor, load_date, cargo_name, weight_tons, body_type,
       price_kzt, payment_model, insurance_requested, notes, status
     ) VALUES (
       $1, $2::uuid, $3, $4,
       coalesce((SELECT location FROM hubs WHERE name_ru = $3 LIMIT 1), ST_SetSRID(ST_MakePoint(76.8897, 43.2389), 4326)::geography),
       $5, $6,
       coalesce((SELECT location FROM hubs WHERE name_ru = $5 LIMIT 1), ST_SetSRID(ST_MakePoint(71.4491, 51.1694), 4326)::geography),
       $7, $8::text::date, $9, $10, $11, $12, $13, $14, $15, 'open'
     )
     RETURNING id::text, code, origin_city, destination_city, corridor,
               cargo_name, weight_tons::float8, body_type, coalesce(price_kzt, 0)::int8,
               payment_model,
               (SELECT name FROM organizations WHERE id = $2::uuid),
               (SELECT verification_status FROM organizations WHERE id = $2::uuid),
               (corridor IN ('RU-KZ', 'CN-KZ', 'UZ-KZ'))"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(code))
    |> pog.parameter(pog.text(input.shipper_org_id))
    |> pog.parameter(pog.text(input.origin_city))
    |> pog.parameter(pog.nullable(pog.text, input.origin_address))
    |> pog.parameter(pog.text(input.destination_city))
    |> pog.parameter(pog.nullable(pog.text, input.destination_address))
    |> pog.parameter(pog.text(input.corridor))
    |> pog.parameter(pog.text(input.load_date))
    |> pog.parameter(pog.text(input.cargo_name))
    |> pog.parameter(pog.float(input.weight_tons))
    |> pog.parameter(pog.text(input.body_type))
    |> pog.parameter(pog.int(input.price_kzt))
    |> pog.parameter(pog.text(settlement.to_string(input.payment_model)))
    |> pog.parameter(pog.bool(input.insurance_requested))
    |> pog.parameter(pog.nullable(pog.text, input.notes))
    |> pog.returning(cargo_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось опубликовать груз")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn list_trucks(conn: pog.Connection) -> List(TruckAvailability) {
  let sql =
    "SELECT t.id::text, t.carrier_org_id::text, o.name, o.verification_status,
            t.vehicle_id::text, v.brand_model, v.plate_number, v.body_type,
            coalesce(v.capacity_tons, 20)::float8, coalesce(v.volume_m3, 86)::float8,
            t.location_city, t.desired_directions, t.available_from::text,
            t.backhaul_ready, t.status
     FROM truck_availabilities t
     JOIN organizations o ON o.id = t.carrier_org_id
     JOIN vehicles v ON v.id = t.vehicle_id
     WHERE t.status = 'active'
     ORDER BY t.created_at DESC
     LIMIT 100"

  case
    pog.query(sql)
    |> pog.returning(truck_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_truck(
  conn: pog.Connection,
  input: NewTruckInput,
) -> Result(TruckAvailability, String) {
  let sql =
    "INSERT INTO truck_availabilities (
       carrier_org_id, vehicle_id, location_city, location_point,
       desired_directions, available_from, backhaul_ready, status
     ) VALUES (
       $1::uuid, $2::uuid, $3,
       coalesce((SELECT location FROM hubs WHERE name_ru = $3 LIMIT 1), ST_SetSRID(ST_MakePoint(76.8897, 43.2389), 4326)::geography),
       $4, $5::text::date, $6, 'active'
     )
     RETURNING id::text, carrier_org_id::text,
               (SELECT name FROM organizations WHERE id = $1::uuid),
               (SELECT verification_status FROM organizations WHERE id = $1::uuid),
               vehicle_id::text,
               (SELECT brand_model FROM vehicles WHERE id = $2::uuid),
               (SELECT plate_number FROM vehicles WHERE id = $2::uuid),
               (SELECT body_type FROM vehicles WHERE id = $2::uuid),
               coalesce((SELECT capacity_tons FROM vehicles WHERE id = $2::uuid), 20)::float8,
               coalesce((SELECT volume_m3 FROM vehicles WHERE id = $2::uuid), 86)::float8,
               location_city, desired_directions, available_from::text, backhaul_ready, status"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(input.carrier_org_id))
    |> pog.parameter(pog.text(input.vehicle_id))
    |> pog.parameter(pog.text(input.location_city))
    |> pog.parameter(pog.array(pog.text, input.desired_directions))
    |> pog.parameter(pog.text(input.available_from))
    |> pog.parameter(pog.bool(input.backhaul_ready))
    |> pog.returning(truck_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Не удалось опубликовать транспорт")
    Error(err) -> Error(format_pg_error(err))
  }
}

/// Real PostGIS geospatial query finding open cargos ordered by ST_Distance (km)
/// from the truck's city hub (used for Auto-Matching & Backhaul discovery).
pub fn find_cargos_with_distance(
  conn: pog.Connection,
  from_city: String,
) -> List(#(CargoSummary, Float)) {
  let sql =
    "WITH ref_pt AS (
       SELECT coalesce(
         (SELECT location FROM hubs WHERE name_ru = $1 LIMIT 1),
         ST_SetSRID(ST_MakePoint(76.8897, 43.2389), 4326)::geography
       ) AS loc
     )
     SELECT c.id::text, c.code, c.origin_city, c.destination_city, c.corridor,
            c.cargo_name, c.weight_tons::float8, c.body_type, coalesce(c.price_kzt, 0)::int8,
            c.payment_model, o.name, o.verification_status,
            (c.corridor IN ('RU-KZ', 'CN-KZ', 'UZ-KZ')) AS is_backhaul,
            round((ST_Distance(c.origin_point, ref_pt.loc) / 1000.0)::numeric, 1)::float8 AS dist_km
     FROM cargos c
     JOIN organizations o ON o.id = c.shipper_org_id
     CROSS JOIN ref_pt
     WHERE c.status = 'open'
     ORDER BY dist_km ASC
     LIMIT 50"

  let decoder = {
    use id <- decode.field(0, decode.string)
    use code <- decode.field(1, decode.string)
    use origin_city <- decode.field(2, decode.string)
    use destination_city <- decode.field(3, decode.string)
    use corridor <- decode.field(4, decode.string)
    use cargo_name <- decode.field(5, decode.string)
    use weight_tons <- decode.field(6, decode.float)
    use body_type <- decode.field(7, decode.string)
    use price_kzt <- decode.field(8, decode.int)
    use pay_s <- decode.field(9, decode.string)
    use shipper_name <- decode.field(10, decode.string)
    use ver_s <- decode.field(11, decode.string)
    use is_backhaul <- decode.field(12, decode.bool)
    use dist_km <- decode.field(13, decode.float)
    decode.success(#(
      CargoSummary(
        id:,
        code:,
        origin_city:,
        destination_city:,
        corridor:,
        cargo_name:,
        weight_tons:,
        body_type:,
        price_kzt:,
        payment_model: result.unwrap(
          settlement.from_string(pay_s),
          settlement.Safe,
        ),
        shipper_name:,
        shipper_verification: result.unwrap(
          verification.from_string(ver_s),
          verification.Unverified,
        ),
        is_backhaul:,
      ),
      dist_km,
    ))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(from_city))
    |> pog.returning(decoder)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub type NewBidInput {
  NewBidInput(
    cargo_id: String,
    carrier_org_id: String,
    vehicle_id: Option(String),
    driver_id: Option(String),
    offered_price_kzt: Int,
    estimated_days: Option(Int),
    comment: Option(String),
  )
}

pub fn list_bids_for_cargo(
  conn: pog.Connection,
  cargo_id: String,
) -> List(CargoBid) {
  let sql =
    "SELECT b.id::text, b.cargo_id::text, b.carrier_org_id::text, o.name, o.verification_status,
            coalesce(o.rating_avg, 0)::float8, b.vehicle_id::text, b.driver_id::text,
            b.offered_price_kzt::int8, b.estimated_days, b.comment, b.status, b.created_at::text
     FROM cargo_bids b
     JOIN organizations o ON o.id = b.carrier_org_id
     WHERE b.cargo_id = $1::uuid
     ORDER BY b.offered_price_kzt ASC, b.created_at ASC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(cargo_id))
    |> pog.returning(bid_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_bid(
  conn: pog.Connection,
  input: NewBidInput,
) -> Result(CargoBid, String) {
  let sql =
    "INSERT INTO cargo_bids (
       cargo_id, carrier_org_id, vehicle_id, driver_id,
       offered_price_kzt, estimated_days, comment, status
     )
     SELECT $1::uuid, $2::uuid, $3::text::uuid, $4::text::uuid, $5, $6, $7, 'pending'
     FROM cargos WHERE id = $1::uuid AND status = 'open'
     RETURNING id::text, cargo_id::text, carrier_org_id::text,
               (SELECT name FROM organizations WHERE id = $2::uuid),
               (SELECT verification_status FROM organizations WHERE id = $2::uuid),
               coalesce((SELECT rating_avg FROM organizations WHERE id = $2::uuid), 0)::float8,
               vehicle_id::text, driver_id::text, offered_price_kzt::int8,
               estimated_days, comment, status, created_at::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(input.cargo_id))
    |> pog.parameter(pog.text(input.carrier_org_id))
    |> pog.parameter(pog.nullable(pog.text, input.vehicle_id))
    |> pog.parameter(pog.nullable(pog.text, input.driver_id))
    |> pog.parameter(pog.int(input.offered_price_kzt))
    |> pog.parameter(pog.nullable(pog.int, input.estimated_days))
    |> pog.parameter(pog.nullable(pog.text, input.comment))
    |> pog.returning(bid_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    Ok(_) -> Error("Груз не найден или торги по нему уже закрыты")
    Error(err) -> Error(format_pg_error(err))
  }
}

/// Atomically accepts a carrier bid, rejects competing bids, closes cargo bidding,
/// creates the Unified Shipment Card, and writes an immutable audit log entry.
pub fn accept_bid(
  conn: pog.Connection,
  bid_id: String,
  actor_user_id: String,
  actor_org_id: String,
) -> Result(#(CargoBid, ShipmentSummary), String) {
  let tx_res =
    pog.transaction(conn, fn(tx) {
      let fetch_sql =
        "SELECT b.id::text, b.cargo_id::text, b.carrier_org_id::text, b.vehicle_id::text,
                b.driver_id::text, b.offered_price_kzt::int8, c.shipper_org_id::text,
                c.origin_city, c.destination_city, c.payment_model
         FROM cargo_bids b
         JOIN cargos c ON c.id = b.cargo_id
         WHERE b.id = $1::uuid AND b.status = 'pending' AND c.status = 'open'
         FOR UPDATE"

      let fetch_dec = {
        use bid_id_r <- decode.field(0, decode.string)
        use cargo_id <- decode.field(1, decode.string)
        use carrier_org_id <- decode.field(2, decode.string)
        use vehicle_id <- decode.field(3, decode.optional(decode.string))
        use driver_id <- decode.field(4, decode.optional(decode.string))
        use offered_price <- decode.field(5, decode.int)
        use shipper_org_id <- decode.field(6, decode.string)
        use origin_city <- decode.field(7, decode.string)
        use dest_city <- decode.field(8, decode.string)
        use pay_s <- decode.field(9, decode.string)
        decode.success(#(
          bid_id_r,
          cargo_id,
          carrier_org_id,
          vehicle_id,
          driver_id,
          offered_price,
          shipper_org_id,
          origin_city,
          dest_city,
          pay_s,
        ))
      }

      use fetched <- result.try(
        pog.query(fetch_sql)
        |> pog.parameter(pog.text(bid_id))
        |> pog.returning(fetch_dec)
        |> pog.execute(tx)
        |> result.map_error(format_pg_error),
      )

      use
        #(
          _bid_id_r,
          cargo_id,
          carrier_org_id,
          vehicle_id,
          driver_id,
          offered_price,
          shipper_org_id,
          origin_city,
          dest_city,
          pay_s,
        )
      <- result.try(case fetched.rows {
        [row, ..] -> Ok(row)
        [] -> Error("Ставка не найдена или торги уже завершены")
      })

      use _ <- result.try(case shipper_org_id == actor_org_id {
        True -> Ok(Nil)
        False -> Error("Принять ставку может только заказчик груза")
      })

      use bid_ret <- result.try(
        pog.query(
          "UPDATE cargo_bids SET status = 'accepted' WHERE id = $1::uuid
           RETURNING id::text, cargo_id::text, carrier_org_id::text,
                     (SELECT name FROM organizations WHERE id = carrier_org_id),
                     (SELECT verification_status FROM organizations WHERE id = carrier_org_id),
                     coalesce((SELECT rating_avg FROM organizations WHERE id = carrier_org_id), 0)::float8,
                     vehicle_id::text, driver_id::text, offered_price_kzt::int8,
                     estimated_days, comment, status, created_at::text",
        )
        |> pog.parameter(pog.text(bid_id))
        |> pog.returning(bid_row_decoder())
        |> pog.execute(tx)
        |> result.map_error(format_pg_error),
      )

      use accepted_bid <- result.try(case bid_ret.rows {
        [b, ..] -> Ok(b)
        [] -> Error("Не удалось обновить ставку")
      })

      let _ =
        pog.query(
          "UPDATE cargo_bids SET status = 'rejected' WHERE cargo_id = $1::uuid AND id <> $2::uuid AND status = 'pending'",
        )
        |> pog.parameter(pog.text(cargo_id))
        |> pog.parameter(pog.text(bid_id))
        |> pog.execute(tx)

      let _ =
        pog.query("UPDATE cargos SET status = 'awarded' WHERE id = $1::uuid")
        |> pog.parameter(pog.text(cargo_id))
        |> pog.execute(tx)

      let model = result.unwrap(settlement.from_string(pay_s), settlement.Safe)
      let breakdown = settlement.calculate(model, offered_price)
      let ship_code =
        "GRZ-2026-"
        <> string.uppercase(string.slice(security.random_id(""), 1, 5))

      use ship_ret <- result.try(
        pog.query(
          "INSERT INTO shipments (
             code, cargo_id, shipper_org_id, carrier_org_id, tractor_id, driver_id,
             stage, payment_model, agreed_price_kzt, platform_fee_kzt, carrier_payout_kzt
           ) VALUES ($1, $2::uuid, $3::uuid, $4::uuid, $5::text::uuid, $6::text::uuid, 'agreed', $7, $8, $9, $10)
           RETURNING id::text, code, $11::text, $12::text, stage, payment_model,
                     agreed_price_kzt::int8, platform_fee_kzt::int8, carrier_payout_kzt::int8,
                     gps_sharing_enabled",
        )
        |> pog.parameter(pog.text(ship_code))
        |> pog.parameter(pog.text(cargo_id))
        |> pog.parameter(pog.text(shipper_org_id))
        |> pog.parameter(pog.text(carrier_org_id))
        |> pog.parameter(pog.nullable(pog.text, vehicle_id))
        |> pog.parameter(pog.nullable(pog.text, driver_id))
        |> pog.parameter(pog.text(settlement.to_string(model)))
        |> pog.parameter(pog.int(breakdown.agreed_price_kzt))
        |> pog.parameter(pog.int(breakdown.platform_fee_kzt))
        |> pog.parameter(pog.int(breakdown.carrier_payout_kzt))
        |> pog.parameter(pog.text(origin_city))
        |> pog.parameter(pog.text(dest_city))
        |> pog.returning(shipment_row_decoder())
        |> pog.execute(tx)
        |> result.map_error(format_pg_error),
      )

      use created_ship <- result.try(case ship_ret.rows {
        [s, ..] -> Ok(s)
        [] -> Error("Не удалось создать карточку перевозки")
      })

      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_user_id, actor_label, event_type, payload)
           VALUES ($1::uuid, $2::uuid, 'Заказчик', 'bid_accepted', '{}'::jsonb)",
        )
        |> pog.parameter(pog.text(created_ship.id))
        |> pog.parameter(pog.text(actor_user_id))
        |> pog.execute(tx)

      Ok(#(accepted_bid, created_ship))
    })

  case tx_res {
    Ok(pair) -> Ok(pair)
    Error(pog.TransactionRolledBack(msg)) -> Error(msg)
    Error(pog.TransactionQueryError(err)) -> Error(format_pg_error(err))
  }
}

pub fn list_shipments_for_org(
  conn: pog.Connection,
  org_id: String,
) -> List(ShipmentSummary) {
  let sql =
    "SELECT s.id::text, s.code, coalesce(c.origin_city, 'Алматы'), coalesce(c.destination_city, 'Астана'),
            s.stage, s.payment_model, s.agreed_price_kzt::int8, s.platform_fee_kzt::int8,
            s.carrier_payout_kzt::int8, s.gps_sharing_enabled
     FROM shipments s
     LEFT JOIN cargos c ON c.id = s.cargo_id
     WHERE s.shipper_org_id = $1::uuid OR s.carrier_org_id = $1::uuid
     ORDER BY s.created_at DESC
     LIMIT 50"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(org_id))
    |> pog.returning(shipment_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn advance_shipment_stage(
  conn: pog.Connection,
  code: String,
  target: ShipmentStage,
  actor_user_id: String,
  actor_label: String,
) -> Result(#(ShipmentSummary, String, String), String) {
  let find_sql =
    "SELECT s.id::text, s.stage, coalesce(c.corridor, 'KZ'),
            s.shipper_org_id::text, s.carrier_org_id::text
     FROM shipments s
     LEFT JOIN cargos c ON c.id = s.cargo_id
     WHERE s.code = $1
     LIMIT 1"

  let find_dec = {
    use sid <- decode.field(0, decode.string)
    use stage_s <- decode.field(1, decode.string)
    use corridor <- decode.field(2, decode.string)
    use shipper_id <- decode.field(3, decode.string)
    use carrier_id <- decode.field(4, decode.string)
    decode.success(#(sid, stage_s, corridor, shipper_id, carrier_id))
  }

  case
    pog.query(find_sql)
    |> pog.parameter(pog.text(code))
    |> pog.returning(find_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(sid, stage_s, corridor, shipper_id, carrier_id), ..])) -> {
      let current =
        result.unwrap(shipment.stage_from_string(stage_s), shipment.Agreed)
      let is_intl = corridor != "KZ"
      case shipment.transition(current, target, is_intl) {
        Error(shipment.BorderStageNotApplicableForDomestic) ->
          Error(
            "Этап прохождения границы не применяется для внутренних рейсов по РК",
          )
        Error(shipment.InvalidStageTransition(_, _)) ->
          Error(
            "Недопустимый переход статуса с «"
            <> shipment.stage_to_string(current)
            <> "» на «"
            <> shipment.stage_to_string(target)
            <> "»",
          )
        Ok(valid_next) -> {
          let upd_sql =
            "UPDATE shipments s
             SET stage = $2, updated_at = now()
             WHERE s.id = $1::uuid
             RETURNING s.id::text, s.code,
                       coalesce((SELECT origin_city FROM cargos WHERE id = s.cargo_id), 'Алматы'),
                       coalesce((SELECT destination_city FROM cargos WHERE id = s.cargo_id), 'Астана'),
                       s.stage, s.payment_model, s.agreed_price_kzt::int8,
                       s.platform_fee_kzt::int8, s.carrier_payout_kzt::int8, s.gps_sharing_enabled"

          case
            pog.query(upd_sql)
            |> pog.parameter(pog.text(sid))
            |> pog.parameter(pog.text(shipment.stage_to_string(valid_next)))
            |> pog.returning(shipment_row_decoder())
            |> pog.execute(conn)
          {
            Ok(pog.Returned(_, [updated, ..])) -> {
              let _ =
                pog.query(
                  "INSERT INTO shipment_audit_log (shipment_id, actor_user_id, actor_label, event_type, payload)
                   VALUES ($1::uuid, $2::uuid, $3, 'stage_changed', '{}'::jsonb)",
                )
                |> pog.parameter(pog.text(sid))
                |> pog.parameter(pog.text(actor_user_id))
                |> pog.parameter(pog.text(actor_label))
                |> pog.execute(conn)
              Ok(#(updated, shipper_id, carrier_id))
            }
            Ok(_) -> Error("Не удалось обновить статус рейса")
            Error(err) -> Error(format_pg_error(err))
          }
        }
      }
    }
    Ok(_) -> Error("Рейс не найден")
    Error(err) -> Error(format_pg_error(err))
  }
}

/// Inserts a confirmed-deal review (only allowed once shipment is delivered/docs_closed/paid)
/// and updates target organization's `rating_avg` & `completed_trips` (Spec Section 16).
pub fn create_shipment_review(
  conn: pog.Connection,
  shipment_id: String,
  reviewer_org_id: String,
  score: Int,
  comment: Option(String),
) -> Result(ShipmentReview, String) {
  case score >= 1 && score <= 5 {
    False -> Error("Оценка должна быть от 1 до 5")
    True -> {
      let check_sql =
        "SELECT stage, shipper_org_id::text, carrier_org_id::text
         FROM shipments WHERE id = $1::uuid LIMIT 1"
      let check_dec = {
        use st <- decode.field(0, decode.string)
        use sh <- decode.field(1, decode.string)
        use cr <- decode.field(2, decode.string)
        decode.success(#(st, sh, cr))
      }

      case
        pog.query(check_sql)
        |> pog.parameter(pog.text(shipment_id))
        |> pog.returning(check_dec)
        |> pog.execute(conn)
      {
        Ok(pog.Returned(_, [#(st, sh, cr), ..])) -> {
          let confirmed =
            st == "delivered" || st == "docs_closed" || st == "paid"
          case confirmed {
            False ->
              Error(
                "Отзывы доступны только по подтверждённым сделкам (после доставки груза)",
              )
            True -> {
              let target_res = case
                reviewer_org_id == sh,
                reviewer_org_id == cr
              {
                True, _ -> Ok(cr)
                False, True -> Ok(sh)
                False, False ->
                  Error("Оставить отзыв могут только участники данного рейса")
              }
              case target_res {
                Error(msg) -> Error(msg)
                Ok(target_org_id) -> {
                  let ins_sql =
                    "INSERT INTO shipment_reviews (shipment_id, reviewer_org_id, target_org_id, score, comment)
                     VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5)
                     RETURNING id::text, shipment_id::text, reviewer_org_id::text, target_org_id::text,
                               score, comment, dispute_status, created_at::text"
                  case
                    pog.query(ins_sql)
                    |> pog.parameter(pog.text(shipment_id))
                    |> pog.parameter(pog.text(reviewer_org_id))
                    |> pog.parameter(pog.text(target_org_id))
                    |> pog.parameter(pog.int(score))
                    |> pog.parameter(pog.nullable(pog.text, comment))
                    |> pog.returning(review_row_decoder())
                    |> pog.execute(conn)
                  {
                    Ok(pog.Returned(_, [created, ..])) -> {
                      let _ =
                        pog.query(
                          "UPDATE organizations
                           SET rating_avg = coalesce((SELECT round(avg(score)::numeric, 2) FROM shipment_reviews WHERE target_org_id = $1::uuid), 0),
                               completed_trips = (SELECT count(*) FROM shipments WHERE (shipper_org_id = $1::uuid OR carrier_org_id = $1::uuid) AND stage IN ('delivered','docs_closed','paid'))
                           WHERE id = $1::uuid",
                        )
                        |> pog.parameter(pog.text(target_org_id))
                        |> pog.execute(conn)
                      Ok(created)
                    }
                    Ok(_) -> Error("Не удалось сохранить отзыв")
                    Error(err) -> Error(format_pg_error(err))
                  }
                }
              }
            }
          }
        }
        Ok(_) -> Error("Рейс не найден")
        Error(err) -> Error(format_pg_error(err))
      }
    }
  }
}

pub fn update_shipment_gps(
  conn: pog.Connection,
  code: String,
  enabled: Bool,
) -> Result(ShipmentSummary, String) {
  let sql =
    "UPDATE shipments s
     SET gps_sharing_enabled = $2,
         last_gps_at = CASE WHEN $2 THEN now() ELSE last_gps_at END,
         updated_at = now()
     WHERE s.code = $1
     RETURNING s.id::text, s.code,
               coalesce((SELECT origin_city FROM cargos WHERE id = s.cargo_id), 'Алматы'),
               coalesce((SELECT destination_city FROM cargos WHERE id = s.cargo_id), 'Астана'),
               s.stage, s.payment_model, s.agreed_price_kzt::int8,
               s.platform_fee_kzt::int8, s.carrier_payout_kzt::int8, s.gps_sharing_enabled"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(code))
    |> pog.parameter(pog.bool(enabled))
    |> pog.returning(shipment_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [updated, ..])) -> Ok(updated)
    Ok(_) -> Error("Рейс не найден")
    Error(err) -> Error(format_pg_error(err))
  }
}

pub fn ping(conn: pog.Connection) -> Bool {
  case
    pog.query("SELECT 1")
    |> pog.returning(decode.at([0], decode.int))
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [1, ..])) -> True
    _ -> False
  }
}

pub fn list_reviews_for_shipment(
  conn: pog.Connection,
  shipment_id: String,
) -> List(ShipmentReview) {
  let sql =
    "SELECT id::text, shipment_id::text, reviewer_org_id::text, target_org_id::text,
            score, comment, dispute_status, created_at::text
     FROM shipment_reviews
     WHERE shipment_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(shipment_id))
    |> pog.returning(review_row_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

fn bid_row_decoder() -> decode.Decoder(CargoBid) {
  use id <- decode.field(0, decode.string)
  use cargo_id <- decode.field(1, decode.string)
  use carrier_org_id <- decode.field(2, decode.string)
  use carrier_name <- decode.field(3, decode.string)
  use ver_s <- decode.field(4, decode.string)
  use carrier_rating <- decode.field(5, decode.float)
  use vehicle_id <- decode.field(6, decode.optional(decode.string))
  use driver_id <- decode.field(7, decode.optional(decode.string))
  use offered_price_kzt <- decode.field(8, decode.int)
  use estimated_days <- decode.field(9, decode.optional(decode.int))
  use comment <- decode.field(10, decode.optional(decode.string))
  use status <- decode.field(11, decode.string)
  use created_at <- decode.field(12, decode.string)
  decode.success(CargoBid(
    id:,
    cargo_id:,
    carrier_org_id:,
    carrier_name:,
    carrier_verification: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
    carrier_rating:,
    vehicle_id:,
    driver_id:,
    offered_price_kzt:,
    estimated_days:,
    comment:,
    status:,
    created_at:,
  ))
}

fn shipment_row_decoder() -> decode.Decoder(ShipmentSummary) {
  use id <- decode.field(0, decode.string)
  use code <- decode.field(1, decode.string)
  use origin_city <- decode.field(2, decode.string)
  use destination_city <- decode.field(3, decode.string)
  use stage_s <- decode.field(4, decode.string)
  use pay_s <- decode.field(5, decode.string)
  use agreed_price_kzt <- decode.field(6, decode.int)
  use platform_fee_kzt <- decode.field(7, decode.int)
  use carrier_payout_kzt <- decode.field(8, decode.int)
  use gps_sharing_enabled <- decode.field(9, decode.bool)
  decode.success(ShipmentSummary(
    id:,
    code:,
    origin_city:,
    destination_city:,
    stage: result.unwrap(shipment.stage_from_string(stage_s), shipment.Agreed),
    payment_model: result.unwrap(settlement.from_string(pay_s), settlement.Safe),
    agreed_price_kzt:,
    platform_fee_kzt:,
    carrier_payout_kzt:,
    gps_sharing_enabled:,
  ))
}

fn review_row_decoder() -> decode.Decoder(ShipmentReview) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use reviewer_org_id <- decode.field(2, decode.string)
  use target_org_id <- decode.field(3, decode.string)
  use score <- decode.field(4, decode.int)
  use comment <- decode.field(5, decode.optional(decode.string))
  use dispute_status <- decode.field(6, decode.string)
  use created_at <- decode.field(7, decode.string)
  decode.success(ShipmentReview(
    id:,
    shipment_id:,
    reviewer_org_id:,
    target_org_id:,
    score:,
    comment:,
    dispute_status:,
    created_at:,
  ))
}

fn org_row_decoder() -> decode.Decoder(Organization) {
  use id <- decode.field(0, decode.string)
  use lf_s <- decode.field(1, decode.string)
  use bin_iin <- decode.field(2, decode.string)
  use name <- decode.field(3, decode.string)
  use role_s <- decode.field(4, decode.string)
  use ver_s <- decode.field(5, decode.string)
  use verification_note <- decode.field(6, decode.optional(decode.string))
  decode.success(Organization(
    id:,
    legal_form: result.unwrap(
      organization.legal_form_from_string(lf_s),
      organization.Too,
    ),
    bin_iin:,
    name:,
    role_type: result.unwrap(
      organization.role_from_string(role_s),
      organization.DirectShipper,
    ),
    verification_status: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
    verification_note:,
  ))
}

fn user_row_decoder() -> decode.Decoder(UserProfile) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use full_name <- decode.field(2, decode.string)
  use phone <- decode.field(3, decode.string)
  use email <- decode.field(4, decode.optional(decode.string))
  use user_role <- decode.field(5, decode.string)
  decode.success(UserProfile(
    id:,
    organization_id:,
    full_name:,
    phone:,
    email:,
    user_role:,
  ))
}

fn vehicle_row_decoder() -> decode.Decoder(Vehicle) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use vehicle_kind <- decode.field(2, decode.string)
  use brand_model <- decode.field(3, decode.string)
  use plate_number <- decode.field(4, decode.string)
  use body_type <- decode.field(5, decode.string)
  use capacity_tons <- decode.field(6, decode.float)
  use volume_m3 <- decode.field(7, decode.float)
  use ownership_basis <- decode.field(8, decode.string)
  use owner_name <- decode.field(9, decode.string)
  use intl_permits <- decode.field(10, decode.list(decode.string))
  use current_status <- decode.field(11, decode.string)
  use ver_s <- decode.field(12, decode.string)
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
    verification_status: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
  ))
}

fn driver_row_decoder() -> decode.Decoder(Driver) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use full_name <- decode.field(2, decode.string)
  use iin <- decode.field(3, decode.string)
  use phone <- decode.field(4, decode.string)
  use license_number <- decode.field(5, decode.string)
  use license_categories <- decode.field(6, decode.list(decode.string))
  use license_expires_at <- decode.field(7, decode.string)
  use passport_expires_at <- decode.field(8, decode.optional(decode.string))
  use ver_s <- decode.field(9, decode.string)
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
    verification_status: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
  ))
}

fn calendar_row_decoder() -> decode.Decoder(CalendarEntry) {
  use id <- decode.field(0, decode.string)
  use vehicle_id <- decode.field(1, decode.string)
  use status <- decode.field(2, decode.string)
  use starts_at <- decode.field(3, decode.string)
  use ends_at <- decode.field(4, decode.string)
  use note <- decode.field(5, decode.optional(decode.string))
  decode.success(CalendarEntry(
    id:,
    vehicle_id:,
    status:,
    starts_at:,
    ends_at:,
    note:,
  ))
}

fn document_row_decoder() -> decode.Decoder(DocumentRecord) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use category <- decode.field(2, decode.string)
  use doc_type <- decode.field(3, decode.string)
  use title <- decode.field(4, decode.string)
  use s3_bucket <- decode.field(5, decode.string)
  use s3_key <- decode.field(6, decode.string)
  use mime_type <- decode.field(7, decode.string)
  use eds_signed <- decode.field(8, decode.bool)
  use expires_at <- decode.field(9, decode.optional(decode.string))
  use retention_until <- decode.field(10, decode.string)
  use legal_hold <- decode.field(11, decode.bool)
  decode.success(DocumentRecord(
    id:,
    organization_id:,
    category:,
    doc_type:,
    title:,
    s3_bucket:,
    s3_key:,
    mime_type:,
    eds_signed:,
    expires_at:,
    retention_until:,
    legal_hold:,
  ))
}

fn cargo_row_decoder() -> decode.Decoder(CargoSummary) {
  use id <- decode.field(0, decode.string)
  use code <- decode.field(1, decode.string)
  use origin_city <- decode.field(2, decode.string)
  use destination_city <- decode.field(3, decode.string)
  use corridor <- decode.field(4, decode.string)
  use cargo_name <- decode.field(5, decode.string)
  use weight_tons <- decode.field(6, decode.float)
  use body_type <- decode.field(7, decode.string)
  use price_kzt <- decode.field(8, decode.int)
  use pay_s <- decode.field(9, decode.string)
  use shipper_name <- decode.field(10, decode.string)
  use ver_s <- decode.field(11, decode.string)
  use is_backhaul <- decode.field(12, decode.bool)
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
    payment_model: result.unwrap(settlement.from_string(pay_s), settlement.Safe),
    shipper_name:,
    shipper_verification: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
    is_backhaul:,
  ))
}

fn truck_row_decoder() -> decode.Decoder(TruckAvailability) {
  use id <- decode.field(0, decode.string)
  use carrier_org_id <- decode.field(1, decode.string)
  use carrier_name <- decode.field(2, decode.string)
  use ver_s <- decode.field(3, decode.string)
  use vehicle_id <- decode.field(4, decode.string)
  use vehicle_label <- decode.field(5, decode.string)
  use plate_number <- decode.field(6, decode.string)
  use body_type <- decode.field(7, decode.string)
  use capacity_tons <- decode.field(8, decode.float)
  use volume_m3 <- decode.field(9, decode.float)
  use location_city <- decode.field(10, decode.string)
  use desired_directions <- decode.field(11, decode.list(decode.string))
  use available_from <- decode.field(12, decode.string)
  use backhaul_ready <- decode.field(13, decode.bool)
  use status <- decode.field(14, decode.string)
  decode.success(TruckAvailability(
    id:,
    carrier_org_id:,
    carrier_name:,
    carrier_verification: result.unwrap(
      verification.from_string(ver_s),
      verification.Unverified,
    ),
    vehicle_id:,
    vehicle_label:,
    plate_number:,
    body_type:,
    capacity_tons:,
    volume_m3:,
    location_city:,
    desired_directions:,
    available_from:,
    backhaul_ready:,
    status:,
  ))
}

fn format_pg_error(err: pog.QueryError) -> String {
  case err {
    pog.ConstraintViolated(constraint:, ..) -> {
      case string.contains(constraint, "bin_iin") {
        True -> "Организация с таким БИН/ИИН уже зарегистрирована"
        False ->
          case string.contains(constraint, "phone") {
            True -> "Пользователь с таким телефоном уже зарегистрирован"
            False -> "Нарушение ограничения БД: " <> constraint
          }
      }
    }
    pog.PostgresqlError(message:, ..) -> "Ошибка PostgreSQL: " <> message
    pog.UnexpectedResultType(_) -> "Ошибка декодирования результата PostgreSQL"
    pog.QueryTimeout -> "Таймаут запроса к PostgreSQL"
    pog.ConnectionUnavailable -> "База данных PostgreSQL недоступна"
    pog.UnexpectedArgumentCount(_, _) -> "Неверное количество параметров SQL"
    pog.UnexpectedArgumentType(expected:, got:) ->
      "Неверный тип параметра SQL: " <> expected <> " vs " <> got
  }
}

/// Ensures demo rows exist in memory list fallback when PG returns empty.
pub fn non_empty_or(rows: List(a), fallback: List(a)) -> List(a) {
  case list.is_empty(rows) {
    True -> fallback
    False -> rows
  }
}
