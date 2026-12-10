import gleam/float
import gleam/int
import gleam/string

pub const insurance_legal_disclaimer =
  "Отметка о страховании и предварительный расчёт не означают, что груз застрахован. Полис действует только после согласования страховщиком, оплаты премии и выпуска полиса."

pub type InsuranceQuote {
  InsuranceQuote(
    insurer_name: String,
    coverage_type: String,
    cargo_value_kzt: Int,
    premium_kzt: Int,
    legal_disclaimer: String,
  )
}

/// Calculates a preliminary cargo insurance premium (Spec Section 9).
pub fn calculate_quote(
  insurer_name: String,
  coverage_type: String,
  cargo_value_kzt: Int,
) -> Result(InsuranceQuote, String) {
  case cargo_value_kzt <= 0 {
    True -> Error("Укажите объявленную стоимость груза больше 0 ₸")
    False -> {
      let rate = case coverage_type {
        "named_perils" -> 0.0014
        _ -> 0.0022
      }
      let raw = float.round(int.to_float(cargo_value_kzt) *. rate)
      let premium = case raw < 15_000 {
        True -> 15_000
        False -> raw
      }
      let clean_insurer = case string.trim(insurer_name) {
        "" -> "АО «Евразия»"
        other -> other
      }
      Ok(InsuranceQuote(
        insurer_name: clean_insurer,
        coverage_type: case coverage_type {
          "named_perils" -> "named_perils"
          _ -> "all_risks"
        },
        cargo_value_kzt:,
        premium_kzt: premium,
        legal_disclaimer: insurance_legal_disclaimer,
      ))
    }
  }
}

/// Explains required permits & dozvols for each international corridor (Spec Section 8.3).
pub fn required_permits_for_corridor(corridor: String) -> List(String) {
  case string.uppercase(string.trim(corridor)) {
    "KZ-CN" | "CN-KZ" -> [
      "Талон электронной очереди CarGoRuqsat (выезд из РК)",
      "Казахстанско-китайский дозвол категории C (двусторонний/транзитный)",
      "Международная накладная CMR и таможенная декларация (ДТ)",
      "Виза водителя КНР / карточка допуска к международным перевозкам",
    ]
    "KZ-RU" | "RU-KZ" -> [
      "Международная накладная CMR и СНТ (ЕАЭС)",
      "Карточка допуска перевозчика к международным перевозкам",
      "При негабарите или ADR — специальное разрешение по маршруту ЕАЭС",
    ]
    "KZ-UZ" | "UZ-KZ" -> [
      "Двусторонний дозвол РК — РУз",
      "Международная накладная CMR / книжка МДП (TIR Carnet)",
      "Фитосанитарный / ветеринарный сертификат (для сельхозгрузов)",
    ]
    "KZ-EU" | "EU-KZ" -> [
      "Многосторонний дозвол ЕКМТ / двусторонние дозволы по транзитным странам",
      "Книжка МДП (TIR Carnet) и международная накладная CMR",
      "Страхование ответственности перевозчика CMR (ОСГПО/CMR)",
    ]
    _ -> [
      "Товарно-транспортная накладная (ТТН) и СНТ (при подакцизных/перечневых товарах)",
      "Договор-заявка на внутреннюю перевозку по РК",
    ]
  }
}
