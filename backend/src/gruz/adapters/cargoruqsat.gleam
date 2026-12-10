import gleam/option.{type Option, Some}
import gleam/order
import gleam/string

pub const kz_cn_disclaimer =
  "CarGoRuqsat — казахстанская система электронной очереди на выезд из РК; требования китайской стороны и таможенные процедуры КНР оформляются отдельно. ГРУЗ.КОМ не хранит пароли и закрытые ключи ЭЦП."

pub type PrefillResult {
  PrefillResult(
    integration_mode: String,
    handoff_url: String,
    suggested_ticket_prefix: String,
    disclaimer: String,
  )
}

/// Validates driver document expiry against the requested crossing date
/// before preparing a CarGoRuqsat border queue slot (Spec Section 7.2 & 7.3).
pub fn prepare_booking(
  checkpoint: String,
  slot_at: String,
  driver_license_expires: String,
  driver_passport_expires: Option(String),
  tractor_plate: String,
) -> Result(PrefillResult, String) {
  let slot_date = string.slice(slot_at, 0, 10)
  let clean_cp = string.trim(checkpoint)
  case clean_cp == "" || string.length(slot_date) < 10 {
    True -> Error("Укажите пункт пропуска и дату/время слота CarGoRuqsat")
    False ->
      case string.compare(driver_license_expires, slot_date) {
        order.Lt ->
          Error(
            "Срок действия водительского удостоверения истекает до даты пересечения границы",
          )
        _ -> {
          let passport_expired = case driver_passport_expires {
            Some(pass_exp) -> string.compare(pass_exp, slot_date) == order.Lt
            _ -> False
          }
          case passport_expired {
            True ->
              Error(
                "Срок действия паспорта водителя истекает до даты пересечения границы",
              )
            False -> {
              let safe_plate = string.replace(tractor_plate, " ", "%20")
              let url =
                "https://cgr.qoldau.kz/ru/queue/new?plate="
                <> safe_plate
                <> "&date="
                <> slot_date
              Ok(PrefillResult(
                integration_mode: "handoff_prefill",
                handoff_url: url,
                suggested_ticket_prefix: "CGR-KZ-" <> slot_date,
                disclaimer: kz_cn_disclaimer,
              ))
            }
          }
        }
      }
  }
}
