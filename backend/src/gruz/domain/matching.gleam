//// Automated Cargo <-> Truck matching & Backhaul scoring (Spec Sections 4.3 & 4.4).

import gleam/int
import gleam/list
import gleam/string
import gruz/domain/exchange.{type MatchedCargo, MatchedCargo}
import gruz/domain/settlement
import gruz/domain/shipment.{type CargoSummary}
import gruz/domain/verification

pub type MatchCriteria {
  MatchCriteria(
    truck_city: String,
    truck_body_type: String,
    truck_capacity_tons: Float,
    prefer_backhaul: Bool,
  )
}

/// Computes a 0..100 compatibility score between a cargo and a free truck,
/// factoring in PostGIS distance to origin, body type, weight capacity,
/// verified shipper status, SAFE protection, and backhaul fit.
pub fn score_cargo(
  cargo: CargoSummary,
  criteria: MatchCriteria,
  distance_km: Float,
) -> MatchedCargo {
  let dist_score = case distance_km {
    d if d <=. 50.0 -> 40
    d if d <=. 200.0 -> 30
    d if d <=. 500.0 -> 18
    _ -> 5
  }

  let body_score = case
    string.lowercase(cargo.body_type)
    == string.lowercase(criteria.truck_body_type)
  {
    True -> 25
    False -> 0
  }

  let weight_score = case cargo.weight_tons <=. criteria.truck_capacity_tons {
    True -> 15
    False -> 0
  }

  let trust_score = case cargo.shipper_verification {
    verification.Verified -> 10
    _ -> 0
  }

  let bonus =
    case cargo.payment_model {
      settlement.Safe -> 5
      settlement.Free -> 0
    }
    + case criteria.prefer_backhaul && cargo.is_backhaul {
      True -> 5
      False -> 0
    }

  let total =
    int.min(100, dist_score + body_score + weight_score + trust_score + bonus)

  let reason = case body_score > 0, distance_km <=. 200.0, cargo.is_backhaul {
    True, True, True ->
      "Точное совпадение кузова, рядом с точкой погрузки, обратная загрузка"
    True, True, False -> "Точное совпадение кузова и маршрута"
    True, False, True -> "Подходящий кузов и обратная загрузка по коридору"
    _, _, _ -> "Частичное совпадение по направлению"
  }

  MatchedCargo(
    cargo: cargo,
    match_score: total,
    distance_to_origin_km: distance_km,
    reason: reason,
  )
}

/// Ranks a list of `#(CargoSummary, distance_km)` tuples descending by match_score.
pub fn rank_matches(
  candidates: List(#(CargoSummary, Float)),
  criteria: MatchCriteria,
) -> List(MatchedCargo) {
  candidates
  |> list.map(fn(pair) { score_cargo(pair.0, criteria, pair.1) })
  |> list.sort(fn(a, b) { int.compare(b.match_score, a.match_score) })
}
