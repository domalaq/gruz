//// Password hashing and signed session tokens using BEAM crypto (gleam_crypto).

import gleam/bit_array
import gleam/crypto
import gleam/string

pub type TokenClaims {
  TokenClaims(user_id: String, org_id: String, user_role: String)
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

/// Signs a stateless bearer token `<base64url_payload>.<base64url_sig>`.
pub fn sign_token(claims: TokenClaims, secret: String) -> String {
  let payload =
    claims.user_id <> "|" <> claims.org_id <> "|" <> claims.user_role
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

/// Verifies signature and extracts claims from a bearer token.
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
                    [user_id, org_id, user_role] ->
                      Ok(TokenClaims(user_id:, org_id:, user_role:))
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
    crypto.strong_random_bytes(8) |> bit_array.base16_encode |> string.lowercase
  }
}
