import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

import * as Schemas from "../src/Schemas.res.mjs";
import * as Domain from "../src/Domain.res.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fixturesDir = path.resolve(__dirname, "../../../contracts/fixtures");

const readFixture = (name) => fs.readFileSync(path.join(fixturesDir, name), "utf8");

test("cargo_sample.json conforms to Sury schema", () => {
  const cargo = Schemas.parseCargoJson(readFixture("cargo_sample.json"));
  assert.equal(cargo.code, "CRG-2026-0901");
  assert.equal(cargo.payment_model, "SAFE");
  assert.equal(Domain.verificationLabelRu(cargo.shipper_verification), "Проверен");
});

test("shipment_sample.json conforms to Sury schema", () => {
  const shipment = Schemas.parseShipmentJson(readFixture("shipment_sample.json"));
  assert.equal(shipment.code, "GRZ-2026-0842");
  assert.equal(Domain.stageLabelRu(shipment.stage), "Проходит границу");
  assert.equal(shipment.agreed_price_kzt - shipment.platform_fee_kzt, shipment.carrier_payout_kzt);
});

test("auth_session_sample.json conforms to Sury schema", () => {
  const session = Schemas.parseAuthSessionJson(readFixture("auth_session_sample.json"));
  assert.equal(session.user.phone, "+77773194420");
  assert.equal(Domain.roleLabelRu(session.organization.role_type), "Транспортная компания");
  assert.equal(session.organization.verification_note, undefined);
});

test("vehicle_sample.json conforms to Sury schema", () => {
  const vehicle = Schemas.parseVehicleJson(readFixture("vehicle_sample.json"));
  assert.equal(vehicle.plate_number, "02 745 KZ 02");
  assert.deepEqual(vehicle.intl_permits, ["RU", "CN-C", "UZ"]);
});

test("driver_sample.json conforms to Sury schema", () => {
  const driver = Schemas.parseDriverJson(readFixture("driver_sample.json"));
  assert.equal(driver.iin, "860714301928");
  assert.equal(driver.passport_expires_at, "2031-11-20");
});

test("document_sample.json conforms to Sury schema", () => {
  const doc = Schemas.parseDocumentJson(readFixture("document_sample.json"));
  assert.equal(doc.s3_bucket, "gruz-active-docs");
  assert.equal(doc.retention_until, "2031-12-09");
  assert.equal(doc.eds_signed, true);
});

test("truck_sample.json conforms to Sury schema", () => {
  const trk = Schemas.parseTruckJson(readFixture("truck_sample.json"));
  assert.equal(trk.plate_number, "02 745 KZ 02");
  assert.equal(trk.backhaul_ready, true);
});

test("calendar_entry_sample.json conforms to Sury schema", () => {
  const cal = Schemas.parseCalendarEntryJson(readFixture("calendar_entry_sample.json"));
  assert.equal(cal.status, "free");
  assert.equal(cal.vehicle_id, "veh-demo-1");
});

test("user_session_sample.json conforms to Sury schema", () => {
  const ses = Schemas.parseUserSessionJson(readFixture("user_session_sample.json"));
  assert.equal(ses.device_label, "iPhone 15 • Driver App");
  assert.equal(ses.revoked, false);
});

test("bid_sample.json conforms to Sury schema", () => {
  const bid = Schemas.parseBidJson(readFixture("bid_sample.json"));
  assert.equal(bid.offered_price_kzt, 700000);
  assert.equal(bid.status, "pending");
});

test("review_sample.json conforms to Sury schema", () => {
  const rev = Schemas.parseReviewJson(readFixture("review_sample.json"));
  assert.equal(rev.score, 5);
  assert.equal(rev.dispute_status, "none");
});

test("notification_sample.json conforms to Sury schema", () => {
  const ntf = Schemas.parseNotificationJson(readFixture("notification_sample.json"));
  assert.equal(ntf.kind, "bid_accepted");
  assert.equal(ntf.entity_id, "GRZ-2026-0842");
});

