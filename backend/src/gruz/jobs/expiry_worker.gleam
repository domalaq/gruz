//// Automated document expiry monitor & restriction logic (Spec Section 3.5).
//// Evaluates YYYY-MM-DD expiry dates and returns actions to warn users or lock expired docs.

import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gruz/domain/document.{
  type DocumentRecord, type ExpiryStatus, Expired, ExpiringSoon, Valid,
}

pub type ExpiryAlert {
  ExpiryAlert(
    document_id: String,
    organization_id: String,
    title: String,
    status: ExpiryStatus,
    restrict_usage: Bool,
  )
}

/// Evaluates expiry status against `today_iso` ("YYYY-MM-DD").
/// - `days_left <= 0` -> Expired (restricts usage in dispatch & CarGoRuqsat)
/// - `1..30` -> ExpiringSoon (triggers warning notification)
/// - `> 30` -> Valid
pub fn evaluate_expiry(
  today_iso: String,
  expires_at_iso: String,
) -> ExpiryStatus {
  case iso_to_approx_days(today_iso), iso_to_approx_days(expires_at_iso) {
    Ok(today), Ok(exp) -> {
      let diff = exp - today
      case diff <= 0 {
        True -> Expired
        False ->
          case diff <= 30 {
            True -> ExpiringSoon(days_left: diff)
            False -> Valid
          }
      }
    }
    _, _ -> Valid
  }
}

/// Scans a list of documents and produces actionable expiry alerts.
pub fn scan_documents(
  docs: List(DocumentRecord),
  today_iso: String,
) -> List(ExpiryAlert) {
  list.filter_map(docs, fn(doc) {
    case doc.expires_at {
      None -> Error(Nil)
      Some(exp) ->
        case evaluate_expiry(today_iso, exp) {
          Valid -> Error(Nil)
          ExpiringSoon(days) ->
            Ok(ExpiryAlert(
              document_id: doc.id,
              organization_id: doc.organization_id,
              title: doc.title,
              status: ExpiringSoon(days),
              restrict_usage: False,
            ))
          Expired ->
            Ok(ExpiryAlert(
              document_id: doc.id,
              organization_id: doc.organization_id,
              title: doc.title,
              status: Expired,
              restrict_usage: True,
            ))
        }
    }
  })
}

fn iso_to_approx_days(iso: String) -> Result(Int, Nil) {
  case string.split(iso, "-") {
    [y_s, m_s, d_s] -> {
      case int.parse(y_s), int.parse(m_s), int.parse(d_s) {
        Ok(y), Ok(m), Ok(d) -> Ok(y * 365 + m * 30 + d)
        _, _, _ -> Error(Nil)
      }
    }
    _ -> Error(Nil)
  }
}
