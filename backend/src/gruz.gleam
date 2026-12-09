import gleam/erlang/process
import gleam/option.{None}
import gruz/config
import gruz/db/pool
import gruz/db/store
import gruz/web/router.{Context}
import mist
import wisp
import wisp/wisp_mist

pub fn main() {
  wisp.configure_logger()

  let cfg = config.load()

  let pg_conn = case pool.connect(cfg.database_url) {
    Ok(conn) -> conn
    Error(reason) -> {
      wisp.log_warning(
        "PostgreSQL unavailable ("
        <> reason
        <> "); falling back to OTP in-memory store",
      )
      None
    }
  }

  let assert Ok(app_store) = store.start(pg_conn)
  let ctx = Context(config: cfg, store: app_store)

  let assert Ok(_) =
    wisp_mist.handler(
      fn(req) { router.handle_request(req, ctx) },
      cfg.secret_key_base,
    )
    |> mist.new
    |> mist.port(cfg.port)
    |> mist.start

  process.sleep_forever()
}
