//// HTTP API router & SSR corridor pages for ГРУЗ.КОМ (Sprint 0 + Sprint 1 + Sprint 2).

import gleam/dynamic/decode
import gleam/float
import gleam/http
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gruz/adapters/ai_dispatcher
import gruz/adapters/otp_sender
import gruz/adapters/ps_s3
import gruz/auth/security.{type TokenClaims, TokenClaims}
import gruz/config.{type AppConfig}
import gruz/db/pg_repo.{NewBidInput, NewCargoInput, NewTruckInput}
import gruz/db/stage2_pg_repo.{NewCrmLeadInput}
import gruz/db/store.{type Store, RegisterInput}
import gruz/domain/bidding.{PlatformNotification}
import gruz/domain/document.{DocumentRecord}
import gruz/domain/exchange.{CalendarEntry}
import gruz/domain/fleet.{Driver, Vehicle}
import gruz/domain/matching.{MatchCriteria}
import gruz/domain/organization.{AuthSession}
import gruz/domain/settlement
import gruz/domain/shipment.{ShipmentSummary}
import gruz/domain/stage2
import gruz/domain/stage3
import gruz/domain/stage4
import gruz/domain/verification
import gruz/web/seo
import gruz/web/ws_hub.{type WsHub}
import wisp.{type Request, type Response}

pub type Context {
  Context(config: AppConfig, store: Store, hub: WsHub)
}

pub fn handle_request(req: Request, ctx: Context) -> Response {
  use <- wisp.log_request(req)
  use <- wisp.rescue_crashes

  let response = case req.method, wisp.path_segments(req) {
    http.Options, _ -> wisp.no_content()
    http.Get, ["health"] -> health_handler()
    http.Get, ["health", "ready"] -> ready_handler(ctx)
    http.Get, ["sitemap.xml"] -> sitemap_handler(ctx)
    http.Get, ["robots.txt"] -> robots_handler(ctx)

    // Auth, OTP & Revocable Sessions (Spec Section 3.1 & 25.1)
    http.Post, ["api", "v1", "auth", "otp", "request"] ->
      otp_request_handler(req, ctx)
    http.Post, ["api", "v1", "auth", "otp", "verify"] ->
      otp_verify_handler(req, ctx)
    http.Post, ["api", "v1", "auth", "refresh"] -> refresh_handler(req, ctx)
    http.Get, ["api", "v1", "auth", "sessions"] ->
      list_sessions_handler(req, ctx)
    http.Post, ["api", "v1", "auth", "sessions", session_id, "revoke"] ->
      revoke_session_handler(req, ctx, session_id)
    http.Post, ["api", "v1", "auth", "logout"] -> logout_handler(req, ctx)
    http.Post, ["api", "v1", "auth", "register"] -> register_handler(req, ctx)
    http.Post, ["api", "v1", "auth", "login"] -> login_handler(req, ctx)
    http.Get, ["api", "v1", "auth", "me"] -> me_handler(req, ctx)

    // Fleet Vehicles, Drivers & Calendar (Sprint 1 & 2)
    http.Get, ["api", "v1", "fleet", "vehicles"] ->
      list_vehicles_handler(req, ctx)
    http.Post, ["api", "v1", "fleet", "vehicles"] ->
      add_vehicle_handler(req, ctx)
    http.Get, ["api", "v1", "fleet", "drivers"] ->
      list_drivers_handler(req, ctx)
    http.Post, ["api", "v1", "fleet", "drivers"] -> add_driver_handler(req, ctx)
    http.Post, ["api", "v1", "fleet", "drivers", driver_id, "invite"] ->
      invite_driver_handler(req, ctx, driver_id)
    http.Get, ["api", "v1", "fleet", "calendar"] ->
      list_calendar_handler(req, ctx)
    http.Post, ["api", "v1", "fleet", "calendar"] ->
      add_calendar_handler(req, ctx)

    // PS Cloud S3 Documents & 5-year Archive (Sprint 1)
    http.Get, ["api", "v1", "documents"] -> list_documents_handler(req, ctx)
    http.Post, ["api", "v1", "documents", "upload-url"] ->
      request_upload_handler(req, ctx)

    // Admin Verification Moderation (Sprint 1)
    http.Post, ["api", "v1", "admin", "verifications", org_id] ->
      moderate_org_handler(req, ctx, org_id)

    // Freight & Free Fleet Exchange + PostGIS Matching (Sprint 2)
    http.Get, ["api", "v1", "cargos"] -> list_cargos_handler(req, ctx)
    http.Post, ["api", "v1", "cargos"] -> add_cargo_handler(req, ctx)
    http.Get, ["api", "v1", "trucks"] -> list_trucks_handler(req, ctx)
    http.Post, ["api", "v1", "trucks"] -> add_truck_handler(req, ctx)
    http.Get, ["api", "v1", "matching", "backhaul"] ->
      match_backhaul_handler(req, ctx)

    // Bidding, Shipments, Confirmed-Deal Ratings & Notifications (Sprint 3)
    http.Get, ["api", "v1", "cargos", cargo_id, "bids"] ->
      list_bids_handler(req, ctx, cargo_id)
    http.Post, ["api", "v1", "cargos", cargo_id, "bids"] ->
      place_bid_handler(req, ctx, cargo_id)
    http.Post, ["api", "v1", "bids", bid_id, "accept"] ->
      accept_bid_handler(req, ctx, bid_id)
    http.Get, ["api", "v1", "shipments"] -> list_shipments_handler(req, ctx)
    http.Get, ["api", "v1", "shipments", code] -> get_shipment_handler(code)
    http.Get, ["api", "v1", "shipments", code, "card"] ->
      get_unified_card_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "chat"] ->
      add_chat_message_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "documents", "generate"] ->
      generate_doc_handler(req, ctx, code)
    http.Get, ["api", "v1", "shipments", code, "documents", "export"] ->
      export_shipment_docs_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "stage"] ->
      advance_stage_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "gps"] ->
      update_gps_handler(req, ctx, code)
    http.Get, ["api", "v1", "shipments", shipment_id, "reviews"] ->
      list_reviews_handler(req, ctx, shipment_id)
    http.Post, ["api", "v1", "shipments", shipment_id, "reviews"] ->
      create_review_handler(req, ctx, shipment_id)
    http.Get, ["api", "v1", "notifications"] ->
      list_notifications_handler(req, ctx)

    // Stage 2: EDS Signing, Legal Hold, 5-Year Archive Search & Sales CRM
    http.Post, ["api", "v1", "documents", doc_id, "sign-eds"] ->
      sign_eds_handler(req, ctx, doc_id)
    http.Post, ["api", "v1", "documents", doc_id, "legal-hold"] ->
      legal_hold_handler(req, ctx, doc_id)
    http.Get, ["api", "v1", "archive", "search"] ->
      archive_search_handler(req, ctx)
    http.Get, ["api", "v1", "crm", "leads"] -> list_crm_leads_handler(req, ctx)
    http.Post, ["api", "v1", "crm", "leads"] -> add_crm_lead_handler(req, ctx)
    http.Post, ["api", "v1", "crm", "leads", lead_id, "stage"] ->
      update_crm_stage_handler(req, ctx, lead_id)
    http.Get, ["api", "v1", "crm", "leads", lead_id, "activities"] ->
      list_crm_activities_handler(req, ctx, lead_id)
    http.Post, ["api", "v1", "crm", "leads", lead_id, "activities"] ->
      add_crm_activity_handler(req, ctx, lead_id)

    // SEO SSR Corridor Pages (Spec 23.4)
    http.Get, ["routes"] -> seo_corridor_page("kz", ctx)
    http.Get, ["api", "v1", "shipments", code, "logistics"] ->
      get_shipment_logistics_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "border"] ->
      create_border_booking_handler(req, ctx, code)
    http.Post, ["api", "v1", "border", booking_id, "ticket"] ->
      confirm_border_ticket_handler(req, ctx, booking_id)
    http.Get, ["api", "v1", "brokers"] -> list_brokers_handler(req, ctx)
    http.Post, ["api", "v1", "shipments", code, "broker-requests"] ->
      create_broker_request_handler(req, ctx, code)
    http.Get, ["api", "v1", "permits"] -> list_permits_handler(req, ctx)
    http.Post, ["api", "v1", "permits"] -> create_permit_handler(req, ctx)
    http.Post, ["api", "v1", "shipments", code, "insurance", "quote"] ->
      create_insurance_quote_handler(req, ctx, code)
    http.Post, ["api", "v1", "insurance", policy_id, "activate"] ->
      activate_insurance_policy_handler(req, ctx, policy_id)
    http.Post, ["api", "v1", "shipments", code, "gps", "sharing"] ->
      toggle_gps_sharing_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "gps", "ping"] ->
      record_gps_ping_handler(req, ctx, code)
    http.Post, ["api", "v1", "shipments", code, "safe"] ->
      transition_safe_escrow_handler(req, ctx, code)
    http.Post, ["api", "v1", "ai", "parse-order"] ->
      ai_parse_order_handler(req, ctx)
    http.Post, ["api", "v1", "ai", "price-estimate"] ->
      ai_price_estimate_handler(req, ctx)
    http.Post, ["api", "v1", "ai", "documents", "check"] ->
      ai_doc_check_handler(req, ctx)
    http.Post, ["api", "v1", "ai", "assistant"] ->
      ai_assistant_handler(req, ctx)
    http.Get, ["api", "v1", "warehouses", "slots"] ->
      list_warehouse_slots_handler(req, ctx)
    http.Post, ["api", "v1", "warehouses", "slots"] ->
      create_warehouse_slot_handler(req, ctx)
    http.Get, ["api", "v1", "roadside-services"] ->
      list_roadside_services_handler(req, ctx)
    http.Post, ["api", "v1", "roadside-services"] ->
      create_roadside_service_handler(req, ctx)
    http.Get, ["api", "v1", "analytics", "corporate"] ->
      corporate_analytics_handler(req, ctx)

    http.Get, ["routes", corridor] -> seo_corridor_page(corridor, ctx)

    _, _ -> wisp.not_found()
  }

  response
  |> wisp.set_header("access-control-allow-origin", ctx.config.cors_origin)
  |> wisp.set_header(
    "access-control-allow-methods",
    "GET, POST, PUT, PATCH, DELETE, OPTIONS",
  )
  |> wisp.set_header(
    "access-control-allow-headers",
    "content-type, authorization",
  )
}

