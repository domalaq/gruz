// Thin ReScript binding for browser WebSocket connecting to Mist `/ws?token=...`

type ws

@new external create: string => ws = "WebSocket"
@set external onMessage: (ws, {..} => unit) => unit = "onmessage"
@send external close: ws => unit = "close"

let connectNotifications = (
  ~token: string,
  ~onNotification: Domain.platformNotification => unit,
): (() => unit) => {
  let protocol = %raw(`window.location.protocol === "https:" ? "wss:" : "ws:"`)
  let host: string = %raw(`window.location.host`)
  let url = protocol ++ "//" ++ host ++ "/ws?token=" ++ token
  try {
    let socket = create(url)
    onMessage(socket, ev => {
      try {
        let raw: string = ev["data"]
        if raw != "pong" {
          let notif = Schemas.parseNotificationJson(raw)
          onNotification(notif)
        }
      } catch {
      | _ => ()
      }
    })
    () => close(socket)
  } catch {
  | _ => () => ()
  }
}
