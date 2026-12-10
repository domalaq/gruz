//// Stage 2 PostgreSQL 18 repository: Unified Shipment Card, Per-Shipment Chat,
//// Auto-generated E-Docs & EDS signing, 5-Year FTS Archive Search, Legal Hold, and Sales CRM.

import gleam/dynamic/decode
import gleam/option.{type Option}
import gleam/result
import gleam/string
import gruz/adapters/doc_generator
import gruz/adapters/eds_verifier
import gruz/db/pg_repo
import gruz/domain/document.{type DocumentRecord, DocumentRecord}
import gruz/domain/settlement
import gruz/domain/shipment.{ShipmentSummary}
import gruz/domain/stage2.{
  type ArchiveEntry, type AuditEvent, type ChatMessage, type CrmActivity,
  type CrmLead, type UnifiedShipmentCard, ArchiveEntry, AuditEvent, ChatMessage,
  CrmActivity, CrmLead, UnifiedShipmentCard,
}
import pog

pub type NewCrmLeadInput {
  NewCrmLeadInput(
    company_name: String,
    bin_iin: Option(String),
    segment: String,
    industry: String,
    contact_name: String,
    phone: String,
    email: Option(String),
    manager_name: String,
    proposal_summary: Option(String),
  )
}

pub fn get_unified_card(
  conn: pog.Connection,
  code: String,
) -> Result(UnifiedShipmentCard, String) {
  let ship_sql =
    "SELECT s.id::text, s.code,
            coalesce(c.origin_city, 'Алматы'), coalesce(c.destination_city, 'Астана'),
            s.stage, s.payment_model, s.agreed_price_kzt::int8, s.platform_fee_kzt::int8,
            s.carrier_payout_kzt::int8, s.gps_sharing_enabled,
            sh.name, coalesce(sh.bin_iin, ''), cr.name, coalesce(cr.bin_iin, '')
     FROM shipments s
     LEFT JOIN cargos c ON c.id = s.cargo_id
     JOIN organizations sh ON sh.id = s.shipper_org_id
     JOIN organizations cr ON cr.id = s.carrier_org_id
     WHERE s.code = $1
     LIMIT 1"

  let dec = {
    use id <- decode.field(0, decode.string)
    use code_r <- decode.field(1, decode.string)
    use origin_city <- decode.field(2, decode.string)
    use destination_city <- decode.field(3, decode.string)
    use stage_s <- decode.field(4, decode.string)
    use pay_s <- decode.field(5, decode.string)
    use agreed_price_kzt <- decode.field(6, decode.int)
    use platform_fee_kzt <- decode.field(7, decode.int)
    use carrier_payout_kzt <- decode.field(8, decode.int)
    use gps_sharing_enabled <- decode.field(9, decode.bool)
    use shipper_name <- decode.field(10, decode.string)
    use shipper_bin <- decode.field(11, decode.string)
    use carrier_name <- decode.field(12, decode.string)
    use carrier_bin <- decode.field(13, decode.string)
    decode.success(#(
      ShipmentSummary(
        id:,
        code: code_r,
        origin_city:,
        destination_city:,
        stage: result.unwrap(
          shipment.stage_from_string(stage_s),
          shipment.Agreed,
        ),
        payment_model: result.unwrap(
          settlement.from_string(pay_s),
          settlement.Safe,
        ),
        agreed_price_kzt:,
        platform_fee_kzt:,
        carrier_payout_kzt:,
        gps_sharing_enabled:,
      ),
      shipper_name,
      shipper_bin,
      carrier_name,
      carrier_bin,
    ))
  }

  case
    pog.query(ship_sql)
    |> pog.parameter(pog.text(code))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(ship, sh_name, sh_bin, cr_name, cr_bin), ..])) -> {
      let docs = list_shipment_documents(conn, ship.id)
      let msgs = list_chat_messages(conn, ship.id)
      let audit = list_audit_events(conn, ship.id)
      let reviews = pg_repo.list_reviews_for_shipment(conn, ship.id)
      Ok(UnifiedShipmentCard(
        shipment: ship,
        shipper_name: sh_name,
        shipper_bin: sh_bin,
        carrier_name: cr_name,
        carrier_bin: cr_bin,
        documents: docs,
        messages: msgs,
        audit_log: audit,
        reviews:,
      ))
    }
    Ok(_) -> Error("Карточка перевозки не найдена")
    Error(_) -> Error("Ошибка чтения карточки перевозки из PostgreSQL")
  }
}

