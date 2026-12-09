import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

import * as Schemas from "../src/Schemas.res.mjs";
import * as Domain from "../src/Domain.res.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fixturesDir = path.resolve(__dirname, "../../../contracts/fixtures");

test("cargo_sample.json conforms to @gruz/client-shared Sury schema", () => {
  const raw = fs.readFileSync(path.join(fixturesDir, "cargo_sample.json"), "utf8");
  const cargo = Schemas.parseCargoJson(raw);

  assert.equal(cargo.code, "CRG-2026-0901");
  assert.equal(cargo.payment_model, "SAFE");
  assert.equal(cargo.shipper_verification, "verified");
  assert.equal(Domain.verificationLabelRu(cargo.shipper_verification), "Проверен");
});

test("shipment_sample.json conforms to @gruz/client-shared Sury schema", () => {
  const raw = fs.readFileSync(path.join(fixturesDir, "shipment_sample.json"), "utf8");
  const shipment = Schemas.parseShipmentJson(raw);

  assert.equal(shipment.code, "GRZ-2026-0842");
  assert.equal(shipment.stage, "border_crossing");
  assert.equal(Domain.stageLabelRu(shipment.stage), "Проходит границу");
  assert.equal(
    shipment.agreed_price_kzt - shipment.platform_fee_kzt,
    shipment.carrier_payout_kzt
  );
});
