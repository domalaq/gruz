import envoy
import gleam/erlang/process
import gleam/int
import gleam/result
import gruz/web/router
import mist
import wisp
import wisp/wisp_mist

pub fn main() {
  wisp.configure_logger()

  let port =
    envoy.get("PORT")
    |> result.try(int.parse)
    |> result.unwrap(4000)

  let secret_key_base =
    envoy.get("SECRET_KEY_BASE")
    |> result.unwrap(wisp.random_string(64))

  let cors_origin =
    envoy.get("CORS_ORIGIN")
    |> result.unwrap("http://localhost:5173")

  let assert Ok(_) =
    wisp_mist.handler(
      fn(req) { router.handle_request(req, cors_origin) },
      secret_key_base,
    )
    |> mist.new
    |> mist.port(port)
    |> mist.start

  process.sleep_forever()
}