pub fn list_shipment_documents(
  conn: pog.Connection,
  shipment_id: String,
) -> List(DocumentRecord) {
  let sql =
    "SELECT id::text, coalesce(organization_id::text, ''), category, doc_type, title,
            s3_bucket, s3_key, mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold
     FROM documents
     WHERE shipment_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(shipment_id))
    |> pog.returning(doc_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn list_chat_messages(
  conn: pog.Connection,
  shipment_id: String,
) -> List(ChatMessage) {
  let sql =
    "SELECT m.id::text, m.shipment_id::text, coalesce(u.full_name, m.sender_role_label),
            m.sender_role_label, m.message_kind, coalesce(m.body, ''),
            m.attachment_doc_id::text, m.created_at::text
     FROM shipment_messages m
     LEFT JOIN users u ON u.id = m.sender_user_id
     WHERE m.shipment_id = $1::uuid
     ORDER BY m.created_at ASC
     LIMIT 200"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(shipment_id))
    |> pog.returning(chat_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn add_chat_message(
  conn: pog.Connection,
  code: String,
  sender_user_id: String,
  sender_name: String,
  sender_role_label: String,
  message_kind: String,
  body: String,
  attachment_doc_id: Option(String),
) -> Result(#(ChatMessage, String, String), String) {
  let find_sql =
    "SELECT id::text, shipper_org_id::text, carrier_org_id::text
     FROM shipments WHERE code = $1 LIMIT 1"
  let find_dec = {
    use sid <- decode.field(0, decode.string)
    use sh <- decode.field(1, decode.string)
    use cr <- decode.field(2, decode.string)
    decode.success(#(sid, sh, cr))
  }

  case
    pog.query(find_sql)
    |> pog.parameter(pog.text(code))
    |> pog.returning(find_dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [#(sid, sh, cr), ..])) -> {
      let ins_sql =
        "INSERT INTO shipment_messages (
           shipment_id, sender_user_id, sender_role_label, message_kind, body, attachment_doc_id
         ) VALUES ($1::uuid, $2::uuid, $3, $4, $5, $6::text::uuid)
         RETURNING id::text, shipment_id::text, $7::text, sender_role_label,
                   message_kind, coalesce(body, ''), attachment_doc_id::text, created_at::text"
      case
        pog.query(ins_sql)
        |> pog.parameter(pog.text(sid))
        |> pog.parameter(pog.text(sender_user_id))
        |> pog.parameter(pog.text(sender_role_label))
        |> pog.parameter(pog.text(message_kind))
        |> pog.parameter(pog.text(body))
        |> pog.parameter(pog.nullable(pog.text, attachment_doc_id))
        |> pog.parameter(pog.text(sender_name))
        |> pog.returning(chat_decoder())
        |> pog.execute(conn)
      {
        Ok(pog.Returned(_, [msg, ..])) -> Ok(#(msg, sh, cr))
        _ -> Error("Не удалось отправить сообщение в чат рейса")
      }
    }
    _ -> Error("Рейс не найден")
  }
}

pub fn generate_shipment_document(
  conn: pog.Connection,
  code: String,
  doc_kind: String,
  actor_user_id: String,
  actor_org_id: String,
  actor_label: String,
) -> Result(DocumentRecord, String) {
  use card <- result.try(get_unified_card(conn, code))
  use gen <- result.try(doc_generator.generate(
    doc_kind,
    card.shipment,
    card.shipper_name,
    card.shipper_bin,
    card.carrier_name,
    card.carrier_bin,
    "2026-12-10",
  ))

  let ins_sql =
    "INSERT INTO documents (
       category, doc_type, doc_number, title, organization_id, shipment_id,
       s3_bucket, s3_key, sha256_hex, mime_type, size_bytes, ocr_text,
       eds_signed, retention_until, legal_hold, uploaded_by
     ) VALUES (
       $1, $2, $3, $4, $5::uuid, $6::uuid,
       'gruz-legal-archive-5y', $7, $8, 'application/pdf', 24576, $9,
       false, $10::text::date, false, $11::uuid
     )
     RETURNING id::text, coalesce(organization_id::text, ''), category, doc_type, title,
               s3_bucket, s3_key, mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold"

  case
    pog.query(ins_sql)
    |> pog.parameter(pog.text(gen.category))
    |> pog.parameter(pog.text(gen.doc_type))
    |> pog.parameter(pog.text(gen.doc_number))
    |> pog.parameter(pog.text(gen.title))
    |> pog.parameter(pog.text(actor_org_id))
    |> pog.parameter(pog.text(card.shipment.id))
    |> pog.parameter(pog.text(gen.s3_key))
    |> pog.parameter(pog.text(gen.sha256_hex))
    |> pog.parameter(pog.text(gen.ocr_text))
    |> pog.parameter(pog.text(gen.retention_until))
    |> pog.parameter(pog.text(actor_user_id))
    |> pog.returning(doc_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_user_id, actor_label, event_type, payload)
           VALUES ($1::uuid, $2::uuid, $3, 'document_generated', jsonb_build_object('title', $4::text))",
        )
        |> pog.parameter(pog.text(card.shipment.id))
        |> pog.parameter(pog.text(actor_user_id))
        |> pog.parameter(pog.text(actor_label))
        |> pog.parameter(pog.text(created.title))
        |> pog.execute(conn)
      Ok(created)
    }
    _ -> Error("Не удалось сформировать документ")
  }
}

