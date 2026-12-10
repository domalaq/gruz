import gleam/bytes_tree
import gleam/erlang/process
import gleam/http/request
import gleam/http/response
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gruz/auth/security
import gruz/config
import gruz/db/pool
import gruz/db/store
import gruz/domain/bidding
import gruz/web/router.{type Context, Context}
import gruz/web/ws_hub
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
  let assert Ok(hub) = ws_hub.start()
  let ctx = Context(config: cfg, store: app_store, hub: hub)
  let wisp_handler =
    wisp_mist.handler(
      fn(req) { router.handle_request(req, ctx) },
      cfg.secret_key_base,
    )

  let root_handler = fn(req: request.Request(mist.Connection)) {
    case request.path_segments(req) {
      ["ws"] -> handle_websocket(req, ctx)
      _ -> wisp_handler(req)
    }
  }

  let assert Ok(_) =
    root_handler
    |> mist.new
    |> mist.port(cfg.port)
    |> mist.start

  process.sleep_forever()
}

fn handle_websocket(
  req: request.Request(mist.Connection),
  ctx: Context,
) -> response.Response(mist.ResponseData) {
  let token_res =
    request.get_query(req)
    |> result.try(fn(q) { list.key_find(q, "token") })
    |> result.try(fn(tok) {
      security.verify_token(tok, ctx.config.secret_key_base)
    })

  case token_res {
    Error(Nil) ->
      response.new(401)
      |> response.set_body(mist.Bytes(bytes_tree.from_string("Unauthorized")))
    Ok(claims) ->
      case store.is_session_active(ctx.store, claims.session_id) {
        False ->
          response.new(401)
          |> response.set_body(
            mist.Bytes(bytes_tree.from_string("Session revoked")),
          )
        True ->
          mist.websocket(
            request: req,
            on_init: fn(_conn) {
              let subj = process.new_subject()
              ws_hub.subscribe(ctx.hub, claims.org_id, subj)
              let selector = process.new_selector() |> process.select(subj)
              #(subj, Some(selector))
            },
            on_close: fn(subj) { ws_hub.unsubscribe(ctx.hub, subj) },
            handler: fn(subj, msg, conn) {
              case msg {
                mist.Custom(notification) -> {
                  let payload =
                    notification
                    |> bidding.notification_encoder
                    |> json.to_string
                  let _ = mist.send_text_frame(conn, payload)
                  mist.continue(subj)
                }
                mist.Text("ping") -> {
                  let _ = mist.send_text_frame(conn, "pong")
                  mist.continue(subj)
                }
                mist.Closed | mist.Shutdown -> mist.stop()
                _ -> mist.continue(subj)
              }
            },
          )
      }
  }
}
