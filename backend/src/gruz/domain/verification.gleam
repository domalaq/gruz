//// Verification statuses and operational eligibility rules (Spec Section 3.4 & 3.5).
//// Note: `Verified` means internal platform verification on Gruz.com,
//// NOT state accreditation or a guarantee of obligation performance.

import gleam/dynamic/decode

pub type VerificationStatus {
  Unverified
  DocumentsUploaded
  UnderReview
  Verified
  UpdateRequired
  Suspended
  Rejected
}

pub fn to_string(status: VerificationStatus) -> String {
  case status {
    Unverified -> "unverified"
    DocumentsUploaded -> "documents_uploaded"
    UnderReview -> "under_review"
    Verified -> "verified"
    UpdateRequired -> "update_required"
    Suspended -> "suspended"
    Rejected -> "rejected"
  }
}

pub fn from_string(value: String) -> Result(VerificationStatus, Nil) {
  case value {
    "unverified" -> Ok(Unverified)
    "documents_uploaded" -> Ok(DocumentsUploaded)
    "under_review" -> Ok(UnderReview)
    "verified" -> Ok(Verified)
    "update_required" -> Ok(UpdateRequired)
    "suspended" -> Ok(Suspended)
    "rejected" -> Ok(Rejected)
    _ -> Error(Nil)
  }
}

pub fn decoder() -> decode.Decoder(VerificationStatus) {
  use raw <- decode.then(decode.string)
  case from_string(raw) {
    Ok(status) -> decode.success(status)
    Error(Nil) -> decode.failure(Unverified, "VerificationStatus")
  }
}

/// Returns True only when an organization, vehicle, or driver is eligible
/// for active dispatch and CarGoRuqsat border queue preparation.
pub fn is_dispatch_eligible(status: VerificationStatus) -> Bool {
  case status {
    Verified -> True
    Unverified
    | DocumentsUploaded
    | UnderReview
    | UpdateRequired
    | Suspended
    | Rejected -> False
  }
}
