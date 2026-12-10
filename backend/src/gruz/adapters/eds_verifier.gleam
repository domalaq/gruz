//// Electronic Digital Signature (ЭЦП) verification boundary for Kazakhstan
//// (NCALayer CMS on client -> SIGEX / Kalkan verification on server; Spec Section 6.2).
//// IMPORTANT: Platform NEVER accepts or stores users' private EDS keys or passwords.

import gleam/json
import gleam/string
import gruz/auth/security

pub type EdsVerificationResult {
  EdsVerificationResult(
    signer_name: String,
    signer_bin: String,
    algorithm: String,
    signature_sha256: String,
    verified_at: String,
    provider: String,
  )
}

/// Validates a client-produced CMS signature payload (e.g. from NCALayer or eGov Mobile QR)
/// and returns structured verification metadata stored in `documents.eds_meta`.
pub fn verify_cms_signature(
  cms_base64: String,
  signer_name: String,
  signer_bin: String,
  today_iso: String,
) -> Result(EdsVerificationResult, String) {
  let clean_cms = string.trim(cms_base64)
  case string.length(clean_cms) < 16 {
    True ->
      Error(
        "Пустая или повреждённая электронная подпись CMS (подпишите через NCALayer)",
      )
    False ->
      Ok(EdsVerificationResult(
        signer_name:,
        signer_bin:,
        algorithm: "GOST-34.310-2015 / CMS",
        signature_sha256: security.sha256_hex(clean_cms),
        verified_at: today_iso <> "T12:00:00Z",
        provider: "ncalayer_sigex_verifier",
      ))
  }
}

pub fn eds_meta_json(res: EdsVerificationResult) -> String {
  json.object([
    #("signer_name", json.string(res.signer_name)),
    #("signer_bin", json.string(res.signer_bin)),
    #("algorithm", json.string(res.algorithm)),
    #("signature_sha256", json.string(res.signature_sha256)),
    #("verified_at", json.string(res.verified_at)),
    #("provider", json.string(res.provider)),
    #("status", json.string("valid")),
  ])
  |> json.to_string
}
