//// Password hashing, OTP generation/hashing, KZ phone normalization,
//// and signed revocable session tokens using BEAM crypto (gleam_crypto).

import gleam/bit_array
import gleam/crypto
import gleam/int
import gleam/list
import gleam/string

pub type TokenClaims {
  TokenClaims(
    user_id: String,
    org_id: String,
    user_role: String,
    session_id: String,
  )
}

/// Normalizes Kazakhstan mobile phone numbers into E.164 (`+77XXXXXXXXX`).
/// Accepts formats like `8 (777) 319-44-20`, `77773194420`, `+7 701 542 88 10`.
pub fn normalize_kz_phone(raw: String) -> Result(String, String) {
  let digits =
    raw
    |> string.to_graphemes
    |> list.filter(fn(ch) {
      case int.parse(ch) {
        Ok(_) -> True
        Error(_) -> False
      }
    })
    |> string.concat

  let normalized = case string.length(digits), string.slice(digits, 0, 1) {
    11, "8" -> Ok("+7" <> string.slice(digits, 1, 10))
    11, "7" -> Ok("+" <> digits)
    10, "7" -> Ok("+7" <> digits)
    _, _ ->
      Error("Введите казахстанский номер телефона в формате +7 (7XX) XXX-XX-XX")
  }

  case normalized {
    Ok(phone) ->
      case string.starts_with(phone, "+77") && string.length(phone) == 12 {
        True -> Ok(phone)
        False ->
          Error("Номер должен начинаться с +7 7XX (мобильный оператор РК)")
      }
    Error(e) -> Error(e)
  }
}

/// Generates a cryptographically random 6-digit numeric OTP string ("000000".."999999").
pub fn generate_otp_code() -> String {
  let bytes = crypto.strong_random_bytes(4)
  let n = case bytes {
    <<a:int-unsigned-size(32)>> -> a % 1_000_000
    _ -> 482_910
  }
  n
  |> int.to_string
  |> string.pad_start(to: 6, with: "0")
}

/// SHA-256 hex digest (64 lowercase hex chars) for hashing refresh tokens & OTP codes.
pub fn sha256_hex(value: String) -> String {
  crypto.hash(crypto.Sha256, bit_array.from_string(value))
  |> bit_array.base16_encode
  |> string.lowercase
}

/// Computes a salted HMAC-SHA256 hex hash for an OTP code bound to its target + purpose.
pub fn hash_otp(
  target: String,
  purpose: String,
  code: String,
  secret: String,
) -> String {
  crypto.hmac(
    bit_array.from_string(target <> ":" <> purpose <> ":" <> code),
    crypto.Sha256,
    bit_array.from_string(secret),
  )
  |> bit_array.base16_encode
  |> string.lowercase
}

/// Generates a 256-bit cryptographically random refresh token.
pub fn generate_refresh_token() -> String {
  "grz_rt_"
  <> { crypto.strong_random_bytes(32) |> bit_array.base64_url_encode(False) }
}

/// Hashes a password with a random 16-byte salt using iterated HMAC-SHA256.
pub fn hash_password(password: String) -> String {
  let salt = crypto.strong_random_bytes(16) |> bit_array.base16_encode
  let digest = derive_hash(password, salt, 10_000)
  "v1$" <> salt <> "$" <> digest
}

/// Verifies a password against a stored `v1$<salt>$<hex>` hash in constant time.
pub fn verify_password(password: String, stored: String) -> Bool {
  case string.split(stored, "$") {
    ["v1", salt, expected] -> {
      let actual = derive_hash(password, salt, 10_000)
      crypto.secure_compare(
        bit_array.from_string(actual),
        bit_array.from_string(expected),
      )
    }
    _ -> False
  }
}

fn derive_hash(password: String, salt: String, rounds: Int) -> String {
  let key = bit_array.from_string(salt)
  let initial = crypto.hmac(bit_array.from_string(password), crypto.Sha256, key)
  iterate_hmac(initial, key, rounds - 1)
  |> bit_array.base16_encode
}

fn iterate_hmac(acc: BitArray, key: BitArray, remaining: Int) -> BitArray {
  case remaining <= 0 {
    True -> acc
    False ->
      iterate_hmac(crypto.hmac(acc, crypto.Sha256, key), key, remaining - 1)
  }
}

/// Signs a stateless access token bound to a revocable `session_id`.
pub fn sign_token(claims: TokenClaims, secret: String) -> String {
  let payload =
    claims.user_id
    <> "|"
    <> claims.org_id
    <> "|"
    <> claims.user_role
    <> "|"
    <> claims.session_id
  let encoded =
    payload
    |> bit_array.from_string
    |> bit_array.base64_url_encode(False)
  let sig =
    crypto.hmac(
      bit_array.from_string(encoded),
      crypto.Sha256,
      bit_array.from_string(secret),
    )
    |> bit_array.base64_url_encode(False)
  encoded <> "." <> sig
}

/// Verifies signature and extracts claims from an access token.
pub fn verify_token(token: String, secret: String) -> Result(TokenClaims, Nil) {
  case string.split(token, ".") {
    [encoded, provided_sig] -> {
      let expected_sig =
        crypto.hmac(
          bit_array.from_string(encoded),
          crypto.Sha256,
          bit_array.from_string(secret),
        )
        |> bit_array.base64_url_encode(False)
      case
        crypto.secure_compare(
          bit_array.from_string(provided_sig),
          bit_array.from_string(expected_sig),
        )
      {
        False -> Error(Nil)
        True -> {
          case bit_array.base64_url_decode(encoded) {
            Error(Nil) -> Error(Nil)
            Ok(bytes) -> {
              case bit_array.to_string(bytes) {
                Error(Nil) -> Error(Nil)
                Ok(raw) ->
                  case string.split(raw, "|") {
                    [user_id, org_id, user_role, session_id] ->
                      Ok(TokenClaims(user_id:, org_id:, user_role:, session_id:))
                    _ -> Error(Nil)
                  }
              }
            }
          }
        }
      }
    }
    _ -> Error(Nil)
  }
}

/// Generates a random hex identifier suitable for dev/test entities.
pub fn random_id(prefix: String) -> String {
  prefix
  <> "-"
  <> {
    crypto.strong_random_bytes(8)
    |> bit_array.base16_encode
    |> string.lowercase
  }
}
