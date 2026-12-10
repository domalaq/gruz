//// Organizations, transparent participant roles, users, and Kazakhstan BIN/IIN validation
//// (Spec Sections 2.4 & 3.1).

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option}
import gleam/string
import gruz/domain/verification.{type VerificationStatus}

pub type LegalForm {
  Too
  Ip
  Ao
  Individual
}

pub type OrganizationRole {
  DirectShipper
  VehicleOwner
  TransportCompany
  FreightForwarder
  LogisticsIntermediary
  ShipperRepresentative
  CustomsBroker
  InsuranceCompany
}

pub type Organization {
  Organization(
    id: String,
    legal_form: LegalForm,
    bin_iin: String,
    name: String,
    role_type: OrganizationRole,
    verification_status: VerificationStatus,
    verification_note: Option(String),
  )
}

pub type UserProfile {
  UserProfile(
    id: String,
    organization_id: String,
    full_name: String,
    phone: String,
    email: Option(String),
    user_role: String,
  )
}

pub type AuthSession {
  AuthSession(
    token: String,
    refresh_token: String,
    session_id: String,
    user: UserProfile,
    organization: Organization,
  )
}

pub type UserSessionInfo {
  UserSessionInfo(
    id: String,
    device_label: String,
    created_at: String,
    last_used_at: String,
    revoked: Bool,
  )
}

pub fn legal_form_to_string(lf: LegalForm) -> String {
  case lf {
    Too -> "TOO"
    Ip -> "IP"
    Ao -> "AO"
    Individual -> "INDIVIDUAL"
  }
}

pub fn legal_form_from_string(raw: String) -> Result(LegalForm, Nil) {
  case raw {
    "TOO" -> Ok(Too)
    "IP" -> Ok(Ip)
    "AO" -> Ok(Ao)
    "INDIVIDUAL" -> Ok(Individual)
    _ -> Error(Nil)
  }
}

pub fn legal_form_decoder() -> decode.Decoder(LegalForm) {
  use raw <- decode.then(decode.string)
  case legal_form_from_string(raw) {
    Ok(lf) -> decode.success(lf)
    Error(Nil) -> decode.failure(Too, "LegalForm")
  }
}

pub fn role_to_string(role: OrganizationRole) -> String {
  case role {
    DirectShipper -> "direct_shipper"
    VehicleOwner -> "vehicle_owner"
    TransportCompany -> "transport_company"
    FreightForwarder -> "freight_forwarder"
    LogisticsIntermediary -> "logistics_intermediary"
    ShipperRepresentative -> "shipper_representative"
    CustomsBroker -> "customs_broker"
    InsuranceCompany -> "insurance_company"
  }
}

pub fn role_from_string(raw: String) -> Result(OrganizationRole, Nil) {
  case raw {
    "direct_shipper" -> Ok(DirectShipper)
    "vehicle_owner" -> Ok(VehicleOwner)
    "transport_company" -> Ok(TransportCompany)
    "freight_forwarder" -> Ok(FreightForwarder)
    "logistics_intermediary" -> Ok(LogisticsIntermediary)
    "shipper_representative" -> Ok(ShipperRepresentative)
    "customs_broker" -> Ok(CustomsBroker)
    "insurance_company" -> Ok(InsuranceCompany)
    _ -> Error(Nil)
  }
}

pub fn role_decoder() -> decode.Decoder(OrganizationRole) {
  use raw <- decode.then(decode.string)
  case role_from_string(raw) {
    Ok(r) -> decode.success(r)
    Error(Nil) -> decode.failure(DirectShipper, "OrganizationRole")
  }
}

/// Validates a 12-digit Kazakhstan BIN or IIN using the official modulo-11 checksum algorithm.
pub fn validate_bin_iin(raw: String) -> Result(String, String) {
  let clean = string.trim(raw)
  case string.length(clean) == 12 {
    False -> Error("БИН/ИИН должен содержать ровно 12 цифр")
    True -> {
      let digits_result =
        clean
        |> string.to_graphemes
        |> list.try_map(int.parse)
      case digits_result {
        Error(_) -> Error("БИН/ИИН может содержать только цифры")
        Ok(digits) -> {
          case check_kz_checksum(digits) {
            True -> Ok(clean)
            False -> Error("Неверная контрольная цифра БИН/ИИН")
          }
        }
      }
    }
  }
}

