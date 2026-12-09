//// 5-Year Protected Electronic Document Archive models (Spec Sections 3.5 & 6).

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option}

pub type ExpiryStatus {
  Valid
  ExpiringSoon(days_left: Int)
  Expired
}

pub type DocumentRecord {
  DocumentRecord(
    id: String,
    organization_id: String,
    category: String,
    doc_type: String,
    title: String,
    s3_bucket: String,
    s3_key: String,
    mime_type: String,
    eds_signed: Bool,
    expires_at: Option(String),
    retention_until: String,
    legal_hold: Bool,
  )
}

pub fn document_encoder(doc: DocumentRecord) -> json.Json {
  json.object([
    #("id", json.string(doc.id)),
    #("organization_id", json.string(doc.organization_id)),
    #("category", json.string(doc.category)),
    #("doc_type", json.string(doc.doc_type)),
    #("title", json.string(doc.title)),
    #("s3_bucket", json.string(doc.s3_bucket)),
    #("s3_key", json.string(doc.s3_key)),
    #("mime_type", json.string(doc.mime_type)),
    #("eds_signed", json.bool(doc.eds_signed)),
    #("expires_at", json.nullable(doc.expires_at, json.string)),
    #("retention_until", json.string(doc.retention_until)),
    #("legal_hold", json.bool(doc.legal_hold)),
  ])
}

pub fn document_decoder() -> decode.Decoder(DocumentRecord) {
  use id <- decode.field("id", decode.string)
  use organization_id <- decode.field("organization_id", decode.string)
  use category <- decode.field("category", decode.string)
  use doc_type <- decode.field("doc_type", decode.string)
  use title <- decode.field("title", decode.string)
  use s3_bucket <- decode.field("s3_bucket", decode.string)
  use s3_key <- decode.field("s3_key", decode.string)
  use mime_type <- decode.field("mime_type", decode.string)
  use eds_signed <- decode.field("eds_signed", decode.bool)
  use expires_at <- decode.field("expires_at", decode.optional(decode.string))
  use retention_until <- decode.field("retention_until", decode.string)
  use legal_hold <- decode.field("legal_hold", decode.bool)
  decode.success(DocumentRecord(
    id:,
    organization_id:,
    category:,
    doc_type:,
    title:,
    s3_bucket:,
    s3_key:,
    mime_type:,
    eds_signed:,
    expires_at:,
    retention_until:,
    legal_hold:,
  ))
}