pub fn sign_document_eds(
  conn: pog.Connection,
  doc_id: String,
  signer_name: String,
  signer_bin: String,
  cms_b64: String,
) -> Result(DocumentRecord, String) {
  use verified <- result.try(eds_verifier.verify_cms_signature(
    cms_b64,
    signer_name,
    signer_bin,
    "2026-12-10",
  ))
  let meta_json = eds_verifier.eds_meta_json(verified)

  let sql =
    "UPDATE documents
     SET eds_signed = true, eds_meta = $2::text::jsonb
     WHERE id = $1::uuid
     RETURNING id::text, coalesce(organization_id::text, ''), category, doc_type, title,
               s3_bucket, s3_key, mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(doc_id))
    |> pog.parameter(pog.text(meta_json))
    |> pog.returning(doc_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [updated, ..])) -> {
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           SELECT shipment_id, $2, 'document_signed_eds', jsonb_build_object('title', $3::text)
           FROM documents WHERE id = $1::uuid AND shipment_id IS NOT NULL",
        )
        |> pog.parameter(pog.text(doc_id))
        |> pog.parameter(pog.text(signer_name))
        |> pog.parameter(pog.text(updated.title))
        |> pog.execute(conn)
      Ok(updated)
    }
    _ -> Error("Документ не найден")
  }
}

