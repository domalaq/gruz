// React Native + ReScript Driver App skeleton (Spec Sections 2.3, 10, 15, 19.3)
// Shares Domain + Schemas directly with Web SPA via @gruz/client-shared.

type driverSession = {
  driverName: string,
  gpsSharingEnabled: bool,
  activeShipment: option<Domain.shipmentSummary>,
}

let toggleGpsSharing = (session: driverSession): driverSession => {
  ...session,
  gpsSharingEnabled: !session.gpsSharingEnabled,
}

let activeTripHeadline = (session: driverSession): string =>
  switch session.activeShipment {
  | None => "Нет назначенных рейсов"
  | Some(s) =>
    s.code ++
    ": " ++
    s.origin_city ++
    " → " ++
    s.destination_city ++
    " (" ++
    Domain.stageLabelRu(s.stage) ++ ")"
  }
