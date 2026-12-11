import test from "node:test";
import assert from "node:assert/strict";
import * as DriverSession from "../src/DriverSession.res.mjs";

test("DriverSession toggles GPS sharing with privacy note", () => {
  const initial = {
    driverName: "Серик Нурланов",
    gpsSharingEnabled: true,
    activeShipment: undefined,
  };
  const paused = DriverSession.toggleGpsSharing(initial);
  assert.equal(paused.gpsSharingEnabled, false);
  assert.match(DriverSession.gpsPrivacyNote(paused.gpsSharingEnabled), /выключена водителем/);
  assert.match(DriverSession.gpsPrivacyNote(true), /отключить передачу/);
});

test("DriverSession computes valid next 1-tap driver stage action", () => {
  const fromBorder = DriverSession.nextDriverAction("border_crossing");
  assert.equal(fromBorder.targetStage, "in_transit");
  assert.match(fromBorder.labelRu, /В пути/);

  const fromUnloading = DriverSession.nextDriverAction("arrived_unloading");
  assert.equal(fromUnloading.targetStage, "delivered");
  assert.match(fromUnloading.labelRu, /POD/);

  const afterDelivered = DriverSession.nextDriverAction("delivered");
  assert.equal(afterDelivered, undefined);
});

test("DriverSession generates clean POD / CMR filenames", () => {
  assert.equal(
    DriverSession.podFilenameForShipment("GRZ-2026-0842", "cmr_photo"),
    "GRZ-2026-0842_CMR_signed.jpg",
  );
  assert.equal(
    DriverSession.podFilenameForShipment("GRZ-2026-0842", "pod_photo"),
    "GRZ-2026-0842_POD_delivery.jpg",
  );
});
