import gleam/json
import gleeunit
import gruz/domain/settlement
import gruz/domain/shipment
import gruz/domain/verification
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn safe_commission_calculation_test() {
  // Spec Section 12.1 example: 500,000 KZT -> 10,000 KZT commission -> 490,000 KZT payout
  let res = settlement.calculate(settlement.Safe, 500_000)
  assert res.platform_fee_kzt == 10_000
  assert res.carrier_payout_kzt == 490_000

  // Minimum commission floor: 5,000 KZT (Spec 22.1)
  let small = settlement.calculate(settlement.Safe, 100_000)
  assert small.platform_fee_kzt == 5000
  assert small.carrier_payout_kzt == 95_000

  // Maximum commission cap: 100,000 KZT (Spec 22.1)
  let large = settlement.calculate(settlement.Safe, 8_000_000)
  assert large.platform_fee_kzt == 100_000
  assert large.carrier_payout_kzt == 7_900_000

  // FREE model: 0 KZT fee
  let free = settlement.calculate(settlement.Free, 500_000)
  assert free.platform_fee_kzt == 0
  assert free.carrier_payout_kzt == 500_000
}

pub fn shipment_lifecycle_transitions_test() {
  // International shipment must pass through BorderCrossing
  assert shipment.transition(shipment.Departed, shipment.BorderCrossing, True)
    == Ok(shipment.BorderCrossing)
  assert shipment.transition(shipment.BorderCrossing, shipment.InTransit, True)
    == Ok(shipment.InTransit)

  // Domestic shipment skips BorderCrossing
  assert shipment.transition(shipment.Departed, shipment.InTransit, False)
    == Ok(shipment.InTransit)
  assert shipment.transition(shipment.Departed, shipment.BorderCrossing, False)
    == Error(shipment.BorderStageNotApplicableForDomestic)

  // Cannot skip directly from Delivered to Paid without DocsClosed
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

pub fn cargo_fixture_contract_roundtrip_test() {
  let assert Ok(raw) =
    simplifile.read("../contracts/fixtures/cargo_sample.json")
  let assert Ok(cargo) = json.parse(raw, shipment.cargo_summary_decoder())
  assert cargo.code == "CRG-2026-0901"
  assert cargo.payment_model == settlement.Safe
  assert cargo.shipper_verification == verification.Verified

  let encoded =
    cargo
    |> shipment.cargo_summary_encoder
    |> json.to_string
  let assert Ok(reparsed) =
    json.parse(encoded, shipment.cargo_summary_decoder())
  assert reparsed == cargo
}

pub fn shipment_fixture_contract_roundtrip_test() {
  let assert Ok(raw) =
    simplifile.read("../contracts/fixtures/shipment_sample.json")
  let assert Ok(card) = json.parse(raw, shipment.shipment_summary_decoder())
  assert card.code == "GRZ-2026-0842"
  assert card.stage == shipment.BorderCrossing
  assert card.agreed_price_kzt - card.platform_fee_kzt
    == card.carrier_payout_kzt

  let encoded =
    card
    |> shipment.shipment_summary_encoder
    |> json.to_string
  let assert Ok(reparsed) =
    json.parse(encoded, shipment.shipment_summary_decoder())
  assert reparsed == card
}