pub fn set_document_legal_hold(
  conn: pog.Connection,
  doc_id: String,
  hold: Bool,
) -> Result(DocumentRecord, String) {
  let sql =
    "UPDATE documents
     SET legal_hold = $2
     WHERE id = $1::uuid
     RETURNING id::text, coalesce(organization_id::text, ''), category, doc_type, title,
               s3_bucket, s3_key, mime_type, eds_signed, expires_at::text, retention_until::text, legal_hold"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(doc_id))
    |> pog.parameter(pog.bool(hold))
    |> pog.returning(doc_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [updated, ..])) -> {
      let label = case hold {
        True -> "Активирован Legal Hold: " <> updated.title
        False -> "Снят Legal Hold: " <> updated.title
      }
      let _ =
        pog.query(
          "INSERT INTO shipment_audit_log (shipment_id, actor_label, event_type, payload)
           SELECT shipment_id, 'Архив 5 лет', 'document_legal_hold', jsonb_build_object('title', $2::text)
           FROM documents WHERE id = $1::uuid AND shipment_id IS NOT NULL",
        )
        |> pog.parameter(pog.text(doc_id))
        |> pog.parameter(pog.text(label))
        |> pog.execute(conn)
      Ok(updated)
    }
    _ -> Error("Документ не найден")
  }
}

