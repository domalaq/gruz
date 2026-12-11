import envoy
import gleam/erlang/process
import gleam/json
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gruz/adapters/ai_dispatcher
import gruz/adapters/ps_s3
import gruz/auth/security
import gruz/config
import gruz/db/pg_repo.{NewBidInput, NewCargoInput, NewTruckInput}
import gruz/db/pool
import gruz/db/stage2_pg_repo.{NewCrmLeadInput}
import gruz/db/store.{RegisterInput}
import gruz/domain/bidding.{PlatformNotification}
import gruz/domain/document.{DocumentRecord}
import gruz/domain/exchange
import gruz/domain/fleet
import gruz/domain/matching.{MatchCriteria}
import gruz/domain/organization
import gruz/domain/settlement
import gruz/domain/shipment
import gruz/domain/stage2
import gruz/domain/stage3
import gruz/domain/stage4
import gruz/domain/verification
import gruz/jobs/expiry_worker
import gruz/web/seo
import gruz/web/ws_hub
import pog
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn safe_commission_calculation_test() {
  let res = settlement.calculate(settlement.Safe, 500_000)
  assert res.platform_fee_kzt == 10_000
  assert res.carrier_payout_kzt == 490_000

  let small = settlement.calculate(settlement.Safe, 100_000)
  assert small.platform_fee_kzt == 5000
  assert small.carrier_payout_kzt == 95_000

  let large = settlement.calculate(settlement.Safe, 8_000_000)
  assert large.platform_fee_kzt == 100_000
  assert large.carrier_payout_kzt == 7_900_000

  let free = settlement.calculate(settlement.Free, 500_000)
  assert free.platform_fee_kzt == 0
  assert free.carrier_payout_kzt == 500_000
}

pub fn shipment_lifecycle_transitions_test() {
  assert shipment.transition(shipment.Departed, shipment.BorderCrossing, True)
    == Ok(shipment.BorderCrossing)
  assert shipment.transition(shipment.BorderCrossing, shipment.InTransit, True)
    == Ok(shipment.InTransit)
  assert shipment.transition(shipment.Departed, shipment.InTransit, False)
    == Ok(shipment.InTransit)
  assert shipment.transition(shipment.Departed, shipment.BorderCrossing, False)
    == Error(shipment.BorderStageNotApplicableForDomestic)
  assert shipment.transition(shipment.Delivered, shipment.Paid, False)
    == Error(shipment.InvalidStageTransition(
      from: shipment.Delivered,
      to: shipment.Paid,
    ))
}

pub fn verification_eligibility_test() {
  assert verification.is_dispatch_eligible(verification.Verified) == True
  assert verification.is_dispatch_eligible(verification.UpdateRequired) == False
  assert verification.is_dispatch_eligible(verification.Unverified) == False
}

pub fn kz_bin_iin_validation_test() {
  // Valid checksum (all zeros satisfies mod 11 = 0; 180440019283 -> let's compute real valid BIN)
  // 040240000128 -> check: 0*1+4*2+0*3+2*4+4*5+0*6+0*7+0*8+0*9+1*10+2*11 = 0+8+0+8+20+0+0+0+0+10+22 = 68; 68 % 11 = 2 -> 040240000122
  assert organization.validate_bin_iin("040240000122") == Ok("040240000122")
  assert organization.validate_bin_iin("040240000129")
    == Error("Неверная контрольная цифра БИН/ИИН")
  assert organization.validate_bin_iin("12345")
    == Error("БИН/ИИН должен содержать ровно 12 цифр")
}

pub fn security_password_and_token_test() {
  let hashed = security.hash_password("StrongPass2026!")
  assert security.verify_password("StrongPass2026!", hashed) == True
  assert security.verify_password("WrongPass", hashed) == False

  let claims =
    security.TokenClaims(
      user_id: "usr-1",
      org_id: "org-1",
      user_role: "owner",
      session_id: "ses-1",
    )
  let token = security.sign_token(claims, "super-secret")
  assert security.verify_token(token, "super-secret") == Ok(claims)
  assert security.verify_token(token, "wrong-secret") == Error(Nil)

  assert security.normalize_kz_phone("8 (777) 319-44-20") == Ok("+77773194420")
  assert security.normalize_kz_phone("7015428810") == Ok("+77015428810")
  assert security.normalize_kz_phone("+7 705 812 33 09") == Ok("+77058123309")
  assert string.length(security.generate_otp_code()) == 6
}