test("chat_message_sample.json conforms to Sury schema", () => {
  const msg = Schemas.parseChatMessageJson(readFixture("chat_message_sample.json"));
  assert.equal(msg.sender_name, "Серик Нурланов");
  assert.equal(msg.message_kind, "text");
});

test("audit_event_sample.json conforms to Sury schema", () => {
  const ev = Schemas.parseAuditEventJson(readFixture("audit_event_sample.json"));
  assert.equal(ev.event_type, "document_signed_eds");
});

test("crm_lead_sample.json conforms to Sury schema", () => {
  const lead = Schemas.parseCrmLeadJson(readFixture("crm_lead_sample.json"));
  assert.equal(lead.company_name, "АО «КазМеталлПром»");
  assert.equal(lead.stage, "proposal_sent");
});

test("unified_card_sample.json conforms to Sury schema", () => {
  const card = Schemas.parseUnifiedCardJson(readFixture("unified_card_sample.json"));
  assert.equal(card.shipment.code, "GRZ-2026-0842");
  assert.equal(card.shipper_bin, "040240000122");
});

test("border_booking_sample.json conforms to Sury schema", () => {
  const b = Schemas.parseBorderBookingJson(readFixture("border_booking_sample.json"));
  assert.equal(b.shipment_code, "GRZ-2026-0842");
  assert.equal(b.external_ticket_no, "CGR-KZ-2026-1211-8841");
});

test("customs_broker_sample.json conforms to Sury schema", () => {
  const brk = Schemas.parseCustomsBrokerJson(readFixture("customs_broker_sample.json"));
  assert.equal(brk.bin_iin, "140540018291");
  assert.equal(brk.verified, true);
});

test("intl_permit_sample.json conforms to Sury schema", () => {
  const prm = Schemas.parseIntlPermitJson(readFixture("intl_permit_sample.json"));
  assert.equal(prm.corridor, "KZ-CN");
  assert.equal(Domain.permitKindLabelRu(prm.permit_kind), "Двусторонний дозвол");
});

test("insurance_policy_sample.json conforms to Sury schema", () => {
  const ins = Schemas.parseInsurancePolicyJson(readFixture("insurance_policy_sample.json"));
  assert.equal(ins.status, "active_policy");
  assert.equal(ins.premium_kzt, 33000);
});

test("safe_escrow_sample.json conforms to Sury schema", () => {
  const esc = Schemas.parseSafeEscrowJson(readFixture("safe_escrow_sample.json"));
  assert.equal(esc.status, "reserved");
  assert.equal(Domain.escrowStatusLabelRu(esc.status), "Средства зарезервированы (Эскроу)");
});

test("ai_parsed_cargo_sample.json conforms to Sury schema", () => {
  const ai = Schemas.parseAiParsedCargoJson(readFixture("ai_parsed_cargo_sample.json"));
  assert.equal(ai.origin_city, "Алматы");
  assert.equal(ai.destination_city, "Новосибирск");
  assert.equal(ai.corridor, "KZ-RU");
});

test("ai_price_estimate_sample.json conforms to Sury schema", () => {
  const est = Schemas.parseAiPriceEstimateJson(readFixture("ai_price_estimate_sample.json"));
  assert.equal(est.distance_km, 1680);
  assert.equal(est.recommended_kzt, 770000);
});

test("warehouse_slot_sample.json conforms to Sury schema", () => {
  const wh = Schemas.parseWarehouseSlotJson(readFixture("warehouse_slot_sample.json"));
  assert.equal(wh.city, "Алматы");
  assert.equal(wh.status, "confirmed");
});

test("roadside_service_sample.json conforms to Sury schema", () => {
  const rds = Schemas.parseRoadsideServiceJson(readFixture("roadside_service_sample.json"));
  assert.equal(rds.corridor, "KZ-CN");
  assert.equal(Domain.roadsideCategoryLabelRu(rds.category), "Стоянка TIR");
});

test("corporate_analytics_sample.json conforms to Sury schema", () => {
  const an = Schemas.parseCorporateAnalyticsJson(readFixture("corporate_analytics_sample.json"));
  assert.equal(an.total_shipments, 2);
  assert.equal(an.safe_share_pct, 100);
});
