//// Real-time BEAM OTP Pub/Sub Hub for Mist WebSocket notifications
//// (bids received/accepted, shipment stage updates, reviews).

import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/otp/actor
import gruz/domain/bidding.{type PlatformNotification}

pub type Subscriber {
  Subscriber(org_id: String, client: Subject(PlatformNotification))
}

pub type HubState {
  HubState(subscribers: List(Subscriber), recent: List(PlatformNotification))
}

pub type Message {
  Subscribe(org_id: String, client: Subject(PlatformNotification))
  Unsubscribe(client: Subject(PlatformNotification))
  Publish(notification: PlatformNotification)
  RecentForOrg(org_id: String, reply: Subject(List(PlatformNotification)))
}

pub type WsHub =
  Subject(Message)

pub fn start() -> Result(WsHub, actor.StartError) {
  let initial = HubState(subscribers: [], recent: [])
  case actor.new(initial) |> actor.on_message(handle_message) |> actor.start {
    Ok(started) -> Ok(started.data)
    Error(err) -> Error(err)
  }
}

pub fn subscribe(
  hub: WsHub,
  org_id: String,
  client: Subject(PlatformNotification),
) -> Nil {
  process.send(hub, Subscribe(org_id:, client:))
}

pub fn unsubscribe(hub: WsHub, client: Subject(PlatformNotification)) -> Nil {
  process.send(hub, Unsubscribe(client:))
}

pub fn publish(hub: WsHub, notification: PlatformNotification) -> Nil {
  process.send(hub, Publish(notification:))
}

pub fn recent_for_org(
  hub: WsHub,
  org_id: String,
) -> List(PlatformNotification) {
  process.call(hub, 2000, fn(reply) { RecentForOrg(org_id:, reply:) })
}

fn handle_message(
  state: HubState,
  msg: Message,
) -> actor.Next(HubState, Message) {
  case msg {
    Subscribe(org_id, client) -> {
      let next_subs = [Subscriber(org_id:, client:), ..state.subscribers]
      actor.continue(HubState(..state, subscribers: next_subs))
    }

    Unsubscribe(client) -> {
      let next_subs =
        list.filter(state.subscribers, fn(s) { s.client != client })
      actor.continue(HubState(..state, subscribers: next_subs))
    }

    Publish(notification) -> {
      state.subscribers
      |> list.filter(fn(s) {
        s.org_id == notification.org_id || notification.org_id == "*"
      })
      |> list.each(fn(s) { process.send(s.client, notification) })

      let next_recent = list.take([notification, ..state.recent], 100)
      actor.continue(HubState(..state, recent: next_recent))
    }

    RecentForOrg(org_id, reply) -> {
      let items =
        list.filter(state.recent, fn(n) {
          n.org_id == org_id || n.org_id == "*"
        })
      process.send(reply, items)
      actor.continue(state)
    }
  }
}
