// Typed HTTP & WebSocket client for ГРУЗ.КОМ Driver Mobile App.
// Reuses Domain + Schemas from @gruz/client-shared.

@val external fetchWithInit: (string, {..}) => promise<{..}> = "fetch"
@val external jsonStringify: {..} => string = "JSON.stringify"
@val external jsonParse: string => {..} = "JSON.parse"
@val external encodeURIComponent: string => string = "encodeURIComponent"

let request = async (
  ~method="GET",
  ~path: string,
  ~token: option<string>=None,
  ~body: option<{..}>=None,
) => {
  let headers = Dict.fromArray([("content-type", "application/json")])
  switch token {
  | Some(t) => Dict.set(headers, "authorization", "Bearer " ++ t)
  | None => ()
  }
  let init = switch body {
  | Some(payload) => {
      "method": method,
      "headers": headers,
      "body": Nullable.make(jsonStringify(payload)),
    }
  | None => {"method": method, "headers": headers, "body": Nullable.undefined}
  }
  let resp = await fetchWithInit(path, init)
  let ok: bool = resp["ok"]
  let text: string = await resp["text"]()
  if ok {
    Ok(text)
  } else {
    try {
      let parsed = jsonParse(text)
      let errMsg: string = parsed["error"]
      Error(errMsg)
    } catch {
    | _ => Error("Ошибка сети (" ++ text ++ ")")
    }
  }
}

let connectLiveNotifications: (
  ~token: string,
  ~onNotification: Domain.platformNotification => unit,
) => unit => unit = %raw(`
  function(token, onNotification) {
    if (typeof window === "undefined" || typeof WebSocket === "undefined") {
      return function() {};
    }
    var proto = window.location.protocol === "https:" ? "wss:" : "ws:";
    var url = proto + "//" + window.location.host + "/ws?token=" + encodeURIComponent(token);
    var ws = null;
    try {
      ws = new WebSocket(url);
      ws.onmessage = function(ev) {
        try {
          var parsed = JSON.parse(ev.data);
          if (parsed && parsed.kind) {
            onNotification(parsed);
          }
        } catch (_) {}
      };
    } catch (_) {}
    return function() {
      if (ws && ws.readyState < 2) {
        try { ws.close(); } catch (_) {}
      }
    };
  }
`)