fn check_kz_checksum(digits: List(Int)) -> Bool {
  case list.reverse(digits) {
    [check_digit, ..rest_rev] -> {
      let first_11 = list.reverse(rest_rev)
      let w1 = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
      let r1 = weighted_sum(first_11, w1) % 11
      case r1 < 10 {
        True -> r1 == check_digit
        False -> {
          let w2 = [3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2]
          let r2 = weighted_sum(first_11, w2) % 11
          r2 < 10 && r2 == check_digit
        }
      }
    }
    _ -> False
  }
}

fn weighted_sum(digits: List(Int), weights: List(Int)) -> Int {
  list.zip(digits, weights)
  |> list.fold(0, fn(acc, pair) { acc + pair.0 * pair.1 })
}

pub fn organization_encoder(org: Organization) -> json.Json {
  json.object([
    #("id", json.string(org.id)),
    #("legal_form", json.string(legal_form_to_string(org.legal_form))),
    #("bin_iin", json.string(org.bin_iin)),
    #("name", json.string(org.name)),
    #("role_type", json.string(role_to_string(org.role_type))),
    #(
      "verification_status",
      json.string(verification.to_string(org.verification_status)),
    ),
    #("verification_note", json.nullable(org.verification_note, json.string)),
  ])
}

pub fn organization_decoder() -> decode.Decoder(Organization) {
  use id <- decode.field("id", decode.string)
  use legal_form <- decode.field("legal_form", legal_form_decoder())
  use bin_iin <- decode.field("bin_iin", decode.string)
  use name <- decode.field("name", decode.string)
  use role_type <- decode.field("role_type", role_decoder())
  use verification_status <- decode.field(
    "verification_status",
    verification.decoder(),
  )
  use verification_note <- decode.field(
    "verification_note",
    decode.optional(decode.string),
  )
  decode.success(Organization(
    id:,
    legal_form:,
    bin_iin:,
    name:,
    role_type:,
    verification_status:,
    verification_note:,
  ))
}

pub fn user_profile_encoder(user: UserProfile) -> json.Json {
  json.object([
    #("id", json.string(user.id)),
    #("organization_id", json.string(user.organization_id)),
    #("full_name", json.string(user.full_name)),
    #("phone", json.string(user.phone)),
    #("email", json.nullable(user.email, json.string)),
    #("user_role", json.string(user.user_role)),
  ])
}

pub fn user_profile_decoder() -> decode.Decoder(UserProfile) {
  use id <- decode.field("id", decode.string)
  use organization_id <- decode.field("organization_id", decode.string)
  use full_name <- decode.field("full_name", decode.string)
  use phone <- decode.field("phone", decode.string)
  use email <- decode.field("email", decode.optional(decode.string))
  use user_role <- decode.field("user_role", decode.string)
  decode.success(UserProfile(
    id:,
    organization_id:,
    full_name:,
    phone:,
    email:,
    user_role:,
  ))
}

pub fn auth_session_encoder(session: AuthSession) -> json.Json {
  json.object([
    #("token", json.string(session.token)),
    #("refresh_token", json.string(session.refresh_token)),
    #("session_id", json.string(session.session_id)),
    #("user", user_profile_encoder(session.user)),
    #("organization", organization_encoder(session.organization)),
  ])
}

pub fn auth_session_decoder() -> decode.Decoder(AuthSession) {
  use token <- decode.field("token", decode.string)
  use refresh_token <- decode.field("refresh_token", decode.string)
  use session_id <- decode.field("session_id", decode.string)
  use user <- decode.field("user", user_profile_decoder())
  use organization <- decode.field("organization", organization_decoder())
  decode.success(AuthSession(
    token:,
    refresh_token:,
    session_id:,
    user:,
    organization:,
  ))
}

pub fn user_session_info_encoder(info: UserSessionInfo) -> json.Json {
  json.object([
    #("id", json.string(info.id)),
    #("device_label", json.string(info.device_label)),
    #("created_at", json.string(info.created_at)),
    #("last_used_at", json.string(info.last_used_at)),
    #("revoked", json.bool(info.revoked)),
  ])
}

pub fn user_session_info_decoder() -> decode.Decoder(UserSessionInfo) {
  use id <- decode.field("id", decode.string)
  use device_label <- decode.field("device_label", decode.string)
  use created_at <- decode.field("created_at", decode.string)
  use last_used_at <- decode.field("last_used_at", decode.string)
  use revoked <- decode.field("revoked", decode.bool)
  decode.success(UserSessionInfo(
    id:,
    device_label:,
    created_at:,
    last_used_at:,
    revoked:,
  ))
}
