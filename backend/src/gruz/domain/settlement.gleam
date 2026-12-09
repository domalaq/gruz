//// SAFE vs FREE settlement model and platform fee math (Spec Sections 12 & 22.1).

import gleam/dynamic/decode
import gleam/int

pub type PaymentModel {
  Safe
  Free
}

pub type SettlementBreakdown {
  SettlementBreakdown(
    model: PaymentModel,
    agreed_price_kzt: Int,
    platform_fee_kzt: Int,
    carrier_payout_kzt: Int,
  )
}

pub fn to_string(model: PaymentModel) -> String {
  case model {
    Safe -> "SAFE"
    Free -> "FREE"
  }
}

pub fn from_string(value: String) -> Result(PaymentModel, Nil) {
  case value {
    "SAFE" -> Ok(Safe)
    "FREE" -> Ok(Free)
    _ -> Error(Nil)
  }
}

pub fn decoder() -> decode.Decoder(PaymentModel) {
  use raw <- decode.then(decode.string)
  case from_string(raw) {
    Ok(model) -> decode.success(model)
    Error(Nil) -> decode.failure(Safe, "PaymentModel")
  }
}

/// Calculates platform commission in KZT:
/// - FREE model: 0 KZT platform escrow fee
/// - SAFE model: 2% rounded to nearest 1,000 KZT, clamped to [5,000 .. 100,000] KZT (Spec 22.1)
pub fn calculate(
  model: PaymentModel,
  agreed_price_kzt: Int,
) -> SettlementBreakdown {
  let price = int.max(0, agreed_price_kzt)
  let fee = case model, price {
    Free, _ -> 0
    Safe, 0 -> 0
    Safe, p -> {
      let two_pct = { p * 2 } / 100
      let rounded = { { two_pct + 500 } / 1000 } * 1000
      rounded
      |> int.max(5000)
      |> int.min(100_000)
      |> int.min(p)
    }
  }
  SettlementBreakdown(
    model: model,
    agreed_price_kzt: price,
    platform_fee_kzt: fee,
    carrier_payout_kzt: price - fee,
  )
}