fn error_json(status: Int, message: String) -> Response {
  json.object([#("error", json.string(message))])
  |> json.to_string
  |> wisp.json_response(status)
}

fn require_auth(
  req: Request,
  ctx: Context,
  next: fn(TokenClaims) -> Response,
) -> Response {
  let auth_header =
    req.headers
    |> list.find(fn(h) { string.lowercase(h.0) == "authorization" })

  case auth_header {
    Ok(#(_, "Bearer " <> token)) ->
      case security.verify_token(token, ctx.config.secret_key_base) {
        Ok(claims) ->
          case store.is_session_active(ctx.store, claims.session_id) {
            True -> next(claims)
            False ->
              error_json(401, "Сессия отозвана или истекла. Войдите снова")
          }
        Error(Nil) -> error_json(401, "Недействительный токен авторизации")
      }
    _ -> error_json(401, "Требуется авторизация (Bearer token)")
  }
}

fn issue_session_response(
  ctx: Context,
  user: organization.UserProfile,
  org: organization.Organization,
  device_label: String,
  status: Int,
) -> Response {
  let refresh_token = security.generate_refresh_token()
  let refresh_hash = security.sha256_hex(refresh_token)
  case store.create_session(ctx.store, user.id, refresh_hash, device_label) {
    Error(msg) -> error_json(500, msg)
    Ok(session_id) -> {
      let token =
        security.sign_token(
          TokenClaims(
            user_id: user.id,
            org_id: org.id,
            user_role: user.user_role,
            session_id:,
          ),
          ctx.config.secret_key_base,
        )
      AuthSession(token:, refresh_token:, session_id:, user:, organization: org)
      |> organization.auth_session_encoder
      |> json.to_string
      |> wisp.json_response(status)
    }
  }
}

fn otp_request_handler(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let decoder = {
    use target <- decode.field("target", decode.string)
    use channel <- decode.optional_field("channel", "sms", decode.string)
    use purpose <- decode.optional_field("purpose", "login", decode.string)
    decode.success(#(target, channel, purpose))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите номер телефона или email")
    Ok(#(raw_target, channel, purpose)) -> {
      let normalized = case channel {
        "email" -> Ok(string.lowercase(string.trim(raw_target)))
        _ -> security.normalize_kz_phone(raw_target)
      }
      case normalized {
        Error(msg) -> error_json(422, msg)
        Ok(target) -> {
          let code = security.generate_otp_code()
          let code_hash =
            security.hash_otp(target, purpose, code, ctx.config.secret_key_base)
          case
            store.create_otp(ctx.store, target, channel, purpose, code_hash)
          {
            Error(msg) -> error_json(500, msg)
            Ok(challenge_id) ->
              case
                otp_sender.send_otp(
                  ctx.config.otp_provider,
                  ctx.config.app_env,
                  channel,
                  target,
                  purpose,
                  code,
                )
              {
                Error(msg) -> error_json(502, msg)
                Ok(receipt) ->
                  json.object([
                    #("challenge_id", json.string(challenge_id)),
                    #("target", json.string(receipt.target)),
                    #("channel", json.string(receipt.channel)),
                    #("provider", json.string(receipt.provider)),
                    #("expires_in_seconds", json.int(300)),
                    #("dev_code", json.nullable(receipt.dev_code, json.string)),
                  ])
                  |> json.to_string
                  |> wisp.json_response(200)
              }
          }
        }
      }
    }
  }
}

fn otp_verify_handler(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let decoder = {
    use target <- decode.field("target", decode.string)
    use code <- decode.field("code", decode.string)
    use purpose <- decode.optional_field("purpose", "login", decode.string)
    use device_label <- decode.optional_field(
      "device_label",
      "Web Browser",
      decode.string,
    )
    decode.success(#(target, code, purpose, device_label))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите номер телефона и 6-значный код")
    Ok(#(raw_target, raw_code, purpose, device_label)) -> {
      let clean_code = string.trim(raw_code)
      case security.normalize_kz_phone(raw_target) {
        Error(msg) -> error_json(422, msg)
        Ok(phone) -> {
          let code_hash =
            security.hash_otp(
              phone,
              purpose,
              clean_code,
              ctx.config.secret_key_base,
            )
          case store.verify_otp(ctx.store, phone, purpose, code_hash) {
            Error(msg) -> error_json(401, msg)
            Ok(Nil) ->
              case store.find_or_provision_by_phone(ctx.store, phone) {
                Error(msg) -> error_json(500, msg)
                Ok(Some(#(user, org))) ->
                  issue_session_response(ctx, user, org, device_label, 200)
                Ok(None) ->
                  json.object([
                    #("verified", json.bool(True)),
                    #("needs_registration", json.bool(True)),
                    #("phone", json.string(phone)),
                  ])
                  |> json.to_string
                  |> wisp.json_response(200)
              }
          }
        }
      }
    }
  }
}

fn refresh_handler(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let decoder = {
    use refresh_token <- decode.field("refresh_token", decode.string)
    decode.success(refresh_token)
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите refresh_token")
    Ok(old_token) -> {
      let old_hash = security.sha256_hex(old_token)
      let new_refresh = security.generate_refresh_token()
      let new_hash = security.sha256_hex(new_refresh)
      case store.rotate_session(ctx.store, old_hash, new_hash) {
        Error(msg) -> error_json(401, msg)
        Ok(#(session_id, user, org)) -> {
          let token =
            security.sign_token(
              TokenClaims(
                user_id: user.id,
                org_id: org.id,
                user_role: user.user_role,
                session_id:,
              ),
              ctx.config.secret_key_base,
            )
          AuthSession(
            token:,
            refresh_token: new_refresh,
            session_id:,
            user:,
            organization: org,
          )
          |> organization.auth_session_encoder
          |> json.to_string
          |> wisp.json_response(200)
        }
      }
    }
  }
}

fn list_sessions_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_sessions(ctx.store, claims.user_id)
  json.object([
    #("current_session_id", json.string(claims.session_id)),
    #("items", json.array(items, organization.user_session_info_encoder)),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn revoke_session_handler(
  req: Request,
  ctx: Context,
  session_id: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  case store.revoke_session(ctx.store, claims.user_id, session_id) {
    Error(msg) -> error_json(404, msg)
    Ok(Nil) ->
      json.object([
        #("revoked", json.bool(True)),
        #("session_id", json.string(session_id)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
  }
}

fn logout_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let _ = store.revoke_session(ctx.store, claims.user_id, claims.session_id)
  json.object([#("logged_out", json.bool(True))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn invite_driver_handler(
  req: Request,
  ctx: Context,
  driver_id: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  let drivers = store.list_drivers(ctx.store, claims.org_id)
  case list.find(drivers, fn(d) { d.id == driver_id }) {
    Error(Nil) -> error_json(404, "Водитель не найден в вашем автопарке")
    Ok(driver) -> {
      let phone =
        result.unwrap(security.normalize_kz_phone(driver.phone), driver.phone)
      let code = security.generate_otp_code()
      let code_hash =
        security.hash_otp(phone, "login", code, ctx.config.secret_key_base)
      case store.create_otp(ctx.store, phone, "sms", "login", code_hash) {
        Error(msg) -> error_json(500, msg)
        Ok(challenge_id) ->
          case
            otp_sender.send_otp(
              ctx.config.otp_provider,
              ctx.config.app_env,
              "sms",
              phone,
              "driver_invite",
              code,
            )
          {
            Error(msg) -> error_json(502, msg)
            Ok(receipt) ->
              json.object([
                #("invited", json.bool(True)),
                #("driver_id", json.string(driver.id)),
                #("driver_name", json.string(driver.full_name)),
                #("phone", json.string(phone)),
                #("challenge_id", json.string(challenge_id)),
                #("dev_code", json.nullable(receipt.dev_code, json.string)),
              ])
              |> json.to_string
              |> wisp.json_response(200)
          }
      }
    }
  }
}

fn health_handler() -> Response {
  json.object([
    #("status", json.string("ok")),
    #("service", json.string("gruz-backend")),
    #("version", json.string("1.0.0-mvp")),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn ready_handler(ctx: Context) -> Response {
  let #(backend_mode, db_ok) = store.health_check(ctx.store)
  let status_code = case db_ok {
    True -> 200
    False -> 503
  }
  json.object([
    #("ready", json.bool(db_ok)),
    #("storage_mode", json.string(backend_mode)),
    #("service", json.string("gruz-backend")),
  ])
  |> json.to_string
  |> wisp.json_response(status_code)
}

fn sitemap_handler(ctx: Context) -> Response {
  let base = ctx.config.cors_origin
  wisp.response(200)
  |> wisp.set_header("content-type", "application/xml; charset=utf-8")
  |> wisp.string_body(seo.render_sitemap(base))
}

fn robots_handler(ctx: Context) -> Response {
  let base = ctx.config.cors_origin
  wisp.response(200)
  |> wisp.set_header("content-type", "text/plain; charset=utf-8")
  |> wisp.string_body(seo.render_robots(base))
}

fn register_handler(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let decoder = {
    use legal_form <- decode.field(
      "legal_form",
      organization.legal_form_decoder(),
    )
    use bin_iin <- decode.field("bin_iin", decode.string)
    use company_name <- decode.field("company_name", decode.string)
    use role_type <- decode.field("role_type", organization.role_decoder())
    use full_name <- decode.field("full_name", decode.string)
    use phone <- decode.field("phone", decode.string)
    use email <- decode.optional_field(
      "email",
      None,
      decode.optional(decode.string),
    )
    use password <- decode.field("password", decode.string)
    use pd_consent <- decode.field("pd_consent", decode.bool)
    decode.success(#(
      RegisterInput(
        legal_form:,
        bin_iin:,
        company_name:,
        role_type:,
        full_name:,
        phone:,
        email:,
        password:,
      ),
      pd_consent,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректный формат данных регистрации")
    Ok(#(_, False)) ->
      error_json(
        422,
        "Необходимо согласие на обработку персональных данных (Закон РК)",
      )
    Ok(#(input, True)) -> {
      case organization.validate_bin_iin(input.bin_iin) {
        Error(msg) -> error_json(422, msg)
        Ok(valid_bin) -> {
          case string.length(input.password) < 8 {
            True ->
              error_json(422, "Пароль должен содержать не менее 8 символов")
            False -> {
              let clean_phone =
                result.unwrap(
                  security.normalize_kz_phone(input.phone),
                  input.phone,
                )
              let clean_input =
                RegisterInput(..input, bin_iin: valid_bin, phone: clean_phone)
              case store.register(ctx.store, clean_input) {
                Error(msg) -> error_json(409, msg)
                Ok(#(user, org)) ->
                  issue_session_response(
                    ctx,
                    user,
                    org,
                    "Web Registration",
                    201,
                  )
              }
            }
          }
        }
      }
    }
  }
}

fn login_handler(req: Request, ctx: Context) -> Response {
  use body <- wisp.require_string_body(req)
  let decoder = {
    use identifier <- decode.field("identifier", decode.string)
    use password <- decode.field("password", decode.string)
    decode.success(#(identifier, password))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите телефон/email и пароль")
    Ok(#(identifier, password)) -> {
      let normalized_id =
        result.unwrap(security.normalize_kz_phone(identifier), identifier)
      case store.authenticate(ctx.store, normalized_id, password) {
        Error(msg) -> error_json(401, msg)
        Ok(#(user, org)) ->
          issue_session_response(ctx, user, org, "Web Password Login", 200)
      }
    }
  }
}

fn me_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  case store.get_session(ctx.store, claims.user_id) {
    Error(Nil) -> error_json(404, "Пользователь не найден")
    Ok(#(user, org)) -> {
      json.object([
        #("user", organization.user_profile_encoder(user)),
        #("organization", organization.organization_encoder(org)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
    }
  }
}

fn list_vehicles_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_vehicles(ctx.store, claims.org_id)
  json.object([#("items", json.array(items, fleet.vehicle_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_vehicle_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use vehicle_kind <- decode.field("vehicle_kind", decode.string)
    use brand_model <- decode.field("brand_model", decode.string)
    use plate_number <- decode.field("plate_number", decode.string)
    use body_type <- decode.field("body_type", decode.string)
    use capacity_tons <- decode.field("capacity_tons", decode.float)
    use volume_m3 <- decode.field("volume_m3", decode.float)
    use ownership_basis <- decode.field("ownership_basis", decode.string)
    use owner_name <- decode.field("owner_name", decode.string)
    use intl_permits <- decode.optional_field(
      "intl_permits",
      [],
      decode.list(decode.string),
    )
    decode.success(Vehicle(
      id: security.random_id("veh"),
      organization_id: claims.org_id,
      vehicle_kind:,
      brand_model:,
      plate_number:,
      body_type:,
      capacity_tons:,
      volume_m3:,
      ownership_basis:,
      owner_name:,
      intl_permits:,
      current_status: "free",
      verification_status: verification.DocumentsUploaded,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные автомобиля")
    Ok(v) ->
      case store.add_vehicle(ctx.store, v) {
        Ok(created) ->
          created
          |> fleet.vehicle_encoder
          |> json.to_string
          |> wisp.json_response(201)
        Error(msg) -> error_json(422, msg)
      }
  }
}

fn list_drivers_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_drivers(ctx.store, claims.org_id)
  json.object([#("items", json.array(items, fleet.driver_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_driver_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use full_name <- decode.field("full_name", decode.string)
    use iin <- decode.field("iin", decode.string)
    use phone <- decode.field("phone", decode.string)
    use license_number <- decode.field("license_number", decode.string)
    use license_categories <- decode.field(
      "license_categories",
      decode.list(decode.string),
    )
    use license_expires_at <- decode.field("license_expires_at", decode.string)
    use passport_expires_at <- decode.optional_field(
      "passport_expires_at",
      None,
      decode.optional(decode.string),
    )
    decode.success(Driver(
      id: security.random_id("drv"),
      organization_id: claims.org_id,
      full_name:,
      iin:,
      phone:,
      license_number:,
      license_categories:,
      license_expires_at:,
      passport_expires_at:,
      verification_status: verification.DocumentsUploaded,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные водителя")
    Ok(d) ->
      case organization.validate_bin_iin(d.iin) {
        Error(msg) -> error_json(422, msg)
        Ok(valid_iin) ->
          case store.add_driver(ctx.store, Driver(..d, iin: valid_iin)) {
            Ok(created) ->
              created
              |> fleet.driver_encoder
              |> json.to_string
              |> wisp.json_response(201)
            Error(msg) -> error_json(422, msg)
          }
      }
  }
}

fn list_calendar_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_calendar(ctx.store, claims.org_id)
  json.object([#("items", json.array(items, exchange.calendar_entry_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_calendar_handler(req: Request, ctx: Context) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use vehicle_id <- decode.field("vehicle_id", decode.string)
    use status <- decode.field("status", decode.string)
    use starts_at <- decode.field("starts_at", decode.string)
    use ends_at <- decode.field("ends_at", decode.string)
    use note <- decode.optional_field(
      "note",
      None,
      decode.optional(decode.string),
    )
    decode.success(CalendarEntry(
      id: security.random_id("cal"),
      vehicle_id:,
      status:,
      starts_at:,
      ends_at:,
      note:,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные календаря автопарка")
    Ok(entry) ->
      case store.add_calendar_entry(ctx.store, entry) {
        Ok(created) ->
          created
          |> exchange.calendar_entry_encoder
          |> json.to_string
          |> wisp.json_response(201)
        Error(msg) -> error_json(422, msg)
      }
  }
}

fn list_documents_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_documents(ctx.store, claims.org_id)
  json.object([#("items", json.array(items, document.document_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn request_upload_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use category <- decode.field("category", decode.string)
    use doc_type <- decode.field("doc_type", decode.string)
    use title <- decode.field("title", decode.string)
    use filename <- decode.field("filename", decode.string)
    use mime_type <- decode.field("mime_type", decode.string)
    use expires_at <- decode.optional_field(
      "expires_at",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(category, doc_type, title, filename, mime_type, expires_at))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные параметры загрузки документа")
    Ok(#(category, doc_type, title, filename, mime_type, expires_at)) -> {
      let grant =
        ps_s3.prepare_upload(
          ctx.config.s3,
          claims.org_id,
          category,
          filename,
          "2026-12-09",
        )
      let doc_res =
        store.add_document(
          ctx.store,
          DocumentRecord(
            id: security.random_id("doc"),
            organization_id: claims.org_id,
            category:,
            doc_type:,
            title:,
            s3_bucket: grant.bucket,
            s3_key: grant.object_key,
            mime_type:,
            eds_signed: False,
            expires_at:,
            retention_until: grant.retention_until,
            legal_hold: False,
          ),
        )
      case doc_res {
        Error(msg) -> error_json(422, msg)
        Ok(doc) ->
          json.object([
            #("document", document.document_encoder(doc)),
            #(
              "upload",
              json.object([
                #("url", json.string(grant.upload_url)),
                #("method", json.string(grant.method)),
                #("bucket", json.string(grant.bucket)),
                #("archive_endpoint", json.string(grant.archive_endpoint)),
              ]),
            ),
          ])
          |> json.to_string
          |> wisp.json_response(201)
      }
    }
  }
}

fn moderate_org_handler(
  req: Request,
  ctx: Context,
  org_id: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use status <- decode.field("status", verification.decoder())
    use note <- decode.optional_field(
      "note",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(status, note))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите статус проверки и комментарий")
    Ok(#(status, note)) -> {
      let missing_reason = case status, note {
        verification.Rejected, None
        | verification.UpdateRequired, None
        | verification.Suspended, None
        -> True
        verification.Rejected, Some("")
        | verification.UpdateRequired, Some("")
        | verification.Suspended, Some("")
        -> True
        _, _ -> False
      }
      case missing_reason {
        True ->
          error_json(
            422,
            "Укажите понятную причину отказа или запроса обновления документов",
          )
        False ->
          case store.moderate_org(ctx.store, org_id, status, note) {
            Error(msg) -> error_json(404, msg)
            Ok(updated) ->
              updated
              |> organization.organization_encoder
              |> json.to_string
              |> wisp.json_response(200)
          }
      }
    }
  }
}

fn list_cargos_handler(req: Request, ctx: Context) -> Response {
  let params = wisp.get_query(req)
  let corridor = list.key_find(params, "corridor")
  let body_type = list.key_find(params, "body_type")
  let safe_only = list.key_find(params, "safe_only") == Ok("true")
  let backhaul_only = list.key_find(params, "backhaul_only") == Ok("true")

  let items =
    store.list_cargos(ctx.store)
    |> list.filter(fn(c) {
      let ok_corr = case corridor {
        Ok("") | Ok("ALL") | Error(_) -> True
        Ok(val) -> c.corridor == val
      }
      let ok_body = case body_type {
        Ok("") | Ok("ALL") | Error(_) -> True
        Ok(val) -> string.lowercase(c.body_type) == string.lowercase(val)
      }
      let ok_safe = !safe_only || c.payment_model == settlement.Safe
      let ok_back = !backhaul_only || c.is_backhaul
      ok_corr && ok_body && ok_safe && ok_back
    })

  json.object([
    #("items", json.array(items, of: shipment.cargo_summary_encoder)),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_cargo_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use origin_city <- decode.field("origin_city", decode.string)
    use origin_address <- decode.optional_field(
      "origin_address",
      None,
      decode.optional(decode.string),
    )
    use destination_city <- decode.field("destination_city", decode.string)
    use destination_address <- decode.optional_field(
      "destination_address",
      None,
      decode.optional(decode.string),
    )
    use corridor <- decode.field("corridor", decode.string)
    use load_date <- decode.field("load_date", decode.string)
    use cargo_name <- decode.field("cargo_name", decode.string)
    use weight_tons <- decode.field("weight_tons", json_number_decoder())
    use body_type <- decode.field("body_type", decode.string)
    use price_kzt <- decode.field("price_kzt", decode.int)
    use payment_model <- decode.field("payment_model", settlement.decoder())
    use insurance_requested <- decode.optional_field(
      "insurance_requested",
      False,
      decode.bool,
    )
    use notes <- decode.optional_field(
      "notes",
      None,
      decode.optional(decode.string),
    )
    decode.success(NewCargoInput(
      shipper_org_id: claims.org_id,
      origin_city:,
      origin_address:,
      destination_city:,
      destination_address:,
      corridor:,
      load_date:,
      cargo_name:,
      weight_tons:,
      body_type:,
      price_kzt:,
      payment_model:,
      insurance_requested:,
      notes:,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные заявки на груз")
    Ok(input) ->
      case store.add_cargo(ctx.store, input) {
        Ok(created) ->
          created
          |> shipment.cargo_summary_encoder
          |> json.to_string
          |> wisp.json_response(201)
        Error(msg) -> error_json(422, msg)
      }
  }
}

fn list_trucks_handler(req: Request, ctx: Context) -> Response {
  let params = wisp.get_query(req)
  let body_type = list.key_find(params, "body_type")
  let backhaul_only = list.key_find(params, "backhaul_only") == Ok("true")

  let items =
    store.list_trucks(ctx.store)
    |> list.filter(fn(t) {
      let ok_body = case body_type {
        Ok("") | Ok("ALL") | Error(_) -> True
        Ok(val) -> string.lowercase(t.body_type) == string.lowercase(val)
      }
      let ok_back = !backhaul_only || t.backhaul_ready
      ok_body && ok_back
    })

  json.object([#("items", json.array(items, of: exchange.truck_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_truck_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use vehicle_id <- decode.field("vehicle_id", decode.string)
    use location_city <- decode.field("location_city", decode.string)
    use desired_directions <- decode.optional_field(
      "desired_directions",
      [],
      decode.list(decode.string),
    )
    use available_from <- decode.field("available_from", decode.string)
    use backhaul_ready <- decode.optional_field(
      "backhaul_ready",
      True,
      decode.bool,
    )
    decode.success(NewTruckInput(
      carrier_org_id: claims.org_id,
      vehicle_id:,
      location_city:,
      desired_directions:,
      available_from:,
      backhaul_ready:,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные свободного транспорта")
    Ok(input) ->
      case store.add_truck(ctx.store, input) {
        Ok(created) ->
          created
          |> exchange.truck_encoder
          |> json.to_string
          |> wisp.json_response(201)
        Error(msg) -> error_json(422, msg)
      }
  }
}

fn match_backhaul_handler(req: Request, ctx: Context) -> Response {
  let params = wisp.get_query(req)
  let truck_city = result.unwrap(list.key_find(params, "from_city"), "Алматы")
  let truck_body_type =
    result.unwrap(list.key_find(params, "body_type"), "tent")
  let truck_capacity_tons =
    list.key_find(params, "capacity_tons")
    |> result.try(float.parse)
    |> result.unwrap(20.0)

  let matches =
    store.match_backhaul(
      ctx.store,
      MatchCriteria(
        truck_city:,
        truck_body_type:,
        truck_capacity_tons:,
        prefer_backhaul: True,
      ),
    )

  json.object([
    #("items", json.array(matches, of: exchange.matched_cargo_encoder)),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn list_bids_handler(req: Request, ctx: Context, cargo_id: String) -> Response {
  use _claims <- require_auth(req, ctx)
  let items = store.list_bids(ctx.store, cargo_id)
  json.object([#("items", json.array(items, bidding.bid_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn place_bid_handler(req: Request, ctx: Context, cargo_id: String) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use offered_price_kzt <- decode.field("offered_price_kzt", decode.int)
    use estimated_days <- decode.optional_field(
      "estimated_days",
      None,
      decode.optional(decode.int),
    )
    use vehicle_id <- decode.optional_field(
      "vehicle_id",
      None,
      decode.optional(decode.string),
    )
    use driver_id <- decode.optional_field(
      "driver_id",
      None,
      decode.optional(decode.string),
    )
    use comment <- decode.optional_field(
      "comment",
      None,
      decode.optional(decode.string),
    )
    decode.success(NewBidInput(
      cargo_id:,
      carrier_org_id: claims.org_id,
      vehicle_id:,
      driver_id:,
      offered_price_kzt:,
      estimated_days:,
      comment:,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите сумму ставки в тенге")
    Ok(input) ->
      case store.place_bid(ctx.store, input) {
        Error(msg) -> error_json(422, msg)
        Ok(bid) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: "*",
              kind: "bid_received",
              title: "Новая ставка по грузу",
              body: bid.carrier_name <> " предложил ставку по грузу",
              entity_id: Some(cargo_id),
              created_at: bid.created_at,
            ),
          )
          bid
          |> bidding.bid_encoder
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
  }
}

fn accept_bid_handler(req: Request, ctx: Context, bid_id: String) -> Response {
  use claims <- require_auth(req, ctx)
  case store.accept_bid(ctx.store, bid_id, claims.user_id, claims.org_id) {
    Error(msg) -> error_json(422, msg)
    Ok(#(bid, created_shipment)) -> {
      ws_hub.publish(
        ctx.hub,
        PlatformNotification(
          id: security.random_id("ntf"),
          org_id: bid.carrier_org_id,
          kind: "bid_accepted",
          title: "Ваше предложение принято!",
          body: "Создана Единая карточка рейса " <> created_shipment.code,
          entity_id: Some(created_shipment.code),
          created_at: "2026-12-10T15:00:00Z",
        ),
      )
      json.object([
        #("bid", bidding.bid_encoder(bid)),
        #("shipment", shipment.shipment_summary_encoder(created_shipment)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
    }
  }
}

fn list_shipments_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_shipments(ctx.store, claims.org_id)
  json.object([
    #("items", json.array(items, shipment.shipment_summary_encoder)),
  ])
  |> json.to_string
  |> wisp.json_response(200)
}

fn advance_stage_handler(req: Request, ctx: Context, code: String) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use stage <- decode.field("stage", shipment.stage_decoder())
    decode.success(stage)
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите корректный статус перевозки")
    Ok(target_stage) ->
      case
        store.advance_shipment_stage(
          ctx.store,
          code,
          target_stage,
          claims.user_id,
          claims.user_role,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(#(updated, shipper_id, carrier_id)) -> {
          let notif_body =
            "Рейс "
            <> updated.code
            <> " переведён в статус: "
            <> shipment.stage_to_string(updated.stage)
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: shipper_id,
              kind: "stage_changed",
              title: "Обновление статуса рейса",
              body: notif_body,
              entity_id: Some(updated.code),
              created_at: "2026-12-10T15:05:00Z",
            ),
          )
          case carrier_id != shipper_id {
            True ->
              ws_hub.publish(
                ctx.hub,
                PlatformNotification(
                  id: security.random_id("ntf"),
                  org_id: carrier_id,
                  kind: "stage_changed",
                  title: "Обновление статуса рейса",
                  body: notif_body,
                  entity_id: Some(updated.code),
                  created_at: "2026-12-10T15:05:00Z",
                ),
              )
            False -> Nil
          }
          updated
          |> shipment.shipment_summary_encoder
          |> json.to_string
          |> wisp.json_response(200)
        }
      }
  }
}

fn list_reviews_handler(
  req: Request,
  ctx: Context,
  shipment_id: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  let items = store.list_reviews(ctx.store, shipment_id)
  json.object([#("items", json.array(items, bidding.review_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn create_review_handler(
  req: Request,
  ctx: Context,
  shipment_id: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use score <- decode.field("score", decode.int)
    use comment <- decode.optional_field(
      "comment",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(score, comment))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите оценку от 1 до 5")
    Ok(#(score, comment)) ->
      case
        store.create_review(
          ctx.store,
          shipment_id,
          claims.org_id,
          score,
          comment,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(rev) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: rev.target_org_id,
              kind: "review_received",
              title: "Новый отзыв по подтверждённой сделке",
              body: "Получена оценка по завершённому рейсу",
              entity_id: Some(shipment_id),
              created_at: rev.created_at,
            ),
          )
          rev
          |> bidding.review_encoder
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
  }
}

fn list_notifications_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = ws_hub.recent_for_org(ctx.hub, claims.org_id)
  json.object([#("items", json.array(items, bidding.notification_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn get_unified_card_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  case store.get_unified_card(ctx.store, code) {
    Error(msg) -> error_json(404, msg)
    Ok(card) ->
      card
      |> stage2.unified_card_encoder
      |> json.to_string
      |> wisp.json_response(200)
  }
}

fn add_chat_message_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use message_kind <- decode.optional_field(
      "message_kind",
      "text",
      decode.string,
    )
    use text <- decode.field("body", decode.string)
    use attachment_doc_id <- decode.optional_field(
      "attachment_doc_id",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(message_kind, text, attachment_doc_id))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Введите текст сообщения")
    Ok(#(kind, text, attach_id)) -> {
      let #(sender_name, role_label) = case
        store.get_session(ctx.store, claims.user_id)
      {
        Ok(#(u, _)) -> #(u.full_name, u.user_role)
        Error(Nil) -> #("Участник", claims.user_role)
      }
      case
        store.add_chat_message(
          ctx.store,
          code,
          claims.user_id,
          sender_name,
          role_label,
          kind,
          text,
          attach_id,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(#(msg, sh_org, cr_org)) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: sh_org,
              kind: "chat_message",
              title: "Новое сообщение по рейсу " <> code,
              body: sender_name <> ": " <> text,
              entity_id: Some(code),
              created_at: msg.created_at,
            ),
          )
          case cr_org != sh_org {
            True ->
              ws_hub.publish(
                ctx.hub,
                PlatformNotification(
                  id: security.random_id("ntf"),
                  org_id: cr_org,
                  kind: "chat_message",
                  title: "Новое сообщение по рейсу " <> code,
                  body: sender_name <> ": " <> text,
                  entity_id: Some(code),
                  created_at: msg.created_at,
                ),
              )
            False -> Nil
          }
          msg
          |> stage2.chat_message_encoder
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
    }
  }
}

fn generate_doc_handler(req: Request, ctx: Context, code: String) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use doc_kind <- decode.field("doc_kind", decode.string)
    decode.success(doc_kind)
  }
  case json.parse(body, decoder) {
    Error(_) ->
      error_json(400, "Укажите doc_kind (dogovor_zayavka | avr | cmr_draft)")
    Ok(doc_kind) ->
      case
        store.generate_shipment_doc(
          ctx.store,
          code,
          doc_kind,
          claims.user_id,
          claims.org_id,
          claims.user_role,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(doc) ->
          doc
          |> document.document_encoder
          |> json.to_string
          |> wisp.json_response(201)
      }
  }
}

fn export_shipment_docs_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  case store.get_unified_card(ctx.store, code) {
    Error(msg) -> error_json(404, msg)
    Ok(card) ->
      json.object([
        #("archive_package", json.string(code <> "_documents_bundle.zip")),
        #("shipment_code", json.string(code)),
        #("document_count", json.int(list.length(card.documents))),
        #("documents", json.array(card.documents, document.document_encoder)),
      ])
      |> json.to_string
      |> wisp.json_response(200)
  }
}

fn sign_eds_handler(req: Request, ctx: Context, doc_id: String) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use cms_signature <- decode.field("cms_signature", decode.string)
    decode.success(cms_signature)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Передайте cms_signature от NCALayer")
    Ok(cms_sig) -> {
      let #(signer_name, signer_bin) = case
        store.get_session(ctx.store, claims.user_id)
      {
        Ok(#(u, o)) -> #(u.full_name, o.bin_iin)
        Error(Nil) -> #("Подписант", "000000000000")
      }
      case
        store.sign_document_eds(
          ctx.store,
          doc_id,
          signer_name,
          signer_bin,
          cms_sig,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(signed) ->
          signed
          |> document.document_encoder
          |> json.to_string
          |> wisp.json_response(200)
      }
    }
  }
}

fn legal_hold_handler(req: Request, ctx: Context, doc_id: String) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use legal_hold <- decode.field("legal_hold", decode.bool)
    decode.success(legal_hold)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите legal_hold: true | false")
    Ok(hold) ->
      case store.set_document_legal_hold(ctx.store, doc_id, hold) {
        Error(msg) -> error_json(404, msg)
        Ok(updated) ->
          updated
          |> document.document_encoder
          |> json.to_string
          |> wisp.json_response(200)
      }
  }
}

fn archive_search_handler(req: Request, ctx: Context) -> Response {
  use _claims <- require_auth(req, ctx)
  let params = wisp.get_query(req)
  let q = result.unwrap(list.key_find(params, "q"), "")
  let category = result.unwrap(list.key_find(params, "category"), "ALL")
  let items = store.search_archive(ctx.store, q, category)
  json.object([#("items", json.array(items, stage2.archive_entry_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn list_crm_leads_handler(req: Request, ctx: Context) -> Response {
  use _claims <- require_auth(req, ctx)
  let items = store.list_crm_leads(ctx.store)
  json.object([#("items", json.array(items, stage2.crm_lead_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_crm_lead_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use company_name <- decode.field("company_name", decode.string)
    use bin_iin <- decode.optional_field(
      "bin_iin",
      None,
      decode.optional(decode.string),
    )
    use segment <- decode.field("segment", decode.string)
    use industry <- decode.optional_field(
      "industry",
      "Логистика",
      decode.string,
    )
    use contact_name <- decode.field("contact_name", decode.string)
    use phone <- decode.field("phone", decode.string)
    use email <- decode.optional_field(
      "email",
      None,
      decode.optional(decode.string),
    )
    use proposal_summary <- decode.optional_field(
      "proposal_summary",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(
      company_name,
      bin_iin,
      segment,
      industry,
      contact_name,
      phone,
      email,
      proposal_summary,
    ))
  }

  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные клиента CRM")
    Ok(#(
      company_name,
      bin_iin,
      segment,
      industry,
      contact_name,
      phone,
      email,
      proposal_summary,
    )) -> {
      let manager_name = case store.get_session(ctx.store, claims.user_id) {
        Ok(#(u, _)) -> u.full_name
        Error(Nil) -> "Менеджер ГРУЗ.КОМ"
      }
      case
        store.add_crm_lead(
          ctx.store,
          NewCrmLeadInput(
            company_name:,
            bin_iin:,
            segment:,
            industry:,
            contact_name:,
            phone:,
            email:,
            manager_name:,
            proposal_summary:,
          ),
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) ->
          created
          |> stage2.crm_lead_encoder
          |> json.to_string
          |> wisp.json_response(201)
      }
    }
  }
}

fn update_crm_stage_handler(
  req: Request,
  ctx: Context,
  lead_id: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use stage <- decode.field("stage", decode.string)
    decode.success(stage)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите stage")
    Ok(stage) ->
      case store.update_crm_stage(ctx.store, lead_id, stage) {
        Error(msg) -> error_json(404, msg)
        Ok(updated) ->
          updated
          |> stage2.crm_lead_encoder
          |> json.to_string
          |> wisp.json_response(200)
      }
  }
}

fn list_crm_activities_handler(
  req: Request,
  ctx: Context,
  lead_id: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  let items = store.list_crm_activities(ctx.store, lead_id)
  json.object([#("items", json.array(items, stage2.crm_activity_encoder))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn add_crm_activity_handler(
  req: Request,
  ctx: Context,
  lead_id: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use activity_kind <- decode.optional_field(
      "activity_kind",
      "note",
      decode.string,
    )
    use text <- decode.field("body", decode.string)
    decode.success(#(activity_kind, text))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите текст заметки / переговоров")
    Ok(#(kind, text)) -> {
      let actor = case store.get_session(ctx.store, claims.user_id) {
        Ok(#(u, _)) -> u.full_name
        Error(Nil) -> "Менеджер"
      }
      case store.add_crm_activity(ctx.store, lead_id, kind, text, actor) {
        Error(msg) -> error_json(422, msg)
        Ok(created) ->
          created
          |> stage2.crm_activity_encoder
          |> json.to_string
          |> wisp.json_response(201)
      }
    }
  }
}

fn get_shipment_logistics_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  case store.get_shipment_logistics_bundle(ctx.store, code) {
    Error(msg) -> error_json(404, msg)
    Ok(bundle) ->
      bundle
      |> stage3.shipment_logistics_bundle_to_json
      |> json.to_string
      |> wisp.json_response(200)
  }
}

fn create_border_booking_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use driver_id <- decode.optional_field(
      "driver_id",
      "drv-demo-1",
      decode.string,
    )
    use tractor_id <- decode.optional_field(
      "tractor_id",
      "veh-demo-1",
      decode.string,
    )
    use checkpoint <- decode.field("checkpoint", decode.string)
    use slot_at <- decode.field("slot_at", decode.string)
    use ticket_no <- decode.optional_field(
      "external_ticket_no",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(driver_id, tractor_id, checkpoint, slot_at, ticket_no))
  }
  case json.parse(body, decoder) {
    Error(_) ->
      error_json(400, "Укажите checkpoint и slot_at (YYYY-MM-DDTHH:MM:SSZ)")
    Ok(#(driver_id, tractor_id, checkpoint, slot_at, ticket_no)) ->
      case
        store.create_border_booking(
          ctx.store,
          code,
          claims.org_id,
          driver_id,
          tractor_id,
          checkpoint,
          slot_at,
          ticket_no,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: claims.org_id,
              kind: "border_queue",
              title: "CarGoRuqsat: " <> created.checkpoint,
              body: "Подготовлена очередь для рейса " <> code,
              entity_id: Some(code),
              created_at: "2026-12-10T17:10:00Z",
            ),
          )
          created
          |> stage3.border_booking_to_json
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
  }
}

fn confirm_border_ticket_handler(
  req: Request,
  ctx: Context,
  booking_id: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use ticket_no <- decode.field("external_ticket_no", decode.string)
    decode.success(ticket_no)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите external_ticket_no")
    Ok(ticket_no) ->
      case store.confirm_border_ticket(ctx.store, booking_id, ticket_no) {
        Error(msg) -> error_json(422, msg)
        Ok(updated) ->
          updated
          |> stage3.border_booking_to_json
          |> json.to_string
          |> wisp.json_response(200)
      }
  }
}

fn list_brokers_handler(req: Request, ctx: Context) -> Response {
  let corridor =
    wisp.get_query(req)
    |> list.find(fn(p) { p.0 == "corridor" })
    |> result.map(fn(p) { p.1 })
    |> result.unwrap("ALL")
  let items = store.list_customs_brokers(ctx.store, corridor)
  json.object([#("items", json.array(items, stage3.customs_broker_to_json))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn create_broker_request_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use broker_id <- decode.field("broker_id", decode.string)
    use notes <- decode.optional_field(
      "notes",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(broker_id, notes))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите broker_id")
    Ok(#(broker_id, notes)) ->
      case
        store.create_broker_request(
          ctx.store,
          code,
          broker_id,
          claims.org_id,
          notes,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) ->
          created
          |> stage3.broker_request_to_json
          |> json.to_string
          |> wisp.json_response(201)
      }
  }
}

fn list_permits_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let items = store.list_permits(ctx.store, claims.org_id)
  json.object([#("items", json.array(items, stage3.intl_permit_to_json))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn create_permit_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use shipment_code <- decode.optional_field(
      "shipment_code",
      None,
      decode.optional(decode.string),
    )
    use permit_kind <- decode.field("permit_kind", decode.string)
    use corridor <- decode.field("corridor", decode.string)
    use permit_number <- decode.field("permit_number", decode.string)
    use issuer <- decode.optional_field(
      "issuer",
      "Комитет транспорта МИИР РК",
      decode.string,
    )
    use expires_at <- decode.field("expires_at", decode.string)
    decode.success(#(
      shipment_code,
      permit_kind,
      corridor,
      permit_number,
      issuer,
      expires_at,
    ))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные дозвола / разрешения")
    Ok(#(
      shipment_code,
      permit_kind,
      corridor,
      permit_number,
      issuer,
      expires_at,
    )) ->
      case
        store.create_permit(
          ctx.store,
          claims.org_id,
          shipment_code,
          permit_kind,
          corridor,
          permit_number,
          issuer,
          expires_at,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) ->
          created
          |> stage3.intl_permit_to_json
          |> json.to_string
          |> wisp.json_response(201)
      }
  }
}

fn create_insurance_quote_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use insurer_name <- decode.optional_field(
      "insurer_name",
      "АО «Евразия»",
      decode.string,
    )
    use coverage_type <- decode.optional_field(
      "coverage_type",
      "all_risks",
      decode.string,
    )
    use cargo_value_kzt <- decode.field("cargo_value_kzt", decode.int)
    decode.success(#(insurer_name, coverage_type, cargo_value_kzt))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите cargo_value_kzt")
    Ok(#(insurer_name, coverage_type, cargo_value_kzt)) ->
      case
        store.create_insurance_quote(
          ctx.store,
          code,
          claims.org_id,
          insurer_name,
          coverage_type,
          cargo_value_kzt,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(pol) ->
          pol
          |> stage3.insurance_policy_to_json
          |> json.to_string
          |> wisp.json_response(201)
      }
  }
}

fn activate_insurance_policy_handler(
  req: Request,
  ctx: Context,
  policy_id: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  case store.activate_insurance_policy(ctx.store, policy_id) {
    Error(msg) -> error_json(404, msg)
    Ok(pol) -> {
      ws_hub.publish(
        ctx.hub,
        PlatformNotification(
          id: security.random_id("ntf"),
          org_id: claims.org_id,
          kind: "insurance_policy",
          title: "Страховой полис оформлен",
          body: pol.insurer_name
            <> " • №"
            <> option.unwrap(pol.policy_number, ""),
          entity_id: Some(pol.shipment_id),
          created_at: "2026-12-10T17:18:00Z",
        ),
      )
      pol
      |> stage3.insurance_policy_to_json
      |> json.to_string
      |> wisp.json_response(200)
    }
  }
}

fn toggle_gps_sharing_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use enabled <- decode.field("enabled", decode.bool)
    decode.success(enabled)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите enabled (true/false)")
    Ok(enabled) ->
      case store.toggle_gps_sharing(ctx.store, code, enabled) {
        Error(msg) -> error_json(404, msg)
        Ok(#(on, url)) ->
          json.object([
            #("gps_sharing_enabled", json.bool(on)),
            #("gps_share_url", json.nullable(url, json.string)),
          ])
          |> json.to_string
          |> wisp.json_response(200)
      }
  }
}

fn json_number_decoder() -> decode.Decoder(Float) {
  decode.one_of(decode.float, [decode.int |> decode.map(int.to_float)])
}

fn record_gps_ping_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use lat <- decode.field("lat", json_number_decoder())
    use lng <- decode.field("lng", json_number_decoder())
    use speed_kmh <- decode.optional_field(
      "speed_kmh",
      62.0,
      json_number_decoder(),
    )
    use source <- decode.optional_field("source", "driver_app", decode.string)
    use location_label <- decode.field("location_label", decode.string)
    decode.success(#(lat, lng, speed_kmh, source, location_label))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите lat, lng и location_label")
    Ok(#(lat, lng, speed_kmh, source, location_label)) ->
      case
        store.record_gps_ping(
          ctx.store,
          code,
          lat,
          lng,
          speed_kmh,
          source,
          location_label,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(ping) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: claims.org_id,
              kind: "gps_ping",
              title: "GPS рейса " <> code,
              body: location_label,
              entity_id: Some(code),
              created_at: ping.recorded_at,
            ),
          )
          ping
          |> stage3.gps_ping_to_json
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
  }
}

fn transition_safe_escrow_handler(
  req: Request,
  ctx: Context,
  code: String,
) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use action <- decode.field("action", decode.string)
    use prepayment_kzt <- decode.optional_field("prepayment_kzt", 0, decode.int)
    use dispute_reason <- decode.optional_field(
      "dispute_reason",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(action, prepayment_kzt, dispute_reason))
  }
  case json.parse(body, decoder) {
    Error(_) ->
      error_json(
        400,
        "Укажите action (reserve, confirm_loading, confirm_delivery_and_release, dispute)",
      )
    Ok(#(action, prepayment_kzt, dispute_reason)) ->
      case
        store.transition_safe_escrow(
          ctx.store,
          code,
          action,
          prepayment_kzt,
          dispute_reason,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(escrow) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: claims.org_id,
              kind: "safe_escrow",
              title: "SAFE-сделка " <> code,
              body: "Статус расчёта: " <> escrow.status,
              entity_id: Some(code),
              created_at: "2026-12-10T17:25:00Z",
            ),
          )
          escrow
          |> stage3.safe_escrow_to_json
          |> json.to_string
          |> wisp.json_response(200)
        }
      }
  }
}

fn ai_parse_order_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use text <- decode.field("text", decode.string)
    decode.success(text)
  }
  case json.parse(body, decoder) {
    Error(_) ->
      error_json(400, "Укажите текст или расшифровку голоса в поле text")
    Ok(text) -> {
      let parsed = ai_dispatcher.parse_natural_order(text)
      let payload = parsed |> stage4.ai_parsed_cargo_to_json |> json.to_string
      store.log_ai_action(
        ctx.store,
        claims.org_id,
        claims.user_id,
        "parse_order",
        text,
        payload,
      )
      wisp.json_response(payload, 200)
    }
  }
}

fn ai_price_estimate_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use origin_city <- decode.field("origin_city", decode.string)
    use destination_city <- decode.field("destination_city", decode.string)
    use body_type <- decode.optional_field("body_type", "tent", decode.string)
    use weight_tons <- decode.optional_field(
      "weight_tons",
      20.0,
      json_number_decoder(),
    )
    use is_backhaul <- decode.optional_field("is_backhaul", False, decode.bool)
    decode.success(#(
      origin_city,
      destination_city,
      body_type,
      weight_tons,
      is_backhaul,
    ))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите origin_city и destination_city")
    Ok(#(orig, dest, btype, w, bh)) -> {
      let est = ai_dispatcher.estimate_price(orig, dest, btype, w, bh)
      let payload = est |> stage4.ai_price_estimate_to_json |> json.to_string
      store.log_ai_action(
        ctx.store,
        claims.org_id,
        claims.user_id,
        "price_estimate",
        orig <> " -> " <> dest,
        payload,
      )
      wisp.json_response(payload, 200)
    }
  }
}

fn ai_doc_check_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use shipment_code <- decode.field("shipment_code", decode.string)
    decode.success(shipment_code)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите shipment_code")
    Ok(code) ->
      case
        store.get_unified_card(ctx.store, code),
        store.get_shipment_logistics_bundle(ctx.store, code)
      {
        Ok(card), Ok(bundle) -> {
          let has_ins =
            list.any(bundle.insurance_policies, fn(p) {
              p.status == "active_policy"
            })
          let report =
            ai_dispatcher.check_shipment_documents(
              card,
              bundle.corridor,
              list.length(bundle.border_bookings),
              has_ins,
            )
          let payload =
            report |> stage4.ai_doc_check_report_to_json |> json.to_string
          store.log_ai_action(
            ctx.store,
            claims.org_id,
            claims.user_id,
            "doc_check",
            code,
            payload,
          )
          wisp.json_response(payload, 200)
        }
        _, _ -> error_json(404, "Рейс не найден для AI-проверки документов")
      }
  }
}

fn ai_assistant_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use question <- decode.field("question", decode.string)
    decode.success(question)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите вопрос в поле question")
    Ok(q) -> {
      let ans = ai_dispatcher.answer_question(q)
      let payload = ans |> stage4.ai_assistant_reply_to_json |> json.to_string
      store.log_ai_action(
        ctx.store,
        claims.org_id,
        claims.user_id,
        "assistant_qa",
        q,
        payload,
      )
      wisp.json_response(payload, 200)
    }
  }
}

fn list_warehouse_slots_handler(req: Request, ctx: Context) -> Response {
  use _claims <- require_auth(req, ctx)
  let items = store.list_warehouse_slots(ctx.store)
  json.object([#("items", json.array(items, stage4.warehouse_slot_to_json))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn create_warehouse_slot_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use warehouse_name <- decode.field("warehouse_name", decode.string)
    use city <- decode.field("city", decode.string)
    use dock_gate <- decode.field("dock_gate", decode.string)
    use slot_date <- decode.field("slot_date", decode.string)
    use time_window <- decode.field("time_window", decode.string)
    use shipment_code <- decode.optional_field(
      "shipment_code",
      None,
      decode.optional(decode.string),
    )
    decode.success(#(
      warehouse_name,
      city,
      dock_gate,
      slot_date,
      time_window,
      shipment_code,
    ))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Заполните параметры слота на складе")
    Ok(#(wh, city, gate, dt, win, code)) ->
      case
        store.create_warehouse_slot(
          ctx.store,
          claims.org_id,
          wh,
          city,
          gate,
          dt,
          win,
          code,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) -> {
          ws_hub.publish(
            ctx.hub,
            PlatformNotification(
              id: security.random_id("ntf"),
              org_id: claims.org_id,
              kind: "warehouse_slot",
              title: "Запись на склад подтверждена",
              body: created.warehouse_name
                <> " • "
                <> created.slot_date
                <> " ("
                <> created.time_window
                <> ")",
              entity_id: created.shipment_code,
              created_at: "2026-12-11T12:15:00Z",
            ),
          )
          created
          |> stage4.warehouse_slot_to_json
          |> json.to_string
          |> wisp.json_response(201)
        }
      }
  }
}

fn list_roadside_services_handler(req: Request, ctx: Context) -> Response {
  let query = wisp.get_query(req)
  let cat =
    list.find(query, fn(p) { p.0 == "category" })
    |> result.map(fn(p) { p.1 })
    |> result.unwrap("ALL")
  let cor =
    list.find(query, fn(p) { p.0 == "corridor" })
    |> result.map(fn(p) { p.1 })
    |> result.unwrap("ALL")
  let items = store.list_roadside_services(ctx.store, cat, cor)
  json.object([#("items", json.array(items, stage4.roadside_service_to_json))])
  |> json.to_string
  |> wisp.json_response(200)
}

fn create_roadside_service_handler(req: Request, ctx: Context) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use name <- decode.field("name", decode.string)
    use category <- decode.field("category", decode.string)
    use corridor <- decode.field("corridor", decode.string)
    use highway_km <- decode.field("highway_km", decode.string)
    use phone <- decode.field("phone", decode.string)
    use partner_perk <- decode.optional_field(
      "partner_perk",
      None,
      decode.optional(decode.string),
    )
    use lat <- decode.optional_field("lat", 43.2389, json_number_decoder())
    use lng <- decode.optional_field("lng", 76.8897, json_number_decoder())
    decode.success(#(
      name,
      category,
      corridor,
      highway_km,
      phone,
      partner_perk,
      lat,
      lng,
    ))
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Некорректные данные сервиса для водителей")
    Ok(#(name, cat, cor, km, phone, perk, lat, lng)) ->
      case
        store.create_roadside_service(
          ctx.store,
          name,
          cat,
          cor,
          km,
          phone,
          perk,
          lat,
          lng,
        )
      {
        Error(msg) -> error_json(422, msg)
        Ok(created) ->
          created
          |> stage4.roadside_service_to_json
          |> json.to_string
          |> wisp.json_response(201)
      }
  }
}

fn corporate_analytics_handler(req: Request, ctx: Context) -> Response {
  use claims <- require_auth(req, ctx)
  let report = store.get_corporate_analytics(ctx.store, claims.org_id)
  report
  |> stage4.corporate_analytics_to_json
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

fn update_gps_handler(req: Request, ctx: Context, code: String) -> Response {
  use _claims <- require_auth(req, ctx)
  use body <- wisp.require_string_body(req)
  let decoder = {
    use enabled <- decode.field("enabled", decode.bool)
    decode.success(enabled)
  }
  case json.parse(body, decoder) {
    Error(_) -> error_json(400, "Укажите enabled: true | false")
    Ok(enabled) ->
      case store.update_shipment_gps(ctx.store, code, enabled) {
        Error(msg) -> error_json(404, msg)
        Ok(updated) ->
          updated
          |> shipment.shipment_summary_encoder
          |> json.to_string
          |> wisp.json_response(200)
      }
  }
}

fn seo_corridor_page(corridor: String, ctx: Context) -> Response {
  let cargos = store.list_cargos(ctx.store)
  let trucks = store.list_trucks(ctx.store)
  seo.render_corridor_page(corridor, ctx.config.cors_origin, cargos, trucks)
  |> wisp.html_response(200)
}