pub fn otp_driver_invite_and_revocable_session_test() {
  let assert Ok(app_store) = store.start(None)
  let secret = "test-secret"
  let phone = "+77058123309"
  let code = "123456"
  let hash = security.hash_otp(phone, "login", code, secret)
  let assert Ok(_) = store.create_otp(app_store, phone, "sms", "login", hash)

  let wrong_hash = security.hash_otp(phone, "login", "000000", secret)
  assert store.verify_otp(app_store, phone, "login", wrong_hash)
    == Error("Неверный код подтверждения")

  assert store.verify_otp(app_store, phone, "login", hash) == Ok(Nil)
  assert store.verify_otp(app_store, phone, "login", hash)
    == Error("Код истёк или не найден. Запросите новый код")

  let assert Ok(Some(#(drv_user, org))) =
    store.find_or_provision_by_phone(app_store, phone)
  assert drv_user.user_role == "driver"
  assert org.id == "org-demo-carrier"

  let rt1 = security.generate_refresh_token()
  let h1 = security.sha256_hex(rt1)
  let assert Ok(sid) =
    store.create_session(app_store, drv_user.id, h1, "Driver Phone")
  assert store.is_session_active(app_store, sid) == True

  let rt2 = security.generate_refresh_token()
  let h2 = security.sha256_hex(rt2)
  let assert Ok(#(rotated_sid, _, _)) = store.rotate_session(app_store, h1, h2)
  assert rotated_sid == sid

  assert store.rotate_session(app_store, h1, security.sha256_hex("x"))
    == Error("Сессия отозвана или refresh-токен недействителен")

  assert store.revoke_session(app_store, drv_user.id, sid) == Ok(Nil)
  assert store.is_session_active(app_store, sid) == False
}

pub fn ps_cloud_s3_upload_and_retention_test() {
  let s3 =
    config.S3Config(
      endpoint: "https://object.pscloud.io",
      archive_endpoint: "https://archive.pscloud.io",
      region: "kz-ala-1",
      bucket_active: "gruz-active-docs",
      bucket_archive: "gruz-legal-archive-5y",
      access_key: "key",
      secret_key: "secret",
    )
  let grant =
    ps_s3.prepare_upload(
      s3,
      "org-1",
      "verification",
      "cmr 01.pdf",
      "2026-12-09",
    )
  assert grant.bucket == "gruz-active-docs"
  assert grant.archive_endpoint == "https://archive.pscloud.io"
  assert grant.retention_until == "2031-12-09"
  assert string.starts_with(
    grant.upload_url,
    "https://object.pscloud.io/gruz-active-docs/orgs/org-1/verification/2026-12-09/",
  )
}

pub fn document_expiry_worker_test() {
  let docs = [
    DocumentRecord(
      id: "d-ok",
      organization_id: "org-1",
      category: "verification",
      doc_type: "license",
      title: "ВУ (действительно)",
      s3_bucket: "gruz-active-docs",
      s3_key: "k1",
      mime_type: "application/pdf",
      eds_signed: False,
      expires_at: Some("2028-05-01"),
      retention_until: "2031-12-09",
      legal_hold: False,
    ),
    DocumentRecord(
      id: "d-soon",
      organization_id: "org-1",
      category: "verification",
      doc_type: "license",
      title: "ВУ (истекает скоро)",
      s3_bucket: "gruz-active-docs",
      s3_key: "k2",
      mime_type: "application/pdf",
      eds_signed: False,
      expires_at: Some("2026-12-22"),
      retention_until: "2031-12-09",
      legal_hold: False,
    ),
    DocumentRecord(
      id: "d-exp",
      organization_id: "org-1",
      category: "verification",
      doc_type: "permit",
      title: "Допуск (просрочен)",
      s3_bucket: "gruz-active-docs",
      s3_key: "k3",
      mime_type: "application/pdf",
      eds_signed: False,
      expires_at: Some("2026-12-01"),
      retention_until: "2031-12-09",
      legal_hold: False,
    ),
  ]

  let alerts = expiry_worker.scan_documents(docs, "2026-12-09")
  assert alerts
    == [
      expiry_worker.ExpiryAlert(
        document_id: "d-soon",
        organization_id: "org-1",
        title: "ВУ (истекает скоро)",
        status: document.ExpiringSoon(days_left: 13),
        restrict_usage: False,
      ),
      expiry_worker.ExpiryAlert(
        document_id: "d-exp",
        organization_id: "org-1",
        title: "Допуск (просрочен)",
        status: document.Expired,
        restrict_usage: True,
      ),
    ]
}

pub fn store_registration_and_moderation_flow_test() {
  let assert Ok(app_store) = store.start(None)
  let assert Ok(#(user, org)) =
    store.register(
      app_store,
      RegisterInput(
        legal_form: organization.Too,
        bin_iin: "040240000122",
        company_name: "ТОО «ТестЛогистик»",
        role_type: organization.DirectShipper,
        full_name: "Асхат Тестов",
        phone: "+77019998877",
        email: Some("test@gruz.kz"),
        password: "Password2026!",
      ),
    )

  assert org.verification_status == verification.Unverified
  let assert Ok(#(auth_user, _)) =
    store.authenticate(app_store, "+77019998877", "Password2026!")
  assert auth_user.id == user.id

  let assert Ok(verified_org) =
    store.moderate_org(app_store, org.id, verification.Verified, None)
  assert verified_org.verification_status == verification.Verified
}

pub fn all_golden_fixtures_contract_roundtrip_test() {
  let assert Ok(raw_cargo) =
    simplifile.read("../contracts/fixtures/cargo_sample.json")
  let assert Ok(cargo) = json.parse(raw_cargo, shipment.cargo_summary_decoder())
  let assert Ok(reparsed_cargo) =
    cargo
    |> shipment.cargo_summary_encoder
    |> json.to_string
    |> json.parse(shipment.cargo_summary_decoder())
  assert reparsed_cargo == cargo

  let assert Ok(raw_ship) =
    simplifile.read("../contracts/fixtures/shipment_sample.json")
  let assert Ok(card) =
    json.parse(raw_ship, shipment.shipment_summary_decoder())
  let assert Ok(reparsed_card) =
    card
    |> shipment.shipment_summary_encoder
    |> json.to_string
    |> json.parse(shipment.shipment_summary_decoder())
  assert reparsed_card == card

  let assert Ok(raw_auth) =
    simplifile.read("../contracts/fixtures/auth_session_sample.json")
  let assert Ok(session) =
    json.parse(raw_auth, organization.auth_session_decoder())
  let assert Ok(reparsed_session) =
    session
    |> organization.auth_session_encoder
    |> json.to_string
    |> json.parse(organization.auth_session_decoder())
  assert reparsed_session == session

  let assert Ok(raw_veh) =
    simplifile.read("../contracts/fixtures/vehicle_sample.json")
  let assert Ok(veh) = json.parse(raw_veh, fleet.vehicle_decoder())
  let assert Ok(reparsed_veh) =
    veh
    |> fleet.vehicle_encoder
    |> json.to_string
    |> json.parse(fleet.vehicle_decoder())
  assert reparsed_veh == veh

  let assert Ok(raw_drv) =
    simplifile.read("../contracts/fixtures/driver_sample.json")
  let assert Ok(drv) = json.parse(raw_drv, fleet.driver_decoder())
  let assert Ok(reparsed_drv) =
    drv
    |> fleet.driver_encoder
    |> json.to_string
    |> json.parse(fleet.driver_decoder())
  assert reparsed_drv == drv

  let assert Ok(raw_doc) =
    simplifile.read("../contracts/fixtures/document_sample.json")
  let assert Ok(doc) = json.parse(raw_doc, document.document_decoder())
  let assert Ok(reparsed_doc) =
    doc
    |> document.document_encoder
    |> json.to_string
    |> json.parse(document.document_decoder())
  assert reparsed_doc == doc

  let assert Ok(raw_trk) =
    simplifile.read("../contracts/fixtures/truck_sample.json")
  let assert Ok(trk) = json.parse(raw_trk, exchange.truck_decoder())
  let assert Ok(reparsed_trk) =
    trk
    |> exchange.truck_encoder
    |> json.to_string
    |> json.parse(exchange.truck_decoder())
  assert reparsed_trk == trk

  let assert Ok(raw_cal) =
    simplifile.read("../contracts/fixtures/calendar_entry_sample.json")
  let assert Ok(cal) = json.parse(raw_cal, exchange.calendar_entry_decoder())
  let assert Ok(reparsed_cal) =
    cal
    |> exchange.calendar_entry_encoder
    |> json.to_string
    |> json.parse(exchange.calendar_entry_decoder())
  assert reparsed_cal == cal

  let assert Ok(raw_ses) =
    simplifile.read("../contracts/fixtures/user_session_sample.json")
  let assert Ok(ses) =
    json.parse(raw_ses, organization.user_session_info_decoder())
  let assert Ok(reparsed_ses) =
    ses
    |> organization.user_session_info_encoder
    |> json.to_string
    |> json.parse(organization.user_session_info_decoder())
  assert reparsed_ses == ses

  let assert Ok(raw_bid) =
    simplifile.read("../contracts/fixtures/bid_sample.json")
  let assert Ok(bid) = json.parse(raw_bid, bidding.bid_decoder())
  let assert Ok(reparsed_bid) =
    bid
    |> bidding.bid_encoder
    |> json.to_string
    |> json.parse(bidding.bid_decoder())
  assert reparsed_bid == bid

  let assert Ok(raw_rev) =
    simplifile.read("../contracts/fixtures/review_sample.json")
  let assert Ok(rev) = json.parse(raw_rev, bidding.review_decoder())
  let assert Ok(reparsed_rev) =
    rev
    |> bidding.review_encoder
    |> json.to_string
    |> json.parse(bidding.review_decoder())
  assert reparsed_rev == rev

  let assert Ok(raw_ntf) =
    simplifile.read("../contracts/fixtures/notification_sample.json")
  let assert Ok(ntf) = json.parse(raw_ntf, bidding.notification_decoder())
  let assert Ok(reparsed_ntf) =
    ntf
    |> bidding.notification_encoder
    |> json.to_string
    |> json.parse(bidding.notification_decoder())
  assert reparsed_ntf == ntf

  let assert Ok(raw_chat) =
    simplifile.read("../contracts/fixtures/chat_message_sample.json")
  let assert Ok(chat) = json.parse(raw_chat, stage2.chat_message_decoder())
  let assert Ok(reparsed_chat) =
    chat
    |> stage2.chat_message_encoder
    |> json.to_string
    |> json.parse(stage2.chat_message_decoder())
  assert reparsed_chat == chat

  let assert Ok(raw_aud) =
    simplifile.read("../contracts/fixtures/audit_event_sample.json")
  let assert Ok(aud) = json.parse(raw_aud, stage2.audit_event_decoder())
  let assert Ok(reparsed_aud) =
    aud
    |> stage2.audit_event_encoder
    |> json.to_string
    |> json.parse(stage2.audit_event_decoder())
  assert reparsed_aud == aud

  let assert Ok(raw_lead) =
    simplifile.read("../contracts/fixtures/crm_lead_sample.json")
  let assert Ok(lead) = json.parse(raw_lead, stage2.crm_lead_decoder())
  let assert Ok(reparsed_lead) =
    lead
    |> stage2.crm_lead_encoder
    |> json.to_string
    |> json.parse(stage2.crm_lead_decoder())
  assert reparsed_lead == lead

  let assert Ok(raw_card) =
    simplifile.read("../contracts/fixtures/unified_card_sample.json")
  let assert Ok(ucard) = json.parse(raw_card, stage2.unified_card_decoder())
  let assert Ok(reparsed_ucard) =
    ucard
    |> stage2.unified_card_encoder
    |> json.to_string
    |> json.parse(stage2.unified_card_decoder())
  assert reparsed_ucard == ucard

  let assert Ok(raw_border) =
    simplifile.read("../contracts/fixtures/border_booking_sample.json")
  let assert Ok(bb) = json.parse(raw_border, stage3.border_booking_decoder())
  let assert Ok(reparsed_bb) =
    bb
    |> stage3.border_booking_to_json
    |> json.to_string
    |> json.parse(stage3.border_booking_decoder())
  assert reparsed_bb == bb

  let assert Ok(raw_brk) =
    simplifile.read("../contracts/fixtures/customs_broker_sample.json")
  let assert Ok(brk) = json.parse(raw_brk, stage3.customs_broker_decoder())
  let assert Ok(reparsed_brk) =
    brk
    |> stage3.customs_broker_to_json
    |> json.to_string
    |> json.parse(stage3.customs_broker_decoder())
  assert reparsed_brk == brk

  let assert Ok(raw_prm) =
    simplifile.read("../contracts/fixtures/intl_permit_sample.json")
  let assert Ok(prm) = json.parse(raw_prm, stage3.intl_permit_decoder())
  let assert Ok(reparsed_prm) =
    prm
    |> stage3.intl_permit_to_json
    |> json.to_string
    |> json.parse(stage3.intl_permit_decoder())
  assert reparsed_prm == prm

  let assert Ok(raw_ins) =
    simplifile.read("../contracts/fixtures/insurance_policy_sample.json")
  let assert Ok(ins) = json.parse(raw_ins, stage3.insurance_policy_decoder())
  let assert Ok(reparsed_ins) =
    ins
    |> stage3.insurance_policy_to_json
    |> json.to_string
    |> json.parse(stage3.insurance_policy_decoder())
  assert reparsed_ins == ins

  let assert Ok(raw_esc) =
    simplifile.read("../contracts/fixtures/safe_escrow_sample.json")
  let assert Ok(esc) = json.parse(raw_esc, stage3.safe_escrow_decoder())
  let assert Ok(reparsed_esc) =
    esc
    |> stage3.safe_escrow_to_json
    |> json.to_string
    |> json.parse(stage3.safe_escrow_decoder())
  assert reparsed_esc == esc

  let assert Ok(raw_ai) =
    simplifile.read("../contracts/fixtures/ai_parsed_cargo_sample.json")
  let assert Ok(ai_c) = json.parse(raw_ai, stage4.ai_parsed_cargo_decoder())
  let assert Ok(reparsed_ai) =
    ai_c
    |> stage4.ai_parsed_cargo_to_json
    |> json.to_string
    |> json.parse(stage4.ai_parsed_cargo_decoder())
  assert reparsed_ai == ai_c

  let assert Ok(raw_est) =
    simplifile.read("../contracts/fixtures/ai_price_estimate_sample.json")
  let assert Ok(est) = json.parse(raw_est, stage4.ai_price_estimate_decoder())
  let assert Ok(reparsed_est) =
    est
    |> stage4.ai_price_estimate_to_json
    |> json.to_string
    |> json.parse(stage4.ai_price_estimate_decoder())
  assert reparsed_est == est

  let assert Ok(raw_wh) =
    simplifile.read("../contracts/fixtures/warehouse_slot_sample.json")
  let assert Ok(wh) = json.parse(raw_wh, stage4.warehouse_slot_decoder())
  let assert Ok(reparsed_wh) =
    wh
    |> stage4.warehouse_slot_to_json
    |> json.to_string
    |> json.parse(stage4.warehouse_slot_decoder())
  assert reparsed_wh == wh

  let assert Ok(raw_rds) =
    simplifile.read("../contracts/fixtures/roadside_service_sample.json")
  let assert Ok(rds) = json.parse(raw_rds, stage4.roadside_service_decoder())
  let assert Ok(reparsed_rds) =
    rds
    |> stage4.roadside_service_to_json
    |> json.to_string
    |> json.parse(stage4.roadside_service_decoder())
  assert reparsed_rds == rds

  let assert Ok(raw_an) =
    simplifile.read("../contracts/fixtures/corporate_analytics_sample.json")
  let assert Ok(an) = json.parse(raw_an, stage4.corporate_analytics_decoder())
  let assert Ok(reparsed_an) =
    an
    |> stage4.corporate_analytics_to_json
    |> json.to_string
    |> json.parse(stage4.corporate_analytics_decoder())
  assert reparsed_an == an
}

pub fn stage4_ai_warehouses_roadside_analytics_test() {
  let assert Ok(app_store) = store.start(None)

  // AI Natural-Language / Voice Cargo Parser (exact Spec Section 5.1 example)
  let parsed =
    ai_dispatcher.parse_natural_order(
      "Алматы — Новосибирск, 20 тонн, тент, строительные материалы, загрузка 10 декабря",
    )
  assert parsed.origin_city == "Алматы"
  assert parsed.destination_city == "Новосибирск"
  assert parsed.corridor == "KZ-RU"
  assert parsed.weight_tons == 20.0
  assert parsed.body_type == "tent"
  assert parsed.load_date == "2026-12-10"
  assert string.contains(parsed.price_disclaimer, "Ориентировочная")

  // AI Indicative Price Estimator with backhaul discount
  let direct =
    ai_dispatcher.estimate_price("Алматы", "Новосибирск", "tent", 20.0, False)
  let backhaul =
    ai_dispatcher.estimate_price("Алматы", "Новосибирск", "tent", 20.0, True)
  assert backhaul.recommended_kzt < direct.recommended_kzt
  assert backhaul.backhaul_discount_applied == True

  // AI Document Cross-Check on GRZ-2026-0842
  let assert Ok(card) = store.get_unified_card(app_store, "GRZ-2026-0842")
  let report = ai_dispatcher.check_shipment_documents(card, "KZ-CN", 1, False)
  assert report.shipment_code == "GRZ-2026-0842"
  assert report.score_pct >= 40
  assert string.contains(
    report.human_review_disclaimer,
    "ответственными сотрудниками",
  )

  // AI Assistant Q&A
  let reply = ai_dispatcher.answer_question("Как пройти Хоргос и CarGoRuqsat?")
  assert reply.corridor_hint == Some("KZ-CN")

  // Electronic Warehouse Slot Booking
  let assert Ok(slot) =
    store.create_warehouse_slot(
      app_store,
      "org-demo-carrier",
      "СВХ «Астана-Логистик»",
      "Астана",
      "Рампа №1",
      "2026-12-16",
      "08:00–10:00",
      Some("GRZ-2026-0842"),
    )
  assert slot.status == "confirmed"

  // Roadside Services Catalog
  let cn_services = store.list_roadside_services(app_store, "ALL", "KZ-CN")
  assert cn_services != []

  // Corporate Analytics Cabinet
  let analytics = store.get_corporate_analytics(app_store, "org-demo-carrier")
  assert analytics.total_shipments >= 2
  assert analytics.total_spend_kzt >= 1_380_000
}

pub fn stage3_border_brokers_insurance_gps_safe_test() {
  let assert Ok(app_store) = store.start(None)

  // CarGoRuqsat booking + ticket confirmation + archive linkage
  let assert Ok(booking) =
    store.create_border_booking(
      app_store,
      "GRZ-2026-0842",
      "org-demo-carrier",
      "drv-demo-1",
      "veh-demo-1",
      "ПП «Достык» — Алашанькоу",
      "2026-12-15T09:00:00Z",
      None,
    )
  assert booking.status == "prepared"
  assert string.contains(booking.disclaimer, "CarGoRuqsat")

  let assert Ok(booked) =
    store.confirm_border_ticket(app_store, booking.id, "CGR-KZ-2026-1215-9901")
  assert booked.status == "booked"
  assert booked.external_ticket_no == Some("CGR-KZ-2026-1215-9901")

  // Customs Brokers directory & shipment-linked request
  let cn_brokers = store.list_customs_brokers(app_store, "KZ-CN")
  assert cn_brokers != []
  let assert Ok(brk_req) =
    store.create_broker_request(
      app_store,
      "GRZ-2026-0842",
      "brk-demo-khorgos",
      "org-demo-carrier",
      Some("Оформление ДТ на импорт оборудования"),
    )
  assert brk_req.status == "requested"

  // Permits / Dozvols
  let assert Ok(prm) =
    store.create_permit(
      app_store,
      "org-demo-carrier",
      Some("GRZ-2026-0842"),
      "dozvol_transit",
      "KZ-CN",
      "DOZ-CN-2026-7711",
      "Комитет транспорта МИИР РК",
      "2027-06-30",
    )
  assert prm.status == "active"

  // Cargo Insurance Quote -> Active Policy with legal disclaimer
  let assert Ok(quote) =
    store.create_insurance_quote(
      app_store,
      "GRZ-2026-0842",
      "org-demo-carrier",
      "АО «Евразия»",
      "all_risks",
      15_000_000,
    )
  assert quote.status == "quoted"
  assert quote.premium_kzt == 33_000
  assert string.contains(quote.legal_disclaimer, "не означают")
  let assert Ok(active_pol) =
    store.activate_insurance_policy(app_store, quote.id)
  assert active_pol.status == "active_policy"
  assert active_pol.policy_number != None

  // GPS Sharing Toggle + Ping
  let assert Ok(#(True, Some(share_url))) =
    store.toggle_gps_sharing(app_store, "GRZ-2026-0842", True)
  assert string.starts_with(share_url, "/track/")
  let assert Ok(ping) =
    store.record_gps_ping(
      app_store,
      "GRZ-2026-0842",
      44.1501,
      80.4012,
      54.5,
      "driver_app",
      "Трасса Алматы — Хоргос, 12 км до ПП",
    )
  assert ping.speed_kmh == 54.5

  // SAFE Escrow progression: reserve -> confirm_delivery_and_release
  let assert Ok(released) =
    store.transition_safe_escrow(
      app_store,
      "GRZ-2026-0842",
      "confirm_delivery_and_release",
      150_000,
      None,
    )
  assert released.status == "released"

  // Full logistics bundle aggregates everything
  let assert Ok(bundle) =
    store.get_shipment_logistics_bundle(app_store, "GRZ-2026-0842")
  assert bundle.border_bookings != []
  assert bundle.broker_requests != []
  assert bundle.insurance_policies != []
  assert bundle.gps_pings != []
  assert bundle.required_permits != []
}

pub fn stage2_unified_card_edoc_chat_archive_crm_test() {
  let assert Ok(app_store) = store.start(None)

  // Generate Contract-Order on GRZ-2026-0842
  let assert Ok(doc) =
    store.generate_shipment_doc(
      app_store,
      "GRZ-2026-0842",
      "dogovor_zayavka",
      "usr-demo-carrier",
      "org-demo-carrier",
      "owner",
    )
  assert doc.eds_signed == False
  assert doc.retention_until == "2031-12-10"

  // Sign with NCALayer CMS & enable Legal Hold
  let assert Ok(signed) =
    store.sign_document_eds(
      app_store,
      doc.id,
      "Даурен Искаков",
      "000000000000",
      "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8A_DEMO_CMS_SIGNATURE",
    )
  assert signed.eds_signed == True

  let assert Ok(locked) = store.set_document_legal_hold(app_store, doc.id, True)
  assert locked.legal_hold == True

  // Send per-shipment chat message
  let assert Ok(#(msg, _, _)) =
    store.add_chat_message(
      app_store,
      "GRZ-2026-0842",
      "usr-demo-carrier",
      "Даурен Искаков",
      "Перевозчик",
      "text",
      "Договор подписан ЭЦП, выезжаем на погрузку.",
      Some(doc.id),
    )
  assert msg.attachment_doc_id == Some(doc.id)

  // Unified Shipment Card aggregates shipment + docs + chat + audit
  let assert Ok(card) = store.get_unified_card(app_store, "GRZ-2026-0842")
  assert card.shipment.code == "GRZ-2026-0842"
  assert card.documents != []
  assert card.messages != []
  assert card.audit_log != []

  // 5-year Archive search finds contract by code/title
  let found = store.search_archive(app_store, "0842", "contract")
  assert found != []

  // Internal Sales CRM: create lead, advance stage, log activity
  let assert Ok(lead) =
    store.add_crm_lead(
      app_store,
      NewCrmLeadInput(
        company_name: "ТОО «КазАгроТрейд»",
        bin_iin: Some("040240000122"),
        segment: "shipper",
        industry: "АПК и экспорт",
        contact_name: "Марат Сериков",
        phone: "+77015556677",
        email: None,
        manager_name: "Алия Нурпеисова",
        proposal_summary: Some("Экспорт зерна и масла в КНР"),
      ),
    )
  let assert Ok(won) = store.update_crm_stage(app_store, lead.id, "won")
  assert won.stage == "won"
  let assert Ok(act) =
    store.add_crm_activity(
      app_store,
      lead.id,
      "call",
      "Подтвердили пилот на 15 рейсов",
      "Алия Нурпеисова",
    )
  assert act.lead_id == lead.id
}

pub fn bidding_accept_ws_hub_and_confirmed_review_test() {
  let assert Ok(app_store) = store.start(None)
  let assert Ok(hub) = ws_hub.start()

  // Subscribe to real-time BEAM WS pub/sub hub
  let client_subj = process.new_subject()
  ws_hub.subscribe(hub, "org-demo-carrier", client_subj)

  // Place bid on cargo CRG-2026-0901 and accept it -> auto-creates Shipment Card
  let assert Ok(bid) =
    store.place_bid(
      app_store,
      NewBidInput(
        cargo_id: "019b04e8-7c10-7000-8000-000000000901",
        carrier_org_id: "org-demo-carrier",
        vehicle_id: Some("veh-demo-1"),
        driver_id: Some("drv-demo-1"),
        offered_price_kzt: 700_000,
        estimated_days: Some(3),
        comment: Some("Готовы подать Volvo FH 500"),
      ),
    )
  assert bid.status == "pending"

  let assert Ok(#(accepted_bid, created_ship)) =
    store.accept_bid(app_store, bid.id, "usr-demo-carrier", "org-demo-carrier")
  assert accepted_bid.status == "accepted"
  assert created_ship.stage == shipment.Agreed
  assert created_ship.platform_fee_kzt == 14_000
  assert created_ship.carrier_payout_kzt == 686_000

  // Publish notification and verify subscriber receives it immediately
  let ntf =
    PlatformNotification(
      id: "ntf-1",
      org_id: "org-demo-carrier",
      kind: "bid_accepted",
      title: "Ставка принята",
      body: created_ship.code,
      entity_id: Some(created_ship.code),
      created_at: "2026-12-10T15:00:00Z",
    )
  ws_hub.publish(hub, ntf)
  let assert Ok(received) = process.receive(client_subj, 500)
  assert received.entity_id == Some(created_ship.code)

  // Spec Section 16: review rejected while shipment is NOT yet delivered
  assert store.create_review(
      app_store,
      created_ship.id,
      "org-demo-carrier",
      5,
      Some("Рано"),
    )
    == Error(
      "Отзывы доступны только по подтверждённым сделкам (после доставки груза)",
    )

  // Review succeeds on delivered shipment GRZ-2026-0815 and blocks duplicate review
  let assert Ok(rev) =
    store.create_review(
      app_store,
      "019b04e8-7c10-7000-8000-000000000815",
      "org-demo-carrier",
      5,
      Some("Отличная доставка"),
    )
  assert rev.score == 5
  assert store.create_review(
      app_store,
      "019b04e8-7c10-7000-8000-000000000815",
      "org-demo-carrier",
      4,
      None,
    )
    == Error("Отзыв по этому рейсу уже оставлен")
}

pub fn seo_corridor_pages_and_driver_gps_test() {
  let assert Ok(app_store) = store.start(None)
  let cargos = store.list_cargos(app_store)
  let trucks = store.list_trucks(app_store)

  let html =
    seo.render_corridor_page("kz-cn", "https://gruz.kz", cargos, trucks)
  assert string.contains(html, "CarGoRuqsat")
  assert string.contains(html, "Казахстан — Китай")
  assert string.contains(html, "rel=\"canonical\"")

  let sitemap = seo.render_sitemap("https://gruz.kz")
  assert string.contains(sitemap, "https://gruz.kz/routes/kz-cn")
  assert string.contains(sitemap, "https://gruz.kz/routes/kz-ru")

  let assert Ok(updated) =
    store.update_shipment_gps(app_store, "GRZ-2026-0842", False)
  assert updated.gps_sharing_enabled == False

  let #(mode, ok) = store.health_check(app_store)
  assert mode == "memory_otp"
  assert ok == True
}

pub fn matching_and_backhaul_ranking_test() {
  let assert Ok(app_store) = store.start(None)
  let matches =
    store.match_backhaul(
      app_store,
      MatchCriteria(
        truck_city: "Москва",
        truck_body_type: "tent",
        truck_capacity_tons: 20.0,
        prefer_backhaul: True,
      ),
    )

  // Москва -> Астана (RU-KZ backhaul, exact body, within 50km) must rank #1 with score 100
  let assert [top, ..] = matches
  assert top.cargo.code == "CRG-2026-0902"
  assert top.match_score == 100
}

pub fn exchange_cargo_and_truck_publish_test() {
  let assert Ok(app_store) = store.start(None)
  let assert Ok(created_cargo) =
    store.add_cargo(
      app_store,
      NewCargoInput(
        shipper_org_id: "org-demo-carrier",
        origin_city: "Алматы",
        origin_address: Some("Промзона"),
        destination_city: "Урумчи",
        destination_address: None,
        corridor: "KZ-CN",
        load_date: "2026-12-15",
        cargo_name: "Металлоконструкции",
        weight_tons: 20.0,
        body_type: "tent",
        price_kzt: 880_000,
        payment_model: settlement.Safe,
        insurance_requested: True,
        notes: None,
      ),
    )
  assert created_cargo.corridor == "KZ-CN"

  let assert Ok(created_truck) =
    store.add_truck(
      app_store,
      NewTruckInput(
        carrier_org_id: "org-demo-carrier",
        vehicle_id: "veh-demo-1",
        location_city: "Астана",
        desired_directions: ["KZ-RU"],
        available_from: "2026-12-12",
        backhaul_ready: True,
      ),
    )
  assert created_truck.location_city == "Астана"
}

pub fn live_postgresql_18_postgis_integration_test() {
  // Runs against real PostgreSQL 18 + PostGIS 3.7 when DATABASE_URL is provided
  case envoy.get("DATABASE_URL") {
    Error(_) | Ok("") -> Nil
    Ok(url) -> {
      let assert Ok(Some(conn)) = pool.connect(Some(url))
      let assert Ok(app_store) = store.start(Some(conn))
      let unique_phone = "+7701" <> string.slice(security.random_id(""), 1, 7)
      // Use deterministic valid KZ BIN for test, cleaning up any prior run first
      let test_bin = "040240000122"
      let _ =
        pog.query(
          "DELETE FROM cargos WHERE shipper_org_id IN (SELECT id FROM organizations WHERE bin_iin = $1)",
        )
        |> pog.parameter(pog.text(test_bin))
        |> pog.execute(conn)
      let _ =
        pog.query(
          "DELETE FROM truck_availabilities WHERE carrier_org_id IN (SELECT id FROM organizations WHERE bin_iin = $1)",
        )
        |> pog.parameter(pog.text(test_bin))
        |> pog.execute(conn)
      let _ =
        pog.query(
          "DELETE FROM vehicles WHERE organization_id IN (SELECT id FROM organizations WHERE bin_iin = $1)",
        )
        |> pog.parameter(pog.text(test_bin))
        |> pog.execute(conn)
      let _ =
        pog.query(
          "DELETE FROM users WHERE organization_id IN (SELECT id FROM organizations WHERE bin_iin = $1)",
        )
        |> pog.parameter(pog.text(test_bin))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM organizations WHERE bin_iin = $1")
        |> pog.parameter(pog.text(test_bin))
        |> pog.execute(conn)

      let assert Ok(#(user, org)) =
        store.register(
          app_store,
          RegisterInput(
            legal_form: organization.Too,
            bin_iin: test_bin,
            company_name: "ТОО «PG18 Интеграция»",
            role_type: organization.DirectShipper,
            full_name: "Тест Постгрес",
            phone: unique_phone,
            email: None,
            password: "Password2026!",
          ),
        )
      assert user.organization_id == org.id

      let assert Ok(verified_org) =
        store.moderate_org(app_store, org.id, verification.Verified, None)
      assert verified_org.verification_status == verification.Verified

      let assert Ok(cargo) =
        store.add_cargo(
          app_store,
          NewCargoInput(
            shipper_org_id: org.id,
            origin_city: "Москва",
            origin_address: Some("Южные Врата"),
            destination_city: "Астана",
            destination_address: None,
            corridor: "RU-KZ",
            load_date: "2026-12-15",
            cargo_name: "Промышленное оборудование (PG18)",
            weight_tons: 19.0,
            body_type: "tent",
            price_kzt: 1_150_000,
            payment_model: settlement.Safe,
            insurance_requested: True,
            notes: None,
          ),
        )
      assert cargo.is_backhaul == True

      // PostGIS ST_Distance from Москва to Москва must be 0.0 km -> score 100!
      let matches =
        store.match_backhaul(
          app_store,
          MatchCriteria(
            truck_city: "Москва",
            truck_body_type: "tent",
            truck_capacity_tons: 20.0,
            prefer_backhaul: True,
          ),
        )
      let assert [best, ..] = matches
      assert best.cargo.id == cargo.id
      assert best.distance_to_origin_km == 0.0
      assert best.match_score == 100

      // Test live PostgreSQL 18 OTP challenge + revocable user_sessions rotation & revocation
      let otp_hash = security.hash_otp(unique_phone, "login", "654321", "s")
      let assert Ok(_) =
        store.create_otp(app_store, unique_phone, "sms", "login", otp_hash)
      assert store.verify_otp(app_store, unique_phone, "login", otp_hash)
        == Ok(Nil)

      let rt_a = security.sha256_hex("rt_a_" <> unique_phone)
      let rt_b = security.sha256_hex("rt_b_" <> unique_phone)
      let assert Ok(pg_sid) =
        store.create_session(app_store, user.id, rt_a, "PG18 Test Device")
      assert store.is_session_active(app_store, pg_sid) == True
      let assert Ok(#(rot_id, _, _)) =
        store.rotate_session(app_store, rt_a, rt_b)
      assert rot_id == pg_sid
      assert store.revoke_session(app_store, user.id, pg_sid) == Ok(Nil)
      assert store.is_session_active(app_store, pg_sid) == False

      // Test live PostgreSQL 18 bidding -> atomic accept -> shipment creation -> stage progression -> confirmed-deal review
      let assert Ok(pg_bid) =
        store.place_bid(
          app_store,
          NewBidInput(
            cargo_id: cargo.id,
            carrier_org_id: org.id,
            vehicle_id: None,
            driver_id: None,
            offered_price_kzt: 1_100_000,
            estimated_days: Some(4),
            comment: Some("PG18 live bid"),
          ),
        )
      let assert Ok(#(acc_bid, pg_ship)) =
        store.accept_bid(app_store, pg_bid.id, user.id, org.id)
      assert acc_bid.status == "accepted"
      assert pg_ship.stage == shipment.Agreed
      assert pg_ship.platform_fee_kzt == 22_000

      // Test live PostgreSQL 18 Stage 2: Contract generation + EDS signing + Legal Hold + Chat + FTS Archive + CRM
      let assert Ok(pg_doc) =
        store.generate_shipment_doc(
          app_store,
          pg_ship.code,
          "dogovor_zayavka",
          user.id,
          org.id,
          "owner",
        )
      let assert Ok(pg_signed) =
        store.sign_document_eds(
          app_store,
          pg_doc.id,
          "Тест Постгрес",
          test_bin,
          "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8A_PG18_CMS",
        )
      assert pg_signed.eds_signed == True
      let assert Ok(pg_locked) =
        store.set_document_legal_hold(app_store, pg_doc.id, True)
      assert pg_locked.legal_hold == True
      let assert Ok(#(_, _, _)) =
        store.add_chat_message(
          app_store,
          pg_ship.code,
          user.id,
          "Тест Постгрес",
          "owner",
          "text",
          "PG18 чат рейса работает!",
          Some(pg_doc.id),
        )
      let assert Ok(pg_card) = store.get_unified_card(app_store, pg_ship.code)
      assert pg_card.documents != []
      assert pg_card.messages != []
      let pg_archive = store.search_archive(app_store, pg_ship.code, "contract")
      assert pg_archive != []

      let assert Ok(pg_lead) =
        store.add_crm_lead(
          app_store,
          NewCrmLeadInput(
            company_name: "ТОО «PG18 CRM Тест»",
            bin_iin: Some(test_bin),
            segment: "shipper",
            industry: "Стройматериалы",
            contact_name: "Менеджер",
            phone: unique_phone,
            email: None,
            manager_name: "Тест",
            proposal_summary: Some("Пилот"),
          ),
        )
      let assert Ok(pg_lead_won) =
        store.update_crm_stage(app_store, pg_lead.id, "won")
      assert pg_lead_won.stage == "won"

      // Test live PostgreSQL 18 + PostGIS 3.7 Stage 3: Brokers, Permits, Insurance, PostGIS GPS Ping, SAFE Escrow
      let pg_brokers = store.list_customs_brokers(app_store, "KZ-CN")
      let assert [first_broker, ..] = pg_brokers
      let assert Ok(pg_brk_req) =
        store.create_broker_request(
          app_store,
          pg_ship.code,
          first_broker.id,
          org.id,
          Some("PG18 live broker request"),
        )
      assert pg_brk_req.status == "requested"

      let assert Ok(pg_prm) =
        store.create_permit(
          app_store,
          org.id,
          Some(pg_ship.code),
          "dozvol_bilateral",
          "KZ-CN",
          "PG18-DOZ-001",
          "МИИР РК",
          "2027-06-30",
        )
      assert pg_prm.permit_number == "PG18-DOZ-001"

      let assert Ok(pg_quote) =
        store.create_insurance_quote(
          app_store,
          pg_ship.code,
          org.id,
          "АО «Евразия»",
          "all_risks",
          12_000_000,
        )
      let assert Ok(pg_pol) =
        store.activate_insurance_policy(app_store, pg_quote.id)
      assert pg_pol.status == "active_policy"

      let assert Ok(pg_ping) =
        store.record_gps_ping(
          app_store,
          pg_ship.code,
          44.1422,
          80.3881,
          48.0,
          "driver_app",
          "ПП «Нур Жолы» — Хоргос (PG18 PostGIS)",
        )
      assert pg_ping.lat == 44.1422

      let assert Ok(pg_esc_res) =
        store.transition_safe_escrow(
          app_store,
          pg_ship.code,
          "reserve",
          200_000,
          None,
        )
      assert pg_esc_res.status == "reserved"
      let assert Ok(pg_esc_rel) =
        store.transition_safe_escrow(
          app_store,
          pg_ship.code,
          "confirm_delivery_and_release",
          200_000,
          None,
        )
      assert pg_esc_rel.status == "released"

      let assert Ok(pg_bundle) =
        store.get_shipment_logistics_bundle(app_store, pg_ship.code)
      assert pg_bundle.gps_pings != []
      assert pg_bundle.insurance_policies != []
      assert pg_bundle.broker_requests != []

      // Test live PostgreSQL 18 + PostGIS 3.7 Stage 4: Warehouse Slot, Roadside Services, Corporate Analytics
      let assert Ok(pg_slot) =
        store.create_warehouse_slot(
          app_store,
          org.id,
          "СВХ «PG18 Тест»",
          "Алматы",
          "Рампа №3",
          "2026-12-18",
          "10:00–12:00",
          Some(pg_ship.code),
        )
      assert pg_slot.status == "confirmed"
      let pg_roadside = store.list_roadside_services(app_store, "ALL", "KZ-CN")
      assert pg_roadside != []
      let pg_analytics = store.get_corporate_analytics(app_store, org.id)
      assert pg_analytics.total_shipments >= 1

      // Clean up test records so gruz_dev stays tidy
      let _ =
        pog.query("DELETE FROM warehouse_slots WHERE id = $1::uuid")
        |> pog.parameter(pog.text(pg_slot.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM safe_transactions WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM gps_pings WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM insurance_policies WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM intl_permits WHERE organization_id = $1::uuid")
        |> pog.parameter(pog.text(org.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM broker_requests WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM crm_leads WHERE id = $1::uuid")
        |> pog.parameter(pog.text(pg_lead.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM documents WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM shipment_messages WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM shipment_audit_log WHERE shipment_id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM shipments WHERE id = $1::uuid")
        |> pog.parameter(pog.text(pg_ship.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM cargo_bids WHERE cargo_id = $1::uuid")
        |> pog.parameter(pog.text(cargo.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM otp_challenges WHERE target = $1")
        |> pog.parameter(pog.text(unique_phone))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM cargos WHERE shipper_org_id = $1::uuid")
        |> pog.parameter(pog.text(org.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM users WHERE organization_id = $1::uuid")
        |> pog.parameter(pog.text(org.id))
        |> pog.execute(conn)
      let _ =
        pog.query("DELETE FROM organizations WHERE id = $1::uuid")
        |> pog.parameter(pog.text(org.id))
        |> pog.execute(conn)
      Nil
    }
  }
}
