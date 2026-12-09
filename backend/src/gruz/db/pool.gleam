//// PostgreSQL connection pool initialization via `pog`.
//// Uses DATABASE_URL when provided; tests and zero-DB local runs can use the OTP store.

import gleam/erlang/process
import gleam/option.{type Option, None, Some}
import pog

pub fn connect(
  database_url: Option(String),
) -> Result(Option(pog.Connection), String) {
  case database_url {
    None -> Ok(None)
    Some(url) -> {
      let pool_name = process.new_name("gruz_pg_pool")
      case pog.url_config(pool_name, url) {
        Error(Nil) -> Error("Invalid DATABASE_URL format")
        Ok(config) -> {
          case
            config
            |> pog.pool_size(10)
            |> pog.start
          {
            Ok(started) -> Ok(Some(started.data))
            Error(_) -> Error("Failed to connect to PostgreSQL pool")
          }
        }
      }
    }
  }
}
