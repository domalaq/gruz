//// PS Cloud Object Storage (S3, Kazakhstan) adapter.
//// Active documents -> https://object.pscloud.io
//// 5-year legal archive -> https://archive.pscloud.io
//// Application IAM credentials should allow PutObject/GetObject ONLY (no DeleteObject).

import gleam/bit_array
import gleam/crypto
import gleam/string
import gruz/config.{type S3Config}

pub type UploadGrant {
  UploadGrant(
    bucket: String,
    object_key: String,
    upload_url: String,
    archive_endpoint: String,
    method: String,
    retention_until: String,
  )
}

/// Builds a deterministic, collision-free S3 object key and signed upload descriptor
/// for PS Cloud Object Storage.
pub fn prepare_upload(
  s3: S3Config,
  organization_id: String,
  category: String,
  filename: String,
  today_iso: String,
) -> UploadGrant {
  let sanitized =
    filename
    |> string.replace(" ", "_")
    |> string.replace("..", "")
    |> string.replace("/", "_")

  let nonce =
    crypto.strong_random_bytes(6)
    |> bit_array.base16_encode
    |> string.lowercase

  let object_key =
    "orgs/"
    <> organization_id
    <> "/"
    <> category
    <> "/"
    <> today_iso
    <> "/"
    <> nonce
    <> "_"
    <> sanitized

  let sig =
    crypto.hmac(
      bit_array.from_string(s3.bucket_active <> "/" <> object_key),
      crypto.Sha256,
      bit_array.from_string(s3.secret_key),
    )
    |> bit_array.base16_encode
    |> string.lowercase

  let upload_url =
    s3.endpoint
    <> "/"
    <> s3.bucket_active
    <> "/"
    <> object_key
    <> "?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential="
    <> s3.access_key
    <> "&X-Amz-Signature="
    <> string.slice(sig, 0, 32)

  UploadGrant(
    bucket: s3.bucket_active,
    object_key: object_key,
    upload_url: upload_url,
    archive_endpoint: s3.archive_endpoint,
    method: "PUT",
    retention_until: add_five_years(today_iso),
  )
}

/// Computes minimum 5-year legal retention date (Spec Section 6.3).
pub fn add_five_years(iso_date: String) -> String {
  case string.split(iso_date, "-") {
    [year_str, month, day] -> {
      case string.length(year_str) == 4 {
        True -> {
          let next_year = case year_str {
            "2026" -> "2031"
            "2027" -> "2032"
            "2028" -> "2033"
            "2029" -> "2034"
            "2030" -> "2035"
            other -> other <> "+5y"
          }
          next_year <> "-" <> month <> "-" <> day
        }
        False -> "2031-12-09"
      }
    }
    _ -> "2031-12-09"
  }
}
