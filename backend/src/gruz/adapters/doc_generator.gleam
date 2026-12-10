//// Automatic contract, order-application, and completion act (АВР) generator
//// with deterministic SHA-256 content fingerprinting and Typst JSON payload output
//// (Spec Section 6.1).

import gleam/int
import gleam/json
import gruz/adapters/ps_s3
import gruz/auth/security
import gruz/domain/settlement
import gruz/domain/shipment.{type ShipmentSummary}

pub type GeneratedDoc {
  GeneratedDoc(
    category: String,
    doc_type: String,
    doc_number: String,
    title: String,
    s3_key: String,
    sha256_hex: String,
    ocr_text: String,
    typst_input_json: String,
    retention_until: String,
  )
}

/// Auto-generates a Contract-Order (`dogovor_zayavka`) or Completion Act (`avr`)
/// using verified party details, route, and agreed SAFE/FREE breakdown.
pub fn generate(
  doc_kind: String,
  s: ShipmentSummary,
  shipper_name: String,
  shipper_bin: String,
  carrier_name: String,
  carrier_bin: String,
  today_iso: String,
) -> Result(GeneratedDoc, String) {
  case doc_kind {
    "dogovor_zayavka" | "avr" | "cmr_draft" -> {
      let #(category, prefix, title_base) = case doc_kind {
        "avr" -> #("tax", "AVR", "Акт выполненных работ (АВР)")
        "cmr_draft" -> #("transport", "CMR", "Международная накладная CMR")
        _ -> #("contract", "DZ", "Договор-заявка на перевозку")
      }
      let doc_number = prefix <> "-" <> s.code
      let title =
        title_base
        <> " №"
        <> doc_number
        <> " ("
        <> s.origin_city
        <> " → "
        <> s.destination_city
        <> ")"

      let typst_input_json =
        json.object([
          #("doc_number", json.string(doc_number)),
          #("date", json.string(today_iso)),
          #("shipment_code", json.string(s.code)),
          #("payment_model", json.string(settlement.to_string(s.payment_model))),
          #("shipper_name", json.string(shipper_name)),
          #("shipper_bin", json.string(shipper_bin)),
          #("carrier_name", json.string(carrier_name)),
          #("carrier_bin", json.string(carrier_bin)),
          #("origin_city", json.string(s.origin_city)),
          #("destination_city", json.string(s.destination_city)),
          #("agreed_price_kzt", json.string(int.to_string(s.agreed_price_kzt))),
          #("platform_fee_kzt", json.string(int.to_string(s.platform_fee_kzt))),
          #(
            "carrier_payout_kzt",
            json.string(int.to_string(s.carrier_payout_kzt)),
          ),
        ])
        |> json.to_string

      let ocr_text =
        title
        <> " "
        <> doc_number
        <> " "
        <> s.code
        <> " "
        <> shipper_name
        <> " БИН "
        <> shipper_bin
        <> " "
        <> carrier_name
        <> " БИН "
        <> carrier_bin
        <> " "
        <> s.origin_city
        <> " "
        <> s.destination_city
        <> " "
        <> int.to_string(s.agreed_price_kzt)

      let sha256_hex = security.sha256_hex(typst_input_json)
      let s3_key =
        "shipments/" <> s.code <> "/" <> category <> "/" <> doc_number <> ".pdf"

      Ok(GeneratedDoc(
        category:,
        doc_type: doc_kind,
        doc_number:,
        title:,
        s3_key:,
        sha256_hex:,
        ocr_text:,
        typst_input_json:,
        retention_until: ps_s3.add_five_years(today_iso),
      ))
    }
    _ ->
      Error(
        "Неподдерживаемый тип документа (доступны: dogovor_zayavka, avr, cmr_draft)",
      )
  }
}
