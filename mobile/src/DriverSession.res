// React Native + ReScript Driver App domain helpers (Spec Sections 2.3, 10, 15, 19.3)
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

type stageAction = {
  targetStage: string,
  labelRu: string,
}

/// Returns the next valid 1-tap driver status button(s) matching the backend FSM.
let nextDriverAction = (stage: Domain.shipmentStage): option<stageAction> =>
  switch stage {
  | Domain.Agreed | Domain.DocsInProgress | Domain.TruckAssigned =>
    Some({targetStage: "arrived_loading", labelRu: "Прибыл на загрузку"})
  | Domain.ArrivedLoading => Some({targetStage: "loaded", labelRu: "Загрузка завершена"})
  | Domain.Loaded => Some({targetStage: "departed", labelRu: "Выехал в рейс"})
  | Domain.Departed => Some({targetStage: "in_transit", labelRu: "Отметить: В пути"})
  | Domain.BorderCrossing => Some({targetStage: "in_transit", labelRu: "Граница пройдена → В пути"})
  | Domain.InTransit => Some({targetStage: "arrived_unloading", labelRu: "Прибыл на выгрузку"})
  | Domain.ArrivedUnloading =>
    Some({targetStage: "delivered", labelRu: "Подтвердить доставку (POD)"})
  | _ => None
  }

let podFilenameForShipment = (code: string, docKind: string): string => {
  let clean = String.replaceAll(code, " ", "_")
  switch docKind {
  | "cmr_photo" => clean ++ "_CMR_signed.jpg"
  | "seal_photo" => clean ++ "_seal_loading.jpg"
  | _ => clean ++ "_POD_delivery.jpg"
  }
}

let gpsPrivacyNote = (enabled: bool): string =>
  enabled
    ? "Геолокация активна. Вы можете отключить передачу в любой момент."
    : "Передача геолокации выключена водителем."