/// Searches the 5-year electronic archive across BIN, company name, contract/CMR #,
/// shipment code, route, and Russian OCR full-text index (Spec Section 6.5).
pub fn search_archive(
  conn: pog.Connection,
  query_text: String,
  category: String,
) -> List(ArchiveEntry) {
  let clean_q = string.trim(query_text)
  let pattern = "%" <> clean_q <> "%"
  let sql =
    "SELECT d.id::text, coalesce(d.organization_id::text, ''), d.category, d.doc_type, d.title,
            d.s3_bucket, d.s3_key, d.mime_type, d.eds_signed, d.expires_at::text,
            d.retention_until::text, d.legal_hold,
            s.code, coalesce(o.name, ''), coalesce(o.bin_iin, ''),
            CASE WHEN c.origin_city IS NOT NULL THEN c.origin_city || ' → ' || c.destination_city ELSE NULL END
     FROM documents d
     LEFT JOIN organizations o ON o.id = d.organization_id
     LEFT JOIN shipments s ON s.id = d.shipment_id
     LEFT JOIN cargos c ON c.id = s.cargo_id
     WHERE ($2 = '' OR $2 = 'ALL' OR d.category = $2)
       AND (
         $1 = ''
         OR d.title ILIKE $3
         OR coalesce(d.doc_number, '') ILIKE $3
         OR coalesce(d.ocr_text, '') ILIKE $3
         OR coalesce(o.bin_iin, '') ILIKE $3
         OR coalesce(o.name, '') ILIKE $3
         OR coalesce(s.code, '') ILIKE $3
         OR to_tsvector('russian', coalesce(d.title,'') || ' ' || coalesce(d.doc_number,'') || ' ' || coalesce(d.ocr_text,''))
            @@ plainto_tsquery('russian', $1)
       )
     ORDER BY d.created_at DESC
     LIMIT 100"

  let dec = {
    use id <- decode.field(0, decode.string)
    use org_id <- decode.field(1, decode.string)
    use cat <- decode.field(2, decode.string)
    use doc_type <- decode.field(3, decode.string)
    use title <- decode.field(4, decode.string)
    use s3_bucket <- decode.field(5, decode.string)
    use s3_key <- decode.field(6, decode.string)
    use mime_type <- decode.field(7, decode.string)
    use eds_signed <- decode.field(8, decode.bool)
    use expires_at <- decode.field(9, decode.optional(decode.string))
    use retention_until <- decode.field(10, decode.string)
    use legal_hold <- decode.field(11, decode.bool)
    use shipment_code <- decode.field(12, decode.optional(decode.string))
    use org_name <- decode.field(13, decode.string)
    use org_bin <- decode.field(14, decode.string)
    use route_label <- decode.field(15, decode.optional(decode.string))
    decode.success(ArchiveEntry(
      document: DocumentRecord(
        id:,
        organization_id: org_id,
        category: cat,
        doc_type:,
        title:,
        s3_bucket:,
        s3_key:,
        mime_type:,
        eds_signed:,
        expires_at:,
        retention_until:,
        legal_hold:,
      ),
      shipment_code:,
      org_name:,
      org_bin:,
      route_label:,
    ))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(clean_q))
    |> pog.parameter(pog.text(category))
    |> pog.parameter(pog.text(pattern))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn list_audit_events(
  conn: pog.Connection,
  shipment_id: String,
) -> List(AuditEvent) {
  let sql =
    "SELECT id::int8, shipment_id::text, actor_label, event_type,
            coalesce(payload->>'title', event_type), created_at::text
     FROM shipment_audit_log
     WHERE shipment_id = $1::uuid
     ORDER BY created_at DESC
     LIMIT 100"

  let dec = {
    use id <- decode.field(0, decode.int)
    use sid <- decode.field(1, decode.string)
    use actor_label <- decode.field(2, decode.string)
    use event_type <- decode.field(3, decode.string)
    use summary <- decode.field(4, decode.string)
    use created_at <- decode.field(5, decode.string)
    decode.success(AuditEvent(
      id:,
      shipment_id: sid,
      actor_label:,
      event_type:,
      summary:,
      created_at:,
    ))
  }

  case
    pog.query(sql)
    |> pog.parameter(pog.text(shipment_id))
    |> pog.returning(dec)
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

// =========================================================================
// INTERNAL SALES CRM (Spec Section 24)
// =========================================================================

pub fn list_crm_leads(conn: pog.Connection) -> List(CrmLead) {
  let sql =
    "SELECT id::text, company_name, bin_iin, segment, industry, contact_name, phone,
            email, stage, manager_name, proposal_summary, next_action_at::text, created_at::text
     FROM crm_leads
     ORDER BY created_at DESC
     LIMIT 100"

  case
    pog.query(sql)
    |> pog.returning(crm_lead_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_crm_lead(
  conn: pog.Connection,
  input: NewCrmLeadInput,
) -> Result(CrmLead, String) {
  let sql =
    "INSERT INTO crm_leads (
       company_name, bin_iin, segment, industry, contact_name, phone, email,
       stage, manager_name, proposal_summary
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, 'new', $8, $9)
     RETURNING id::text, company_name, bin_iin, segment, industry, contact_name, phone,
               email, stage, manager_name, proposal_summary, next_action_at::text, created_at::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(input.company_name))
    |> pog.parameter(pog.nullable(pog.text, input.bin_iin))
    |> pog.parameter(pog.text(input.segment))
    |> pog.parameter(pog.text(input.industry))
    |> pog.parameter(pog.text(input.contact_name))
    |> pog.parameter(pog.text(input.phone))
    |> pog.parameter(pog.nullable(pog.text, input.email))
    |> pog.parameter(pog.text(input.manager_name))
    |> pog.parameter(pog.nullable(pog.text, input.proposal_summary))
    |> pog.returning(crm_lead_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    _ -> Error("Не удалось создать карточку клиента в CRM")
  }
}

pub fn update_crm_lead_stage(
  conn: pog.Connection,
  lead_id: String,
  stage: String,
) -> Result(CrmLead, String) {
  let sql =
    "UPDATE crm_leads SET stage = $2, updated_at = now()
     WHERE id = $1::uuid
     RETURNING id::text, company_name, bin_iin, segment, industry, contact_name, phone,
               email, stage, manager_name, proposal_summary, next_action_at::text, created_at::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(lead_id))
    |> pog.parameter(pog.text(stage))
    |> pog.returning(crm_lead_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [updated, ..])) -> Ok(updated)
    _ -> Error("Клиент в CRM не найден")
  }
}

pub fn list_crm_activities(
  conn: pog.Connection,
  lead_id: String,
) -> List(CrmActivity) {
  let sql =
    "SELECT id::text, lead_id::text, activity_kind, body, actor_name, created_at::text
     FROM crm_activities
     WHERE lead_id = $1::uuid
     ORDER BY created_at DESC"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(lead_id))
    |> pog.returning(crm_activity_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, rows)) -> rows
    Error(_) -> []
  }
}

pub fn insert_crm_activity(
  conn: pog.Connection,
  lead_id: String,
  activity_kind: String,
  body: String,
  actor_name: String,
) -> Result(CrmActivity, String) {
  let sql =
    "INSERT INTO crm_activities (lead_id, activity_kind, body, actor_name)
     VALUES ($1::uuid, $2, $3, $4)
     RETURNING id::text, lead_id::text, activity_kind, body, actor_name, created_at::text"

  case
    pog.query(sql)
    |> pog.parameter(pog.text(lead_id))
    |> pog.parameter(pog.text(activity_kind))
    |> pog.parameter(pog.text(body))
    |> pog.parameter(pog.text(actor_name))
    |> pog.returning(crm_activity_decoder())
    |> pog.execute(conn)
  {
    Ok(pog.Returned(_, [created, ..])) -> Ok(created)
    _ -> Error("Не удалось добавить запись переговоров в CRM")
  }
}

fn doc_decoder() -> decode.Decoder(DocumentRecord) {
  use id <- decode.field(0, decode.string)
  use organization_id <- decode.field(1, decode.string)
  use category <- decode.field(2, decode.string)
  use doc_type <- decode.field(3, decode.string)
  use title <- decode.field(4, decode.string)
  use s3_bucket <- decode.field(5, decode.string)
  use s3_key <- decode.field(6, decode.string)
  use mime_type <- decode.field(7, decode.string)
  use eds_signed <- decode.field(8, decode.bool)
  use expires_at <- decode.field(9, decode.optional(decode.string))
  use retention_until <- decode.field(10, decode.string)
  use legal_hold <- decode.field(11, decode.bool)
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

fn chat_decoder() -> decode.Decoder(ChatMessage) {
  use id <- decode.field(0, decode.string)
  use shipment_id <- decode.field(1, decode.string)
  use sender_name <- decode.field(2, decode.string)
  use sender_role_label <- decode.field(3, decode.string)
  use message_kind <- decode.field(4, decode.string)
  use body <- decode.field(5, decode.string)
  use attachment_doc_id <- decode.field(6, decode.optional(decode.string))
  use created_at <- decode.field(7, decode.string)
  decode.success(ChatMessage(
    id:,
    shipment_id:,
    sender_name:,
    sender_role_label:,
    message_kind:,
    body:,
    attachment_doc_id:,
    created_at:,
  ))
}

fn crm_lead_decoder() -> decode.Decoder(CrmLead) {
  use id <- decode.field(0, decode.string)
  use company_name <- decode.field(1, decode.string)
  use bin_iin <- decode.field(2, decode.optional(decode.string))
  use segment <- decode.field(3, decode.string)
  use industry <- decode.field(4, decode.string)
  use contact_name <- decode.field(5, decode.string)
  use phone <- decode.field(6, decode.string)
  use email <- decode.field(7, decode.optional(decode.string))
  use stage <- decode.field(8, decode.string)
  use manager_name <- decode.field(9, decode.string)
  use proposal_summary <- decode.field(10, decode.optional(decode.string))
  use next_action_at <- decode.field(11, decode.optional(decode.string))
  use created_at <- decode.field(12, decode.string)
  decode.success(CrmLead(
    id:,
    company_name:,
    bin_iin:,
    segment:,
    industry:,
    contact_name:,
    phone:,
    email:,
    stage:,
    manager_name:,
    proposal_summary:,
    next_action_at:,
    created_at:,
  ))
}

fn crm_activity_decoder() -> decode.Decoder(CrmActivity) {
  use id <- decode.field(0, decode.string)
  use lead_id <- decode.field(1, decode.string)
  use activity_kind <- decode.field(2, decode.string)
  use body <- decode.field(3, decode.string)
  use actor_name <- decode.field(4, decode.string)
  use created_at <- decode.field(5, decode.string)
  decode.success(CrmActivity(
    id:,
    lead_id:,
    activity_kind:,
    body:,
    actor_name:,
    created_at:,
  ))
}
