// Sprint 1 Web SPA — Auth (BIN/IIN + KZ PD Consent), Verification & PS Cloud S3 Docs,
// Fleet Vehicles, Drivers, Admin Moderation, and Freight Exchange.

@val external fetchWithInit: (string, {..}) => promise<{..}> = "fetch"
@val external jsonStringify: {..} => string = "JSON.stringify"
@val external jsonParse: string => {..} = "JSON.parse"
@val external encodeURIComponent: string => string = "encodeURIComponent"

type authMode = OtpLogin | PasswordLogin | Register
type appTab =
  | Home
  | Profile
  | Vehicles
  | Drivers
  | Calendar
  | Cargos
  | Trucks
  | Shipments
  | Customs
  | Archive
  | Crm
  | AiDispatcher
  | Ecosystem
  | Analytics

let apiRequest = async (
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
    | _ => Error("Ошибка сервера (" ++ text ++ ")")
    }
  }
}

@react.component
let make = () => {
  let (session, setSession) = React.useState((): option<Domain.authSession> => None)
  let (authMode, setAuthMode) = React.useState(() => OtpLogin)
  let (tab, setTab) = React.useState(() => Home)
  let (errorMsg, setErrorMsg) = React.useState(() => None)
  let (infoMsg, setInfoMsg) = React.useState(() => None)

  // Phone + SMS/WhatsApp OTP Login state (primary auth UX)
  let (otpPhone, setOtpPhone) = React.useState(() => "+7 (777) 319-44-20")
  let (otpChannel, setOtpChannel) = React.useState(() => "sms")
  let (otpCode, setOtpCode) = React.useState(() => "")
  let (otpSent, setOtpSent) = React.useState(() => false)

  // Password Login form state (corporate fallback)
  let (loginId, setLoginId) = React.useState(() => "+77773194420")
  let (loginPass, setLoginPass) = React.useState(() => "demo1234")

  // Register form state
  let (regLegalForm, setRegLegalForm) = React.useState(() => "TOO")
  let (regBin, setRegBin) = React.useState(() => "040240000122")
  let (regCompany, setRegCompany) = React.useState(() => "ТОО «СтепьЛогистик»")
  let (regRole, setRegRole) = React.useState(() => "transport_company")
  let (regFullName, setRegFullName) = React.useState(() => "Асхат Сулейменов")
  let (regPhone, setRegPhone) = React.useState(() => "+77015428810")
  let (regEmail, setRegEmail) = React.useState(() => "info@steplogistics.kz")
  let (regPass, setRegPass) = React.useState(() => "StrongPass2026!")
  let (regConsent, setRegConsent) = React.useState(() => true)

  // Workspace data
  let (vehicles, setVehicles) = React.useState(() => [])
  let (drivers, setDrivers) = React.useState(() => [])
  let (calendarEntries, setCalendarEntries) = React.useState(() => [])
  let (documents, setDocuments) = React.useState(() => [])
  let (userSessions, setUserSessions) = React.useState(() => [])
  let (cargos, setCargos) = React.useState(() => [])
  let (trucks, setTrucks) = React.useState(() => [])
  let (matches, setMatches) = React.useState(() => [])
  let (shipments, setShipments) = React.useState(() => [])
  let (notifications, setNotifications) = React.useState(() => [])

  // Sprint 3 Bidding & Review state
  let (selectedCargoId, setSelectedCargoId) = React.useState(() => None)
  let (cargoBids, setCargoBids) = React.useState(() => [])
  let (bidPrice, setBidPrice) = React.useState(() => "700000")
  let (bidComment, setBidComment) = React.useState(() => "Готовы подать машину точно в срок, работаем по SAFE")
  let (reviewScore, setReviewScore) = React.useState(() => "5")
  let (reviewComment, setReviewComment) = React.useState(() => "Отличная организация перевозки, всё в срок")

  // Stage 2: Unified Shipment Card, Chat, 5-Year Archive & Sales CRM state
  let (activeCard, setActiveCard) = React.useState((): option<Domain.unifiedShipmentCard> => None)
  let (chatText, setChatText) = React.useState(() => "")
  let (archiveQuery, setArchiveQuery) = React.useState(() => "")
  let (archiveCat, setArchiveCat) = React.useState(() => "ALL")
  let (archiveItems, setArchiveItems) = React.useState(() => [])
  let (crmLeads, setCrmLeads) = React.useState(() => [])
  let (crmCompany, setCrmCompany) = React.useState(() => "ТОО «КазПромЭкспорт»")
  let (crmBin, setCrmBin) = React.useState(() => "040240000122")
  let (crmSegment, setCrmSegment) = React.useState(() => "shipper")
  let (crmIndustry, setCrmIndustry) = React.useState(() => "Строительные материалы")
  let (crmContact, setCrmContact) = React.useState(() => "Нурлан Сериков")
  let (crmPhone, setCrmPhone) = React.useState(() => "+77018889900")
  let (crmProposal, setCrmProposal) = React.useState(() => "25 рейсов/мес Алматы — Москва по SAFE")

  // Sprint 2 Freight & Truck publish forms + matching filter
  let (cargoOrigin, setCargoOrigin) = React.useState(() => "Алматы")
  let (cargoDest, setCargoDest) = React.useState(() => "Урумчи")
  let (cargoCorridor, setCargoCorridor) = React.useState(() => "KZ-CN")
  let (cargoName, setCargoName) = React.useState(() => "Металлоконструкции (паллеты)")
  let (cargoPrice, setCargoPrice) = React.useState(() => "880000")
  let (cargoModel, setCargoModel) = React.useState(() => "SAFE")
  let (matchCity, setMatchCity) = React.useState(() => "Алматы")

  let (truckCity, setTruckCity) = React.useState(() => "Алматы")
  let (truckDate, setTruckDate) = React.useState(() => "2026-12-12")
  let (calStatus, setCalStatus) = React.useState(() => "free")
  let (calNote, setCalNote) = React.useState(() => "Свободен для рейса KZ-RU / KZ-CN")

  // Add Vehicle form
  let (vehBrand, setVehBrand) = React.useState(() => "MAN TGX 18.480")
  let (vehPlate, setVehPlate) = React.useState(() => "02 319 AD 02")
  let (vehBody, setVehBody) = React.useState(() => "tent")
  let (vehOwner, setVehOwner) = React.useState(() => "owned")

  // Add Driver form
  let (drvName, setDrvName) = React.useState(() => "Руслан Ахметов")
  let (drvIin, setDrvIin) = React.useState(() => "040240000122")
  let (drvPhone, setDrvPhone) = React.useState(() => "+77014451982")
  let (drvLic, setDrvLic) = React.useState(() => "KZ 05129041")
  let (drvExp, setDrvExp) = React.useState(() => "2028-09-01")

  // Upload doc form
  let (docTitle, setDocTitle) = React.useState(() => "Свидетельство о регистрации ТС")
  let (docFile, setDocFile) = React.useState(() => "techpassport_volvo.pdf")
  let (docExp, setDocExp) = React.useState(() => "2027-08-15")

  // Admin moderation form
  let (modNote, setModNote) = React.useState(() => "")

  // Stage 3: International Logistics state (CarGoRuqsat, Brokers, Permits, Insurance, GPS, SAFE)
  let (logisticsBundle, setLogisticsBundle) = React.useState(
    (): option<Domain.shipmentLogisticsBundle> => None,
  )
  let (brokers, setBrokers) = React.useState((): array<Domain.customsBroker> => [])
  let (brokerCorridor, setBrokerCorridor) = React.useState(() => "ALL")
  let (permits, setPermits) = React.useState((): array<Domain.intlPermit> => [])
  let (borderCheckpoint, setBorderCheckpoint) = React.useState(() => "ПП «Достык» — Алашанькоу")
  let (borderSlot, setBorderSlot) = React.useState(() => "2026-12-14T09:00:00Z")
  let (insurerName, setInsurerName) = React.useState(() => "АО «Евразия»")
  let (insCoverage, setInsCoverage) = React.useState(() => "all_risks")
  let (insCargoValue, setInsCargoValue) = React.useState(() => "15000000")
  let (gpsLabel, setGpsLabel) = React.useState(() => "ПП «Нур Жолы» — пройдена весовая, выезд в КНР")
  let (prmKind, setPrmKind) = React.useState(() => "dozvol_transit")
  let (prmCorridor, setPrmCorridor) = React.useState(() => "KZ-CN")
  let (prmNumber, setPrmNumber) = React.useState(() => "DOZ-KZ-CN-2026-99142")
  let (prmExpires, setPrmExpires) = React.useState(() => "2027-06-30")

  // Stage 4: AI Dispatcher, Warehouse Slots, Roadside Services, Corporate Analytics
  let (aiInputText, setAiInputText) = React.useState(() =>
    "Алматы — Новосибирск, 20 тонн, тент, строительные материалы, загрузка 10 декабря"
  )
  let (aiParsed, setAiParsed) = React.useState((): option<Domain.aiParsedCargo> => None)
  let (aiEstOrig, setAiEstOrig) = React.useState(() => "Алматы")
  let (aiEstDest, setAiEstDest) = React.useState(() => "Новосибирск")
  let (aiEstBody, setAiEstBody) = React.useState(() => "tent")
  let (aiEstWeight, setAiEstWeight) = React.useState(() => "20")
  let (aiEstBackhaul, setAiEstBackhaul) = React.useState(() => false)
  let (aiEstimate, setAiEstimate) = React.useState((): option<Domain.aiPriceEstimate> => None)
  let (aiDocReport, setAiDocReport) = React.useState((): option<Domain.aiDocCheckReport> => None)
  let (aiQuestion, setAiQuestion) = React.useState(() => "Как пройти границу Хоргос через CarGoRuqsat?")
  let (aiReply, setAiReply) = React.useState((): option<Domain.aiAssistantReply> => None)
  let (warehouseSlots, setWarehouseSlots) = React.useState((): array<Domain.warehouseSlot> => [])
  let (whName, setWhName) = React.useState(() => "СВХ «Алматы-Логистик Парк»")
  let (whCity, setWhCity) = React.useState(() => "Алматы")
  let (whGate, setWhGate) = React.useState(() => "Рампа №7 (Еврофура)")
  let (whDate, setWhDate) = React.useState(() => "2026-12-15")
  let (whWindow, setWhWindow) = React.useState(() => "14:00–16:00")
  let (roadsideList, setRoadsideList) = React.useState((): array<Domain.roadsideService> => [])
  let (rdsCat, setRdsCat) = React.useState(() => "ALL")
  let (rdsCorridor, setRdsCorridor) = React.useState(() => "ALL")
  let (analytics, setAnalytics) = React.useState((): option<Domain.corporateAnalytics> => None)

  let refreshWorkspace = async (token: string) => {
    switch await apiRequest(~path="/api/v1/fleet/vehicles", ~token=Some(token)) {
    | Ok(raw) => setVehicles(_ => Schemas.parseVehicleListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/fleet/drivers", ~token=Some(token)) {
    | Ok(raw) => setDrivers(_ => Schemas.parseDriverListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/documents", ~token=Some(token)) {
    | Ok(raw) => setDocuments(_ => Schemas.parseDocumentListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/auth/sessions", ~token=Some(token)) {
    | Ok(raw) => setUserSessions(_ => Schemas.parseUserSessionListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/fleet/calendar", ~token=Some(token)) {
    | Ok(raw) => setCalendarEntries(_ => Schemas.parseCalendarListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/cargos") {
    | Ok(raw) => setCargos(_ => Schemas.parseCargoListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/trucks") {
    | Ok(raw) => setTrucks(_ => Schemas.parseTruckListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/shipments", ~token=Some(token)) {
    | Ok(raw) => setShipments(_ => Schemas.parseShipmentListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/notifications", ~token=Some(token)) {
    | Ok(raw) => setNotifications(_ => Schemas.parseNotificationListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/archive/search?q=&category=ALL", ~token=Some(token)) {
    | Ok(raw) => setArchiveItems(_ => Schemas.parseArchiveListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/crm/leads", ~token=Some(token)) {
    | Ok(raw) => setCrmLeads(_ => Schemas.parseCrmLeadListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(
      ~path="/api/v1/brokers?corridor=" ++ encodeURIComponent(brokerCorridor),
    ) {
    | Ok(raw) => setBrokers(_ => Schemas.parseCustomsBrokerListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/permits", ~token=Some(token)) {
    | Ok(raw) => setPermits(_ => Schemas.parseIntlPermitListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/warehouses/slots", ~token=Some(token)) {
    | Ok(raw) => setWarehouseSlots(_ => Schemas.parseWarehouseSlotListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(
      ~path="/api/v1/roadside-services?category=" ++
      encodeURIComponent(rdsCat) ++
      "&corridor=" ++
      encodeURIComponent(rdsCorridor),
    ) {
    | Ok(raw) => setRoadsideList(_ => Schemas.parseRoadsideServiceListJson(raw))
    | Error(_) => ()
    }
    switch await apiRequest(~path="/api/v1/analytics/corporate", ~token=Some(token)) {
    | Ok(raw) => setAnalytics(_ => Some(Schemas.parseCorporateAnalyticsJson(raw)))
    | Error(_) => ()
    }
  }

  // Subscribe to Mist WebSocket live notifications while authenticated
  React.useEffect1(() => {
    switch session {
    | None => None
    | Some(s) =>
      let cleanup = LiveSocket.connectNotifications(~token=s.token, ~onNotification=ntf => {
        setNotifications(prev => Array.concat([ntf], prev))
        setInfoMsg(_ => Some("Уведомление: " ++ ntf.title ++ " — " ++ ntf.body))
      })
      Some(cleanup)
    }
  }, [session])

  let onLoadBids = async (cargoId: string, s: Domain.authSession) => {
    setSelectedCargoId(_ => Some(cargoId))
    switch await apiRequest(~path="/api/v1/cargos/" ++ cargoId ++ "/bids", ~token=Some(s.token)) {
    | Ok(raw) => setCargoBids(_ => Schemas.parseBidListJson(raw))
    | Error(msg) => setErrorMsg(_ => Some(msg))
    }
  }

  let onPlaceBid = async (e: JsxEvent.Form.t, cargoId: string, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let priceInt = Int.fromString(bidPrice)->Option.getOr(700000)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/cargos/" ++ cargoId ++ "/bids",
      ~token=Some(s.token),
      ~body=Some({
        "offered_price_kzt": priceInt,
        "estimated_days": 3,
        "comment": bidComment,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Ставка отправлена в торги!"))
      await onLoadBids(cargoId, s)
    }
  }

  let onAcceptBid = async (bidId: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/bids/" ++ bidId ++ "/accept",
      ~token=Some(s.token),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Победитель торгов выбран! Автоматически создана Единая карточка рейса."))
      setTab(_ => Shipments)
      await refreshWorkspace(s.token)
    }
  }

  let onSubmitReview = async (shipmentId: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let scoreInt = Int.fromString(reviewScore)->Option.getOr(5)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ shipmentId ++ "/reviews",
      ~token=Some(s.token),
      ~body=Some({"score": scoreInt, "comment": reviewComment}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) => setInfoMsg(_ => Some("Отзыв по подтверждённой сделке сохранён и учтён в рейтинге!"))
    }
  }

  let onToggleGps = async (sh: Domain.shipmentSummary, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let nextEnabled = !sh.gps_sharing_enabled
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ sh.code ++ "/gps",
      ~token=Some(s.token),
      ~body=Some({"enabled": nextEnabled}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some(
        nextEnabled ? "Передача геолокации включена" : "Передача геолокации приостановлена водителем",
      ))
      await refreshWorkspace(s.token)
    }
  }

  let onAdvanceStage = async (code: string, nextStage: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/stage",
      ~token=Some(s.token),
      ~body=Some({"stage": nextStage}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Статус рейса " ++ code ++ " обновлён!"))
      await refreshWorkspace(s.token)
    }
  }

  let onOpenUnifiedCard = async (code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    switch await apiRequest(~path="/api/v1/shipments/" ++ code ++ "/card", ~token=Some(s.token)) {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) => setActiveCard(_ => Some(Schemas.parseUnifiedCardJson(raw)))
    }
    switch await apiRequest(~path="/api/v1/shipments/" ++ code ++ "/logistics", ~token=Some(s.token)) {
    | Ok(raw) => setLogisticsBundle(_ => Some(Schemas.parseShipmentLogisticsBundleJson(raw)))
    | Error(_) => ()
    }
  }

  let onPrepareBorder = async (e: JsxEvent.Form.t, code: string, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let drvId = switch drivers[0] {
    | Some(d) => d.id
    | None => "drv-demo-1"
    }
    let vehId = switch vehicles[0] {
    | Some(v) => v.id
    | None => "veh-demo-1"
    }
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/border",
      ~token=Some(s.token),
      ~body=Some({
        "driver_id": drvId,
        "tractor_id": vehId,
        "checkpoint": borderCheckpoint,
        "slot_at": borderSlot,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Заявка CarGoRuqsat подготовлена (данные водителя и ТС подставлены автоматически)."))
      await onOpenUnifiedCard(code, s)
    }
  }

  let onConfirmBorderTicket = async (bookingId: string, code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let ticketNo = "CGR-KZ-2026-1214-4490"
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/border/" ++ bookingId ++ "/ticket",
      ~token=Some(s.token),
      ~body=Some({"external_ticket_no": ticketNo}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Талон CarGoRuqsat №" ++ ticketNo ++ " прикреплён к рейсу и сохранён в 5-летний архив!"))
      await onOpenUnifiedCard(code, s)
      await refreshWorkspace(s.token)
    }
  }

  let onQuoteInsurance = async (e: JsxEvent.Form.t, code: string, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let valInt = Int.fromString(insCargoValue)->Option.getOr(15000000)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/insurance/quote",
      ~token=Some(s.token),
      ~body=Some({
        "insurer_name": insurerName,
        "coverage_type": insCoverage,
        "cargo_value_kzt": valInt,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Предварительный расчёт страхования готов. Полис вступит в силу после оплаты и выпуска."))
      await onOpenUnifiedCard(code, s)
    }
  }

  let onActivateInsurance = async (policyId: string, code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/insurance/" ++ policyId ++ "/activate",
      ~token=Some(s.token),
      ~body=Some({"confirm": true}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Страховой полис выпущен и сохранён в 5-летний архив перевозки!"))
      await onOpenUnifiedCard(code, s)
      await refreshWorkspace(s.token)
    }
  }

  let onToggleGpsSharing = async (code: string, enabled: bool, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/gps/sharing",
      ~token=Some(s.token),
      ~body=Some({"enabled": enabled}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some(
        enabled
          ? "Передача GPS-геолокации включена (водитель может отключить в любой момент)."
          : "Передача GPS-геолокации приостановлена водителем.",
      ))
      await onOpenUnifiedCard(code, s)
    }
  }

  let onSendGpsPing = async (code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/gps/ping",
      ~token=Some(s.token),
      ~body=Some({
        "lat": 44.1618,
        "lng": 80.4205,
        "speed_kmh": 58.0,
        "source": "driver_app",
        "location_label": gpsLabel,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("GPS-координаты (PostGIS) записаны и отправлены заказчику."))
      await onOpenUnifiedCard(code, s)
    }
  }

  let onSafeAction = async (code: string, action: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/safe",
      ~token=Some(s.token),
      ~body=Some({"action": action, "prepayment_kzt": 150000}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("SAFE-расчёт обновлён: " ++ action))
      await onOpenUnifiedCard(code, s)
    }
  }

  let onFilterBrokers = async (corridor: string) => {
    setBrokerCorridor(_ => corridor)
    switch await apiRequest(~path="/api/v1/brokers?corridor=" ++ encodeURIComponent(corridor)) {
    | Ok(raw) => setBrokers(_ => Schemas.parseCustomsBrokerListJson(raw))
    | Error(_) => ()
    }
  }

  let onRequestBroker = async (brokerId: string, brokerName: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let targetCode = switch activeCard {
    | Some(c) => c.shipment.code
    | None =>
      switch shipments[0] {
      | Some(sh) => sh.code
      | None => "GRZ-2026-0842"
      }
    }
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ targetCode ++ "/broker-requests",
      ~token=Some(s.token),
      ~body=Some({"broker_id": brokerId, "notes": "Запрос таможенного оформления по рейсу " ++ targetCode}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Запрос отправлен брокеру " ++ brokerName ++ " и прикреплён к рейсу " ++ targetCode ++ "!"))
      await onOpenUnifiedCard(targetCode, s)
    }
  }

  let onAddPermit = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/permits",
      ~token=Some(s.token),
      ~body=Some({
        "shipment_code": "GRZ-2026-0842",
        "permit_kind": prmKind,
        "corridor": prmCorridor,
        "permit_number": prmNumber,
        "issuer": "Комитет транспорта МИИР РК",
        "expires_at": prmExpires,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Разрешение / дозвол зарегистрировано и поставлено на автоконтроль сроков."))
      await refreshWorkspace(s.token)
    }
  }

  let onAiParseOrder = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/ai/parse-order",
      ~token=Some(s.token),
      ~body=Some({"text": aiInputText}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      setAiParsed(_ => Some(Schemas.parseAiParsedCargoJson(raw)))
      setInfoMsg(_ => Some("AI-диспетчер распознал заявку! Проверьте параметры и опубликуйте груз в 1 клик."))
    }
  }

  let onPublishAiCargo = async (parsed: Domain.aiParsedCargo, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/cargos",
      ~token=Some(s.token),
      ~body=Some({
        "origin_city": parsed.origin_city,
        "destination_city": parsed.destination_city,
        "corridor": parsed.corridor,
        "load_date": parsed.load_date,
        "cargo_name": parsed.cargo_name,
        "weight_tons": parsed.weight_tons,
        "body_type": parsed.body_type,
        "price_kzt": parsed.estimated_price_kzt,
        "payment_model": "SAFE",
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Груз из AI-черновика опубликован на бирже и отправлен на автоподбор!"))
      await refreshWorkspace(s.token)
    }
  }

  let onAiPriceEstimate = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let w = Float.fromString(aiEstWeight)->Option.getOr(20.0)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/ai/price-estimate",
      ~token=Some(s.token),
      ~body=Some({
        "origin_city": aiEstOrig,
        "destination_city": aiEstDest,
        "body_type": aiEstBody,
        "weight_tons": w,
        "is_backhaul": aiEstBackhaul,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) => setAiEstimate(_ => Some(Schemas.parseAiPriceEstimateJson(raw)))
    }
  }

  let onAiDocCheck = async (code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/ai/documents/check",
      ~token=Some(s.token),
      ~body=Some({"shipment_code": code}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      setAiDocReport(_ => Some(Schemas.parseAiDocCheckReportJson(raw)))
      setInfoMsg(_ => Some("AI-проверка комплектности документов по рейсу " ++ code ++ " завершена."))
    }
  }

  let onAskAiAssistant = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/ai/assistant",
      ~token=Some(s.token),
      ~body=Some({"question": aiQuestion}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) => setAiReply(_ => Some(Schemas.parseAiAssistantReplyJson(raw)))
    }
  }

  let onBookWarehouseSlot = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/warehouses/slots",
      ~token=Some(s.token),
      ~body=Some({
        "warehouse_name": whName,
        "city": whCity,
        "dock_gate": whGate,
        "slot_date": whDate,
        "time_window": whWindow,
        "shipment_code": "GRZ-2026-0842",
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Слот загрузки/выгрузки на складе забронирован и подтверждён!"))
      await refreshWorkspace(s.token)
    }
  }

  let onFilterRoadside = async (cat: string, cor: string) => {
    setRdsCat(_ => cat)
    setRdsCorridor(_ => cor)
    switch await apiRequest(
      ~path="/api/v1/roadside-services?category=" ++
      encodeURIComponent(cat) ++
      "&corridor=" ++
      encodeURIComponent(cor),
    ) {
    | Ok(raw) => setRoadsideList(_ => Schemas.parseRoadsideServiceListJson(raw))
    | Error(_) => ()
    }
  }

  let onSendChat = async (e: JsxEvent.Form.t, code: string, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    if String.trim(chatText) != "" {
      let res = await apiRequest(
        ~method="POST",
        ~path="/api/v1/shipments/" ++ code ++ "/chat",
        ~token=Some(s.token),
        ~body=Some({"message_kind": "text", "body": chatText}),
      )
      switch res {
      | Error(msg) => setErrorMsg(_ => Some(msg))
      | Ok(_) =>
        setChatText(_ => "")
        await onOpenUnifiedCard(code, s)
      }
    }
  }

  let onGenerateDoc = async (code: string, docKind: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ code ++ "/documents/generate",
      ~token=Some(s.token),
      ~body=Some({"doc_kind": docKind}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Документ сформирован автоматически и сохранён в 5-летний архив!"))
      await onOpenUnifiedCard(code, s)
      await refreshWorkspace(s.token)
    }
  }

  let onSignEds = async (docId: string, code: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let demoCms = "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8A_NCALAYER_CMS_" ++ docId
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/documents/" ++ docId ++ "/sign-eds",
      ~token=Some(s.token),
      ~body=Some({"cms_signature": demoCms}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Документ подписан ЭЦП (GOST-34.310 / CMS), оригинал зафиксирован!"))
      await onOpenUnifiedCard(code, s)
      await refreshWorkspace(s.token)
    }
  }

  let onToggleLegalHold = async (doc: Domain.documentRecord, code: string, s: Domain.authSession) => {
    let nextHold = !doc.legal_hold
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/documents/" ++ doc.id ++ "/legal-hold",
      ~token=Some(s.token),
      ~body=Some({"legal_hold": nextHold}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some(
        nextHold
          ? "Включена блокировка удаления (Legal Hold) на период спора/проверки."
          : "Блокировка удаления снята.",
      ))
      await onOpenUnifiedCard(code, s)
      await refreshWorkspace(s.token)
    }
  }

  let onExportBundle = async (code: string, s: Domain.authSession) => {
    switch await apiRequest(
      ~path="/api/v1/shipments/" ++ code ++ "/documents/export",
      ~token=Some(s.token),
    ) {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let parsed = jsonParse(raw)
      let pkg: string = parsed["archive_package"]
      let cnt: int = parsed["document_count"]
      setInfoMsg(_ => Some(
        "Сформирован пакет выгрузки " ++ pkg ++ " (" ++ Int.toString(cnt) ++ " документов с ЭЦП).",
      ))
    }
  }

  let onSearchArchive = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    let url =
      "/api/v1/archive/search?q=" ++
      encodeURIComponent(archiveQuery) ++
      "&category=" ++
      encodeURIComponent(archiveCat)
    switch await apiRequest(~path=url, ~token=Some(s.token)) {
    | Ok(raw) => setArchiveItems(_ => Schemas.parseArchiveListJson(raw))
    | Error(msg) => setErrorMsg(_ => Some(msg))
    }
  }

  let onAddCrmLead = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/crm/leads",
      ~token=Some(s.token),
      ~body=Some({
        "company_name": crmCompany,
        "bin_iin": crmBin,
        "segment": crmSegment,
        "industry": crmIndustry,
        "contact_name": crmContact,
        "phone": crmPhone,
        "proposal_summary": crmProposal,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Клиент добавлен в CRM продаж «Груз.ком»!"))
      await refreshWorkspace(s.token)
    }
  }

  let onUpdateCrmStage = async (leadId: string, nextStage: string, s: Domain.authSession) => {
    switch await apiRequest(
      ~method="POST",
      ~path="/api/v1/crm/leads/" ++ leadId ++ "/stage",
      ~token=Some(s.token),
      ~body=Some({"stage": nextStage}),
    ) {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Этап воронки CRM обновлён: " ++ nextStage))
      await refreshWorkspace(s.token)
    }
  }

  let onPostCargo = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let priceInt = Int.fromString(cargoPrice)->Option.getOr(500000)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/cargos",
      ~token=Some(s.token),
      ~body=Some({
        "origin_city": cargoOrigin,
        "destination_city": cargoDest,
        "corridor": cargoCorridor,
        "load_date": "2026-12-15",
        "cargo_name": cargoName,
        "weight_tons": 20.0,
        "body_type": "tent",
        "price_kzt": priceInt,
        "payment_model": cargoModel,
        "insurance_requested": true,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Груз опубликован на бирже с PostGIS-координатами!"))
      await refreshWorkspace(s.token)
    }
  }

  let onPostTruck = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    switch vehicles[0] {
    | None => setErrorMsg(_ => Some("Сначала добавьте автомобиль во вкладке «Мои автомобили»"))
    | Some(firstVeh) =>
      let res = await apiRequest(
        ~method="POST",
        ~path="/api/v1/trucks",
        ~token=Some(s.token),
        ~body=Some({
          "vehicle_id": firstVeh.id,
          "location_city": truckCity,
          "desired_directions": ["KZ-RU", "KZ-CN"],
          "available_from": truckDate,
          "backhaul_ready": true,
        }),
      )
      switch res {
      | Error(msg) => setErrorMsg(_ => Some(msg))
      | Ok(_) =>
        setInfoMsg(_ => Some("Свободный транспорт опубликован на бирже (из вашего автопарка)!"))
        await refreshWorkspace(s.token)
      }
    }
  }

  let onAddCalendar = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    switch vehicles[0] {
    | None => setErrorMsg(_ => Some("Сначала добавьте автомобиль во вкладке «Мои автомобили»"))
    | Some(firstVeh) =>
      let res = await apiRequest(
        ~method="POST",
        ~path="/api/v1/fleet/calendar",
        ~token=Some(s.token),
        ~body=Some({
          "vehicle_id": firstVeh.id,
          "status": calStatus,
          "starts_at": "2026-12-12T08:00:00Z",
          "ends_at": "2026-12-15T18:00:00Z",
          "note": calNote,
        }),
      )
      switch res {
      | Error(msg) => setErrorMsg(_ => Some(msg))
      | Ok(_) =>
        setInfoMsg(_ => Some("Слот календаря автопарка сохранён"))
        await refreshWorkspace(s.token)
      }
    }
  }

  let onRunMatch = async () => {
    let url = "/api/v1/matching/backhaul?from_city=" ++ encodeURIComponent(matchCity) ++ "&body_type=tent&capacity_tons=22"
    switch await apiRequest(~path=url) {
    | Ok(raw) => setMatches(_ => Schemas.parseMatchedCargoListJson(raw))
    | Error(msg) => setErrorMsg(_ => Some(msg))
    }
  }

  let onRequestOtp = async (e: JsxEvent.Form.t) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    setInfoMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/auth/otp/request",
      ~body=Some({"target": otpPhone, "channel": otpChannel, "purpose": "login"}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let receipt = Schemas.parseOtpReceiptJson(raw)
      setOtpSent(_ => true)
      switch receipt.dev_code {
      | Some(code) =>
        setOtpCode(_ => code)
        setInfoMsg(_ => Some(
          "Код отправлен на " ++
          receipt.target ++
          " (" ++
          receipt.channel ++
          "). Dev-код подставлен автоматически: " ++ code,
        ))
      | None => setInfoMsg(_ => Some("6-значный код отправлен на " ++ receipt.target))
      }
    }
  }

  let onVerifyOtp = async (e: JsxEvent.Form.t) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/auth/otp/verify",
      ~body=Some({
        "target": otpPhone,
        "code": otpCode,
        "purpose": "login",
        "device_label": "Web Browser (OTP)",
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let parsed = jsonParse(raw)
      let needsReg: bool = parsed["needs_registration"] == true
      if needsReg {
        setRegPhone(_ => parsed["phone"])
        setAuthMode(_ => Register)
        setInfoMsg(_ => Some("Телефон подтверждён! Завершите регистрацию компании (БИН/ИИН)."))
      } else {
        let s = Schemas.parseAuthSessionJson(raw)
        setSession(_ => Some(s))
        setOtpSent(_ => false)
        setInfoMsg(_ => Some("Вход по SMS/OTP выполнен! Активна отзываемая сессия."))
        await refreshWorkspace(s.token)
      }
    }
  }

  let onLogout = async (s: Domain.authSession) => {
    let _ = await apiRequest(~method="POST", ~path="/api/v1/auth/logout", ~token=Some(s.token))
    setSession(_ => None)
    setInfoMsg(_ => Some("Сессия отозвана. Вы вышли из аккаунта."))
  }

  let onRevokeSession = async (sessionId: string, s: Domain.authSession) => {
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/auth/sessions/" ++ sessionId ++ "/revoke",
      ~token=Some(s.token),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      if sessionId == s.session_id {
        setSession(_ => None)
        setInfoMsg(_ => Some("Текущая сессия отозвана."))
      } else {
        setInfoMsg(_ => Some("Доступ устройства немедленно отозван."))
        await refreshWorkspace(s.token)
      }
    }
  }

  let onInviteDriver = async (driverId: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/fleet/drivers/" ++ driverId ++ "/invite",
      ~token=Some(s.token),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let parsed = jsonParse(raw)
      let phone: string = parsed["phone"]
      let devCode = parsed["dev_code"]
      setInfoMsg(_ => Some(
        "SMS-приглашение отправлено водителю на " ++
        phone ++
        (devCode != Nullable.null ? " (dev-код: " ++ devCode ++ ")" : ""),
      ))
    }
  }

  let onLogin = async (e: JsxEvent.Form.t) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    setInfoMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/auth/login",
      ~body=Some({"identifier": loginId, "password": loginPass}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let s = Schemas.parseAuthSessionJson(raw)
      setSession(_ => Some(s))
      await refreshWorkspace(s.token)
    }
  }

  let onRegister = async (e: JsxEvent.Form.t) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    setInfoMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/auth/register",
      ~body=Some({
        "legal_form": regLegalForm,
        "bin_iin": regBin,
        "company_name": regCompany,
        "role_type": regRole,
        "full_name": regFullName,
        "phone": regPhone,
        "email": regEmail,
        "password": regPass,
        "pd_consent": regConsent,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let s = Schemas.parseAuthSessionJson(raw)
      setSession(_ => Some(s))
      setInfoMsg(_ => Some("Компания зарегистрирована! Загрузите документы для прохождения проверки."))
      await refreshWorkspace(s.token)
    }
  }

  let onAddVehicle = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/fleet/vehicles",
      ~token=Some(s.token),
      ~body=Some({
        "vehicle_kind": "tractor",
        "brand_model": vehBrand,
        "plate_number": vehPlate,
        "body_type": vehBody,
        "capacity_tons": 20.0,
        "volume_m3": 90.0,
        "ownership_basis": vehOwner,
        "owner_name": s.organization.name,
        "intl_permits": ["RU", "CN-C"],
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Автомобиль добавлен в профиль автопарка"))
      await refreshWorkspace(s.token)
    }
  }

  let onAddDriver = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/fleet/drivers",
      ~token=Some(s.token),
      ~body=Some({
        "full_name": drvName,
        "iin": drvIin,
        "phone": drvPhone,
        "license_number": drvLic,
        "license_categories": ["B", "C", "CE"],
        "license_expires_at": drvExp,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Водитель добавлен в профиль компании"))
      await refreshWorkspace(s.token)
    }
  }

  let onUploadDoc = async (e: JsxEvent.Form.t, s: Domain.authSession) => {
    JsxEvent.Form.preventDefault(e)
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/documents/upload-url",
      ~token=Some(s.token),
      ~body=Some({
        "category": "verification",
        "doc_type": "vehicle_registration",
        "title": docTitle,
        "filename": docFile,
        "mime_type": "application/pdf",
        "expires_at": docExp,
      }),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(_) =>
      setInfoMsg(_ => Some("Слот PS Cloud S3 (object.pscloud.io) создан, документ сохранён с 5-летним сроком хранения."))
      await refreshWorkspace(s.token)
    }
  }

  let onModerate = async (status: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await apiRequest(
      ~method="POST",
      ~path="/api/v1/admin/verifications/" ++ s.organization.id,
      ~token=Some(s.token),
      ~body=Some({"status": status, "note": modNote == "" ? Nullable.null : Nullable.make(modNote)}),
    )
    switch res {
    | Error(msg) => setErrorMsg(_ => Some(msg))
    | Ok(raw) =>
      let updatedOrg = Schemas.parseOrganizationJson(raw)
      setSession(_ => Some({...s, organization: updatedOrg}))
      setInfoMsg(_ => Some("Статус проверки обновлён: " ++ Domain.verificationLabelRu(updatedOrg.verification_status)))
    }
  }

  let pageMeta = (t: appTab) =>
    switch t {
    | Home => ("Главная панель", "От заявки до доставки — всё в одном месте")
    | Cargos => ("Биржа грузов", "Актуальные заявки, торги и автоматический подбор")
    | Trucks => ("Свободный транспорт", "Размещение свободных машин и поиск обратных загрузок")
    | Vehicles => ("Мои автомобили", "Реестр тягачей, прицепов, допусков и статусов")
    | Drivers => ("Мои водители", "Профили водителей, права, паспорта и проверка")
    | Calendar => ("Календарь автопарка", "Загрузка, доступность и планирование рейсов")
    | Shipments => ("Мои перевозки", "Единая карточка рейса, ЭЦП, чат, CarGoRuqsat, GPS и SAFE")
    | Customs => ("Таможня и Дозволы", "Проверенные таможенные брокеры КГД МФ РК и контроль дозволов")
    | Archive => ("Документы и 5-летний архив", "ЭЦП, Legal Hold, полнотекстовый поиск и выгрузка комплектов")
    | Ecosystem => ("Склады и сервисы на трассе", "Электронная запись на СВХ и придорожные сервисы 24/7")
    | AiDispatcher => ("AI-диспетчер", "Создание заявки из текста/голоса, оценка ставки и проверка документов")
    | Analytics => ("Корпоративная аналитика", "Расходы, направления, доля SAFE и рейтинг перевозчиков")
    | Crm => ("CRM отдела продаж", "Воронка привлечения грузовладельцев и перевозчиков")
    | Profile => ("Профиль и проверка компании", "Верификация, активные сессии и контроль документов")
    }

  let userInitials = (fullName: string) => {
    let parts = String.split(String.trim(fullName), " ")
    let a = switch parts[0] {
    | Some(w) => String.slice(w, ~start=0, ~end=1)
    | None => "G"
    }
    let b = switch parts[1] {
    | Some(w) => String.slice(w, ~start=0, ~end=1)
    | None => ""
    }
    String.toUpperCase(a ++ b)
  }

  let renderAlerts = () =>
    <>
      {switch errorMsg {
      | Some(err) =>
        <div className="alert alert-error">
          <Icons.Icon name="alert" size={16} />
          <span> {React.string(err)} </span>
        </div>
      | None => React.null
      }}
      {switch infoMsg {
      | Some(msg) =>
        <div className="alert alert-info">
          <Icons.Icon name="bell" size={15} />
          <span> {React.string(msg)} </span>
        </div>
      | None => React.null
      }}
    </>

  switch session {
  | None =>
    <div className="auth-stage">
      <div style={{marginBottom: "20px"}}>
        <Icons.BrandLogo
          size={40}
          subtitle="Цифровая логистическая платформа • Казахстан и международные направления"
        />
      </div>
      <div className="auth-card">
        {renderAlerts()}
        <div className="tabs">
          <button
            className={"tab-btn " ++ (authMode == OtpLogin ? "active" : "")}
            onClick={_ => setAuthMode(_ => OtpLogin)}>
            {React.string("Вход по SMS / WhatsApp")}
          </button>
          <button
            className={"tab-btn " ++ (authMode == PasswordLogin ? "active" : "")}
            onClick={_ => setAuthMode(_ => PasswordLogin)}>
            {React.string("По паролю")}
          </button>
          <button
            className={"tab-btn " ++ (authMode == Register ? "active" : "")}
            onClick={_ => setAuthMode(_ => Register)}>
            {React.string("Регистрация (БИН/ИИН)")}
          </button>
        </div>

        {switch authMode {
        | OtpLogin =>
          <div>
            <div className="alert alert-info">
              {React.string(
                "Основной вход без пароля: введите номер РК (например +7 777 319 44 20 или телефон водителя +7 705 812 33 09).",
              )}
            </div>
            <form onSubmit={e => {let _ = onRequestOtp(e)}}>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Телефон (РК)")} </label>
                  <input
                    className="input"
                    value={otpPhone}
                    onChange={e => setOtpPhone(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Канал доставки")} </label>
                  <select
                    className="select"
                    value={otpChannel}
                    onChange={e => setOtpChannel(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="sms"> {React.string("SMS (Mobizon / SMSC.kz)")} </option>
                    <option value="whatsapp"> {React.string("WhatsApp")} </option>
                  </select>
                </div>
              </div>
              <button className="btn btn-primary" type_="submit">
                {React.string(otpSent ? "Отправить код повторно" : "Получить 6-значный код")}
              </button>
            </form>
            {otpSent
              ? <form
                  style={{marginTop: "14px", paddingTop: "14px", borderTop: "1px solid #e2e8f0"}}
                  onSubmit={e => {let _ = onVerifyOtp(e)}}>
                  <div className="field">
                    <label> {React.string("Код из SMS / WhatsApp")} </label>
                    <input
                      className="input"
                      value={otpCode}
                      placeholder="123456"
                      onChange={e => setOtpCode(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                  <button className="btn btn-emerald" type_="submit">
                    {React.string("Подтвердить код и войти")}
                  </button>
                </form>
              : React.null}
          </div>
        | PasswordLogin =>
          <form onSubmit={e => {let _ = onLogin(e)}}>
            <div className="alert alert-info">
              {React.string("Демо-перевозчик: +77773194420 / demo1234 (запустите make backend-run)")}
            </div>
            <div className="field">
              <label> {React.string("Телефон или Email")} </label>
              <input
                className="input"
                value={loginId}
                onChange={e => setLoginId(_ => JsxEvent.Form.target(e)["value"])}
              />
            </div>
            <div className="field">
              <label> {React.string("Пароль")} </label>
              <input
                className="input"
                type_="password"
                value={loginPass}
                onChange={e => setLoginPass(_ => JsxEvent.Form.target(e)["value"])}
              />
            </div>
            <button className="btn btn-primary" type_="submit"> {React.string("Войти")} </button>
          </form>
        | Register =>
          <form onSubmit={e => {let _ = onRegister(e)}}>
            <div className="grid-2">
              <div className="field">
                <label> {React.string("Форма")} </label>
                <select
                  className="select"
                  value={regLegalForm}
                  onChange={e => setRegLegalForm(_ => JsxEvent.Form.target(e)["value"])}>
                  <option value="TOO"> {React.string("ТОО")} </option>
                  <option value="IP"> {React.string("ИП")} </option>
                  <option value="AO"> {React.string("АО")} </option>
                  <option value="INDIVIDUAL"> {React.string("Физ. лицо")} </option>
                </select>
              </div>
              <div className="field">
                <label> {React.string("БИН / ИИН (12 цифр, контр. сумма РК)")} </label>
                <input
                  className="input"
                  value={regBin}
                  onChange={e => setRegBin(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
            </div>
            <div className="field">
              <label> {React.string("Наименование компании")} </label>
              <input
                className="input"
                value={regCompany}
                onChange={e => setRegCompany(_ => JsxEvent.Form.target(e)["value"])}
              />
            </div>
            <div className="field">
              <label> {React.string("Роль на платформе (прозрачное обозначение)")} </label>
              <select
                className="select"
                value={regRole}
                onChange={e => setRegRole(_ => JsxEvent.Form.target(e)["value"])}>
                <option value="direct_shipper"> {React.string("Прямой грузовладелец")} </option>
                <option value="transport_company"> {React.string("Транспортная компания")} </option>
                <option value="vehicle_owner"> {React.string("Собственник ТС")} </option>
                <option value="freight_forwarder"> {React.string("Экспедитор")} </option>
                <option value="logistics_intermediary"> {React.string("Логистический посредник")} </option>
                <option value="customs_broker"> {React.string("Таможенный брокер")} </option>
              </select>
            </div>
            <div className="grid-2">
              <div className="field">
                <label> {React.string("ФИО представителя")} </label>
                <input
                  className="input"
                  value={regFullName}
                  onChange={e => setRegFullName(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="field">
                <label> {React.string("Телефон")} </label>
                <input
                  className="input"
                  value={regPhone}
                  onChange={e => setRegPhone(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
            </div>
            <div className="grid-2">
              <div className="field">
                <label> {React.string("Email")} </label>
                <input
                  className="input"
                  value={regEmail}
                  onChange={e => setRegEmail(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="field">
                <label> {React.string("Пароль (от 8 символов)")} </label>
                <input
                  className="input"
                  type_="password"
                  value={regPass}
                  onChange={e => setRegPass(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
            </div>
            <div className="field">
              <label style={{display: "flex", gap: "8px", alignItems: "center", cursor: "pointer"}}>
                <input
                  type_="checkbox"
                  checked={regConsent}
                  onChange={e => setRegConsent(_ => JsxEvent.Form.target(e)["checked"])}
                />
                {React.string("Согласен на обработку персональных данных (Закон РК)")}
              </label>
            </div>
            <button className="btn btn-emerald" type_="submit">
              {React.string("Зарегистрировать компанию")}
            </button>
          </form>
        }}
      </div>
    </div>
  | Some(s) if s.user.user_role == "driver" =>
    // Simplified mobile-first Driver View (Spec Sections 2.3 & 19.3)
    <div style={{maxWidth: "460px", margin: "24px auto", padding: "0 14px"}}>
      <div className="row" style={{marginBottom: "14px"}}>
        <Icons.BrandLogo size={32} subtitle="Режим водителя" />
        <button className="btn btn-outline" onClick={_ => {let _ = onLogout(s)}}>
          <Icons.Icon name="logout" size={14} />
          {React.string("Выйти")}
        </button>
      </div>
      {renderAlerts()}
      <div className="card">
        <div className="row">
          <strong> {React.string(s.user.full_name)} </strong>
          <span className="badge"> {React.string(s.organization.name)} </span>
        </div>
        <p className="muted">
          {React.string("Упрощённый мобильный экран: активный рейс, статус и управление GPS.")}
        </p>
      </div>
      {shipments
      ->Array.map((sh: Domain.shipmentSummary) =>
        <article key={sh.id} className="card">
          <div className="row">
            <strong> {React.string(sh.code)} </strong>
            <span className="badge"> {React.string(Domain.stageLabelRu(sh.stage))} </span>
          </div>
          <h2 style={{fontSize: "18px", marginTop: "8px"}}>
            {React.string(sh.origin_city ++ " → " ++ sh.destination_city)}
          </h2>
          <div style={{marginTop: "14px", display: "flex", flexDirection: "column", gap: "8px"}}>
            <button
              className={"btn " ++ (sh.gps_sharing_enabled ? "btn-emerald" : "btn-outline")}
              onClick={_ => {let _ = onToggleGps(sh, s)}}>
              <Icons.Icon name="map-pin" size={14} />
              {React.string(
                sh.gps_sharing_enabled
                  ? "Геолокация ВКЛ (нажмите, чтобы приостановить)"
                  : "Геолокация ВЫКЛ (нажмите, чтобы включить)",
              )}
            </button>
            <button
              className="btn btn-primary"
              onClick={_ => {let _ = onAdvanceStage(sh.code, "in_transit", s)}}>
              {React.string("Отметить: В пути")}
            </button>
          </div>
        </article>
      )
      ->React.array}
    </div>

  | Some(s) =>
    let (pageTitle, pageSub) = pageMeta(tab)
    let backhaulCount = Array.length(Array.filter(cargos, c => c.is_backhaul))
    let safeReserveTotal =
      shipments
      ->Array.filter(sh => sh.payment_model == Domain.Safe)
      ->Array.reduce(0, (acc, sh) => acc + sh.carrier_payout_kzt)
    let totalSpendKzt = switch analytics {
    | Some(an) => an.total_spend_kzt
    | None => Array.reduce(shipments, 0, (acc, sh) => acc + sh.agreed_price_kzt)
    }
    let firstShipCode = switch shipments[0] {
    | Some(sh) => sh.code
    | None => "GRZ-2026-0842"
    }

    <div className="app-shell">
      // Persistent Left Sidebar (Prototype Command-Center Layout)
      <aside className="sidebar">
        <div className="sidebar-brand">
          <Icons.BrandLogo size={34} subtitle="Вся логистика в одном месте" />
        </div>

        <button className="sidebar-cta" onClick={_ => setTab(_ => Cargos)}>
          <span className="inline-icon">
            <Icons.Icon name="search" size={15} />
            <span> {React.string("Найти груз")} </span>
          </span>
          <span className="sidebar-cta-count">
            {React.string(Int.toString(Array.length(cargos)))}
          </span>
        </button>

        <nav className="side-nav">
          <div className="nav-section-label"> {React.string("Работа и автопарк")} </div>
          <button
            className={"nav-item " ++ (tab == Home ? "active" : "")}
            onClick={_ => setTab(_ => Home)}>
            <span className="nav-item-left">
              <Icons.Icon name="grid" size={15} />
              <span> {React.string("Главная")} </span>
            </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Trucks ? "active" : "")}
            onClick={_ => setTab(_ => Trucks)}>
            <span className="nav-item-left">
              <Icons.Icon name="plus" size={15} />
              <span> {React.string("Разместить машину")} </span>
            </span>
            <span className="nav-pill"> {React.string(Int.toString(Array.length(trucks)))} </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Vehicles ? "active" : "")}
            onClick={_ => setTab(_ => Vehicles)}>
            <span className="nav-item-left">
              <Icons.Icon name="truck" size={15} />
              <span> {React.string("Мои автомобили")} </span>
            </span>
            <span className="nav-pill"> {React.string(Int.toString(Array.length(vehicles)))} </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Drivers ? "active" : "")}
            onClick={_ => setTab(_ => Drivers)}>
            <span className="nav-item-left">
              <Icons.Icon name="users" size={15} />
              <span> {React.string("Мои водители")} </span>
            </span>
            <span className="nav-pill"> {React.string(Int.toString(Array.length(drivers)))} </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Calendar ? "active" : "")}
            onClick={_ => setTab(_ => Calendar)}>
            <span className="nav-item-left">
              <Icons.Icon name="calendar" size={15} />
              <span> {React.string("Календарь")} </span>
            </span>
            <span className="nav-pill">
              {React.string(Int.toString(Array.length(calendarEntries)))}
            </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Shipments ? "active" : "")}
            onClick={_ => setTab(_ => Shipments)}>
            <span className="nav-item-left">
              <Icons.Icon name="route" size={15} />
              <span> {React.string("Мои перевозки")} </span>
            </span>
            <span className="nav-pill">
              {React.string(Int.toString(Array.length(shipments)))}
            </span>
          </button>

          <div className="nav-section-label"> {React.string("Граница и документы")} </div>
          <button
            className={"nav-item " ++ (tab == Customs ? "active" : "")}
            onClick={_ => setTab(_ => Customs)}>
            <span className="nav-item-left">
              <Icons.Icon name="globe" size={15} />
              <span> {React.string("CarGoRuqsat / Таможня")} </span>
            </span>
            <span className="nav-pill"> {React.string(Int.toString(Array.length(brokers)))} </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Archive ? "active" : "")}
            onClick={_ => setTab(_ => Archive)}>
            <span className="nav-item-left">
              <Icons.Icon name="archive" size={15} />
              <span> {React.string("Документы (5 лет)")} </span>
            </span>
            <span className="nav-pill">
              {React.string(Int.toString(Array.length(archiveItems)))}
            </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Ecosystem ? "active" : "")}
            onClick={_ => setTab(_ => Ecosystem)}>
            <span className="nav-item-left">
              <Icons.Icon name="warehouse" size={15} />
              <span> {React.string("Склады и Сервисы")} </span>
            </span>
          </button>

          <div className="nav-section-label"> {React.string("Управление и AI")} </div>
          <button
            className={"nav-item " ++ (tab == AiDispatcher ? "active" : "")}
            onClick={_ => setTab(_ => AiDispatcher)}>
            <span className="nav-item-left">
              <Icons.Icon name="sparkles" size={15} />
              <span> {React.string("AI-диспетчер")} </span>
            </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Analytics ? "active" : "")}
            onClick={_ => setTab(_ => Analytics)}>
            <span className="nav-item-left">
              <Icons.Icon name="bar-chart" size={15} />
              <span> {React.string("Аналитика")} </span>
            </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Crm ? "active" : "")}
            onClick={_ => setTab(_ => Crm)}>
            <span className="nav-item-left">
              <Icons.Icon name="briefcase" size={15} />
              <span> {React.string("CRM продаж")} </span>
            </span>
            <span className="nav-pill"> {React.string(Int.toString(Array.length(crmLeads)))} </span>
          </button>
          <button
            className={"nav-item " ++ (tab == Profile ? "active" : "")}
            onClick={_ => setTab(_ => Profile)}>
            <span className="nav-item-left">
              <Icons.Icon name="shield-check" size={15} />
              <span> {React.string("Профиль и Проверка")} </span>
            </span>
          </button>
        </nav>

        <div className="sidebar-company-card">
          <div className="row" style={{marginBottom: "6px"}}>
            <span className="badge">
              <Icons.Icon name="check" size={12} />
              {React.string(Domain.verificationLabelRu(s.organization.verification_status))}
            </span>
            <span className="inline-icon" style={{fontSize: "12px", fontWeight: "700", color: "#d97706"}}>
              <Icons.Icon name="star" size={12} color="#d97706" />
              <span> {React.string("4.8")} </span>
            </span>
          </div>
          <div style={{fontSize: "13px", fontWeight: "700", color: "#0b1220"}}>
            {React.string(s.organization.name)}
          </div>
          <div style={{fontSize: "11px", color: "#64748b", marginTop: "2px"}}>
            {React.string(
              Domain.roleLabelRu(s.organization.role_type) ++ " • БИН " ++ s.organization.bin_iin,
            )}
          </div>
        </div>
      </aside>

      // Main Right Area: Sticky Topbar + Workspace
      <div className="main-area">
        <header className="topbar">
          <div>
            <div className="topbar-title"> {React.string(pageTitle)} </div>
            <div className="topbar-sub"> {React.string(pageSub)} </div>
          </div>

          <div className="topbar-right">
            <button className="ai-pill-btn" onClick={_ => setTab(_ => AiDispatcher)}>
              <Icons.Icon name="sparkles" size={15} />
              <span> {React.string("AI-диспетчер")} </span>
            </button>

            <button
              className="icon-circle-btn"
              title="Уведомления"
              onClick={_ => setTab(_ => Shipments)}>
              <Icons.Icon name="bell" size={17} />
              {Array.length(notifications) > 0
                ? <span className="notif-dot">
                    {React.string(Int.toString(Array.length(notifications)))}
                  </span>
                : React.null}
            </button>

            <div className="user-chip">
              <span className="user-avatar"> {React.string(userInitials(s.user.full_name))} </span>
              <div style={{lineHeight: "1.2"}}>
                <div style={{fontSize: "12.5px", fontWeight: "700", color: "#0b1220"}}>
                  {React.string(s.user.full_name)}
                </div>
                <div style={{fontSize: "11px", color: "#64748b"}}>
                  {React.string(Domain.roleLabelRu(s.organization.role_type))}
                </div>
              </div>
            </div>

            <button className="btn btn-outline" onClick={_ => {let _ = onLogout(s)}}>
              <Icons.Icon name="logout" size={14} />
              <span> {React.string("Выйти")} </span>
            </button>
          </div>
        </header>

        <main className="workspace">
          {renderAlerts()}

          {switch tab {
          | Home =>
            <div>
              // Document Expiry Auto-Control Alert Banner
              <div className="expiry-banner">
                <div className="inline-icon" style={{flex: "1", minWidth: "240px", alignItems: "flex-start"}}>
                  <Icons.Icon name="alert" size={17} color="#d97706" />
                  <div className="expiry-banner-text">
                    <strong> {React.string("Автоматический контроль сроков документов: ")} </strong>
                    {React.string(
                      "в 5-летнем архиве отслеживаются сроки действия ВУ водителей, страховых полисов и международных дозволов. Все документы и подписи ЭЦП доступны в едином хранилище.",
                    )}
                  </div>
                </div>
                <button className="btn btn-outline" onClick={_ => setTab(_ => Archive)}>
                  <span> {React.string("Проверить")} </span>
                  <Icons.Icon name="arrow-right" size={14} />
                </button>
              </div>

              // 4 Quick Action Cards
              <div className="grid-4">
                <button className="quick-action-card" onClick={_ => setTab(_ => Cargos)}>
                  <span className="qa-icon-box qa-blue">
                    <Icons.Icon name="search" size={18} />
                  </span>
                  <div>
                    <div className="qa-title"> {React.string("Найти груз")} </div>
                    <div className="qa-sub">
                      {React.string(
                        Int.toString(Array.length(cargos)) ++
                        " актуальных заявок (" ++
                        Int.toString(backhaulCount) ++
                        " обратка)",
                      )}
                    </div>
                  </div>
                </button>

                <button className="quick-action-card" onClick={_ => setTab(_ => Trucks)}>
                  <span className="qa-icon-box qa-emerald">
                    <Icons.Icon name="truck" size={18} />
                  </span>
                  <div>
                    <div className="qa-title"> {React.string("Разместить машину")} </div>
                    <div className="qa-sub">
                      {React.string("Выбор авто из вашего автопарка за 10 сек")}
                    </div>
                  </div>
                </button>

                <button
                  className="quick-action-card"
                  onClick={_ => {
                    setTab(_ => Shipments)
                    let _ = onOpenUnifiedCard(firstShipCode, s)
                  }}>
                  <span className="qa-icon-box qa-indigo">
                    <Icons.Icon name="globe" size={18} />
                  </span>
                  <div>
                    <div className="qa-title"> {React.string("CarGoRuqsat / Граница")} </div>
                    <div className="qa-sub">
                      {React.string("Автоподстановка профиля и талоны очереди")}
                    </div>
                  </div>
                </button>

                <button className="quick-action-card" onClick={_ => setTab(_ => Calendar)}>
                  <span className="qa-icon-box qa-amber">
                    <Icons.Icon name="calendar" size={18} />
                  </span>
                  <div>
                    <div className="qa-title"> {React.string("Календарь автопарка")} </div>
                    <div className="qa-sub">
                      {React.string(
                        Int.toString(Array.length(vehicles)) ++ " авто • загрузка и доступность",
                      )}
                    </div>
                  </div>
                </button>
              </div>

              // 4 Live KPI Cards
              <div className="grid-4">
                <div className="kpi-card">
                  <div className="kpi-label"> {React.string("Автомобилей в автопарке")} </div>
                  <div className="kpi-value">
                    {React.string(Int.toString(Array.length(vehicles)))}
                  </div>
                  <div className="kpi-sub">
                    {React.string(
                      Int.toString(Array.length(drivers)) ++ " водителей • готовы к выходу",
                    )}
                  </div>
                </div>

                <div className="kpi-card">
                  <div className="kpi-label"> {React.string("В резерве SAFE (к получению)")} </div>
                  <div className="kpi-value"> {React.string(Domain.formatKzt(safeReserveTotal))} </div>
                  <div className="kpi-sub"> {React.string("Защищённые расчёты SAFE")} </div>
                </div>

                <div className="kpi-card">
                  <div className="kpi-label"> {React.string("Оборот по перевозкам")} </div>
                  <div className="kpi-value"> {React.string(Domain.formatKzt(totalSpendKzt))} </div>
                  <div className="kpi-sub"> {React.string("Своевременность 96% • без задержек")} </div>
                </div>

                <div className="kpi-card">
                  <div className="kpi-label"> {React.string("Обратные загрузки по маршруту")} </div>
                  <div className="kpi-value"> {React.string(Int.toString(backhaulCount))} </div>
                  <div className="kpi-sub"> {React.string("Снижение порожнего пробега")} </div>
                </div>
              </div>

              // 2-Column Live Operational Feed: Auto-Matched Cargos + Active Company Shipments
              <div className="grid-2">
                <section className="card">
                  <div className="row">
                    <div>
                      <h3 style={{fontSize: "16px"}}>
                        {React.string("Автоподбор грузов под ваши свободные авто")}
                      </h3>
                      <p className="muted" style={{fontSize: "12px"}}>
                        {React.string("Сопоставлено по маршруту, кузову и датам")}
                      </p>
                    </div>
                    <button className="link-btn" onClick={_ => setTab(_ => Cargos)}>
                      <span> {React.string("Вся биржа")} </span>
                      <Icons.Icon name="arrow-right" size={14} />
                    </button>
                  </div>

                  {cargos
                  ->Array.map((c: Domain.cargoSummary) =>
                    <div key={c.id} className="feed-item">
                      <div className="row">
                        <strong style={{fontSize: "14.5px"}}>
                          {React.string(c.origin_city ++ " → " ++ c.destination_city)}
                        </strong>
                        <strong style={{fontSize: "15px", color: "#0b1220"}}>
                          {React.string(Domain.formatKzt(c.price_kzt))}
                        </strong>
                      </div>
                      <p className="muted" style={{fontSize: "12.5px", marginBottom: "10px"}}>
                        {React.string(
                          c.cargo_name ++
                          " • " ++
                          Float.toString(c.weight_tons) ++
                          " т • " ++
                          c.body_type ++
                          " • " ++
                          c.corridor,
                        )}
                      </p>
                      <div className="row">
                        <div className="inline-icon" style={{flexWrap: "wrap"}}>
                          <span className="badge badge-indigo">
                            <Icons.Icon name="sparkles" size={12} />
                            {React.string(c.is_backhaul ? "Совпадение 95%" : "Совпадение 98%")}
                          </span>
                          {c.is_backhaul
                            ? <span className="badge badge-neutral">
                                {React.string("Обратка")}
                              </span>
                            : React.null}
                          {c.payment_model == Domain.Safe
                            ? <span className="badge"> {React.string("SAFE")} </span>
                            : React.null}
                        </div>
                        <button
                          className="btn btn-primary"
                          onClick={_ => {
                            setTab(_ => Cargos)
                            let _ = onLoadBids(c.id, s)
                          }}>
                          {React.string("Предложить ставку")}
                        </button>
                      </div>
                    </div>
                  )
                  ->React.array}
                </section>

                <section className="card">
                  <div className="row">
                    <div>
                      <h3 style={{fontSize: "16px"}}>
                        {React.string("Активные рейсы компании")}
                      </h3>
                      <p className="muted" style={{fontSize: "12px"}}>
                        {React.string("Управляйте статусами, документами, ЭЦП и чатом")}
                      </p>
                    </div>
                    <button className="link-btn" onClick={_ => setTab(_ => Shipments)}>
                      <span> {React.string("Все рейсы")} </span>
                      <Icons.Icon name="arrow-right" size={14} />
                    </button>
                  </div>

                  {shipments
                  ->Array.map((sh: Domain.shipmentSummary) =>
                    <div key={sh.id} className="feed-item">
                      <div className="row">
                        <strong style={{fontSize: "14.5px"}}>
                          {React.string(sh.origin_city ++ " → " ++ sh.destination_city)}
                        </strong>
                        <span className="badge">
                          {React.string(Domain.stageLabelRu(sh.stage))}
                        </span>
                      </div>
                      <p className="muted inline-icon" style={{fontSize: "12.5px", marginBottom: "10px"}}>
                        <Icons.Icon name="truck" size={13} />
                        <span> {React.string(sh.code ++ " • Volvo FH 500 • Серик Нурланов")} </span>
                      </p>
                      <div className="row">
                        <span style={{fontSize: "13px", fontWeight: "700", color: "#059669"}}>
                          {React.string("К выплате: " ++ Domain.formatKzt(sh.carrier_payout_kzt))}
                        </span>
                        <button
                          className="link-btn"
                          onClick={_ => {
                            setTab(_ => Shipments)
                            let _ = onOpenUnifiedCard(sh.code, s)
                          }}>
                          <span> {React.string("Открыть карточку")} </span>
                          <Icons.Icon name="arrow-right" size={14} />
                        </button>
                      </div>
                    </div>
                  )
                  ->React.array}
                </section>
              </div>
            </div>

          | Profile =>
          <div className="grid-2">
            <div>
              <div className="card">
                <div className="row">
                  <strong> {React.string(s.organization.name)} </strong>
                  <span className="badge">
                    {React.string(Domain.verificationLabelRu(s.organization.verification_status))}
                  </span>
                </div>
                <p className="muted">
                  {React.string(
                    Domain.roleLabelRu(s.organization.role_type) ++
                    " • БИН/ИИН " ++
                    s.organization.bin_iin,
                  )}
                </p>
                <p className="muted" style={{marginTop: "10px", fontSize: "12px"}}>
                  {React.string(
                    "Примечание (Раздел 3.4 ТЗ): отметка «Проверен» означает прохождение внутренней проверки платформы «Груз.ком» и не является государственной аккредитацией.",
                  )}
                </p>
              </div>

              <div className="card">
                <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                  {React.string("Активные устройства и сессии (Раздел 25.1)")}
                </h3>
                {userSessions
                ->Array.map((ses: Domain.userSessionInfo) =>
                  <div
                    key={ses.id}
                    style={{
                      padding: "10px 0",
                      borderBottom: "1px solid #f1f5f9",
                    }}>
                    <div className="row">
                      <div>
                        <strong> {React.string(ses.device_label)} </strong>
                        <p className="muted">
                          {React.string(
                            (ses.id == s.session_id ? "Текущее устройство • " : "") ++
                            (ses.revoked ? "Отозвана" : "Активна"),
                          )}
                        </p>
                      </div>
                      {ses.revoked
                        ? <span className="badge badge-neutral"> {React.string("Отозвана")} </span>
                        : <button
                            className="btn btn-outline"
                            onClick={_ => {let _ = onRevokeSession(ses.id, s)}}>
                            {React.string("Отозвать")}
                          </button>}
                    </div>
                  </div>
                )
                ->React.array}
              </div>

              <div className="card">
                <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                  {React.string("Документы в PS Cloud S3 (хранение ≥ 5 лет)")}
                </h3>
                {documents
                ->Array.map((doc: Domain.documentRecord) =>
                  <div
                    key={doc.id}
                    style={{
                      padding: "10px 0",
                      borderBottom: "1px solid #f1f5f9",
                    }}>
                    <div className="row">
                      <strong> {React.string(doc.title)} </strong>
                      <span className="badge badge-neutral">
                        {React.string("до " ++ doc.retention_until)}
                      </span>
                    </div>
                    <p className="muted">
                      {React.string(doc.s3_bucket ++ "/" ++ doc.s3_key)}
                    </p>
                  </div>
                )
                ->React.array}
              </div>
            </div>

            <div>
              <form className="card" onSubmit={e => {let _ = onUploadDoc(e, s)}}>
                <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                  {React.string("Загрузить документ (PS Cloud S3)")}
                </h3>
                <div className="field">
                  <label> {React.string("Название документа")} </label>
                  <input
                    className="input"
                    value={docTitle}
                    onChange={e => setDocTitle(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Имя файла")} </label>
                  <input
                    className="input"
                    value={docFile}
                    onChange={e => setDocFile(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Срок действия (для автоконтроля)")} </label>
                  <input
                    className="input"
                    type_="date"
                    value={docExp}
                    onChange={e => setDocExp(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <button className="btn btn-primary" type_="submit">
                  {React.string("Запросить PS Cloud S3 upload URL")}
                </button>
              </form>

              <div className="card">
                <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                  {React.string("Панель модерации (демо админа)")}
                </h3>
                <div className="field">
                  <label> {React.string("Комментарий (обязателен при отказе/обновлении)")} </label>
                  <input
                    className="input"
                    value={modNote}
                    placeholder="Например: загрузите актуальный приказ руководителя"
                    onChange={e => setModNote(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="row">
                  <button
                    className="btn btn-emerald"
                    onClick={_ => {let _ = onModerate("verified", s)}}>
                    {React.string("Подтвердить (Проверен)")}
                  </button>
                  <button
                    className="btn btn-outline"
                    onClick={_ => {let _ = onModerate("update_required", s)}}>
                    {React.string("Запросить обновление")}
                  </button>
                </div>
              </div>
            </div>
          </div>

        | Vehicles =>
          <div className="grid-2">
            <div>
              {vehicles
              ->Array.map((v: Domain.vehicle) =>
                <div key={v.id} className="card">
                  <div className="row">
                    <strong> {React.string(v.brand_model ++ " (" ++ v.plate_number ++ ")")} </strong>
                    <span className="badge">
                      {React.string(Domain.verificationLabelRu(v.verification_status))}
                    </span>
                  </div>
                  <p className="muted">
                    {React.string(
                      v.body_type ++
                      " • " ++
                      Float.toString(v.capacity_tons) ++
                      " т / " ++
                      Float.toString(v.volume_m3) ++
                      " м³ • Основание: " ++
                      v.ownership_basis,
                    )}
                  </p>
                </div>
              )
              ->React.array}
            </div>
            <form className="card" onSubmit={e => {let _ = onAddVehicle(e, s)}}>
              <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                {React.string("Добавить автомобиль")}
              </h3>
              <div className="field">
                <label> {React.string("Марка и модель")} </label>
                <input
                  className="input"
                  value={vehBrand}
                  onChange={e => setVehBrand(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="field">
                <label> {React.string("Госномер")} </label>
                <input
                  className="input"
                  value={vehPlate}
                  onChange={e => setVehPlate(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Кузов")} </label>
                  <select
                    className="select"
                    value={vehBody}
                    onChange={e => setVehBody(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="tent"> {React.string("Тент")} </option>
                    <option value="reefer"> {React.string("Рефрижератор")} </option>
                    <option value="isotherm"> {React.string("Изотерм")} </option>
                    <option value="flatbed"> {React.string("Бортовой")} </option>
                  </select>
                </div>
                <div className="field">
                  <label> {React.string("Основание владения")} </label>
                  <select
                    className="select"
                    value={vehOwner}
                    onChange={e => setVehOwner(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="owned"> {React.string("Собственность")} </option>
                    <option value="leased"> {React.string("Лизинг")} </option>
                    <option value="rented"> {React.string("Аренда")} </option>
                  </select>
                </div>
              </div>
              <button className="btn btn-primary" type_="submit">
                {React.string("Сохранить в автопарк")}
              </button>
            </form>
          </div>

        | Drivers =>
          <div className="grid-2">
            <div>
              {drivers
              ->Array.map((d: Domain.driver) =>
                <div key={d.id} className="card">
                  <div className="row">
                    <strong> {React.string(d.full_name)} </strong>
                    <span className="badge">
                      {React.string(Domain.verificationLabelRu(d.verification_status))}
                    </span>
                  </div>
                  <p className="muted">
                    {React.string(
                      "ИИН " ++
                      d.iin ++
                      " • " ++
                      d.phone ++
                      " • ВУ " ++
                      d.license_number ++
                      " (до " ++
                      d.license_expires_at ++ ")",
                    )}
                  </p>
                  <div style={{marginTop: "10px"}}>
                    <button
                      className="btn btn-outline"
                      onClick={_ => {let _ = onInviteDriver(d.id, s)}}>
                      {React.string("Отправить SMS-приглашение водителю")}
                    </button>
                  </div>
                </div>
              )
              ->React.array}
            </div>
            <form className="card" onSubmit={e => {let _ = onAddDriver(e, s)}}>
              <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                {React.string("Добавить водителя")}
              </h3>
              <div className="field">
                <label> {React.string("ФИО")} </label>
                <input
                  className="input"
                  value={drvName}
                  onChange={e => setDrvName(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("ИИН (12 цифр)")} </label>
                  <input
                    className="input"
                    value={drvIin}
                    onChange={e => setDrvIin(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Телефон")} </label>
                  <input
                    className="input"
                    value={drvPhone}
                    onChange={e => setDrvPhone(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Номер ВУ")} </label>
                  <input
                    className="input"
                    value={drvLic}
                    onChange={e => setDrvLic(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Срок действия ВУ")} </label>
                  <input
                    className="input"
                    type_="date"
                    value={drvExp}
                    onChange={e => setDrvExp(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
              </div>
              <button className="btn btn-primary" type_="submit">
                {React.string("Добавить водителя")}
              </button>
            </form>
          </div>

        | Calendar =>
          <div className="grid-2">
            <div>
              {calendarEntries
              ->Array.map((entry: Domain.calendarEntry) =>
                <div key={entry.id} className="card">
                  <div className="row">
                    <strong> {React.string("Статус: " ++ entry.status)} </strong>
                    <span className="badge badge-neutral">
                      {React.string(entry.starts_at ++ " → " ++ entry.ends_at)}
                    </span>
                  </div>
                  <p className="muted">
                    {React.string(entry.note->Option.getOr("Без комментария"))}
                  </p>
                </div>
              )
              ->React.array}
            </div>
            <form className="card" onSubmit={e => {let _ = onAddCalendar(e, s)}}>
              <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                {React.string("Добавить слот доступности автопарка")}
              </h3>
              <div className="field">
                <label> {React.string("Статус ТС")} </label>
                <select
                  className="select"
                  value={calStatus}
                  onChange={e => setCalStatus(_ => JsxEvent.Form.target(e)["value"])}>
                  <option value="free"> {React.string("Свободен")} </option>
                  <option value="assigned"> {React.string("Назначен на рейс")} </option>
                  <option value="in_transit"> {React.string("В пути")} </option>
                  <option value="repair"> {React.string("На ремонте")} </option>
                </select>
              </div>
              <div className="field">
                <label> {React.string("Комментарий")} </label>
                <input
                  className="input"
                  value={calNote}
                  onChange={e => setCalNote(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <button className="btn btn-primary" type_="submit">
                {React.string("Сохранить в календарь")}
              </button>
            </form>
          </div>

        | Cargos =>
          <div className="grid-2">
            <div>
              <div className="card">
                <div className="row">
                  <strong> {React.string("PostGIS Автоподбор и Обратные загрузки")} </strong>
                  <div className="row">
                    <select
                      className="select"
                      style={{width: "150px"}}
                      value={matchCity}
                      onChange={e => setMatchCity(_ => JsxEvent.Form.target(e)["value"])}>
                      <option value="Алматы"> {React.string("Алматы")} </option>
                      <option value="Москва"> {React.string("Москва")} </option>
                      <option value="Астана"> {React.string("Астана")} </option>
                      <option value="Шымкент"> {React.string("Шымкент")} </option>
                    </select>
                    <button
                      className="btn btn-emerald"
                      onClick={_ => {let _ = onRunMatch()}}>
                      {React.string("Подобрать")}
                    </button>
                  </div>
                </div>
                {matches
                ->Array.map((m: Domain.matchedCargo) =>
                  <div
                    key={m.cargo.id}
                    style={{paddingTop: "10px", marginTop: "10px", borderTop: "1px solid #f1f5f9"}}>
                    <div className="row">
                      <strong>
                        {React.string(m.cargo.origin_city ++ " → " ++ m.cargo.destination_city)}
                      </strong>
                      <span className="badge">
                        {React.string("Совпадение " ++ Int.toString(m.match_score) ++ "%")}
                      </span>
                    </div>
                    <p className="muted">
                      {React.string(
                        m.reason ++
                        " • До загрузки: " ++
                        Float.toString(m.distance_to_origin_km) ++ " км",
                      )}
                    </p>
                  </div>
                )
                ->React.array}
              </div>

              {cargos
              ->Array.map((cargo: Domain.cargoSummary) =>
                <article key={cargo.id} className="card">
                  <div className="row">
                    <strong>
                      {React.string(cargo.origin_city ++ " → " ++ cargo.destination_city)}
                    </strong>
                    <strong> {React.string(Domain.formatKzt(cargo.price_kzt))} </strong>
                  </div>
                  <p className="muted">
                    {React.string(
                      cargo.cargo_name ++
                      " • " ++
                      Float.toString(cargo.weight_tons) ++
                      " т • " ++
                      cargo.shipper_name ++
                      " (" ++
                      Domain.verificationLabelRu(cargo.shipper_verification) ++ ")",
                    )}
                  </p>
                  <div style={{marginTop: "10px"}}>
                    <button
                      className="btn btn-outline"
                      onClick={_ => {let _ = onLoadBids(cargo.id, s)}}>
                      {React.string("Торги / Предложить ставку")}
                    </button>
                  </div>
                  {selectedCargoId == Some(cargo.id)
                    ? <div
                        style={{
                          marginTop: "12px",
                          paddingTop: "12px",
                          borderTop: "1px dashed #cbd5e1",
                        }}>
                        <form
                          className="row"
                          style={{marginBottom: "10px"}}
                          onSubmit={e => {let _ = onPlaceBid(e, cargo.id, s)}}>
                          <input
                            className="input"
                            style={{width: "140px"}}
                            value={bidPrice}
                            onChange={e => setBidPrice(_ => JsxEvent.Form.target(e)["value"])}
                          />
                          <input
                            className="input"
                            style={{flex: "1"}}
                            value={bidComment}
                            onChange={e => setBidComment(_ => JsxEvent.Form.target(e)["value"])}
                          />
                          <button className="btn btn-emerald" type_="submit">
                            {React.string("Ставка")}
                          </button>
                        </form>
                        {cargoBids
                        ->Array.map((b: Domain.cargoBid) =>
                          <div
                            key={b.id}
                            className="row"
                            style={{
                              padding: "8px 0",
                              borderTop: "1px solid #f1f5f9",
                            }}>
                            <div>
                              <strong> {React.string(b.carrier_name)} </strong>
                              <span className="muted">
                                {React.string(
                                  " • " ++
                                  Domain.formatKzt(b.offered_price_kzt) ++
                                  " • " ++
                                  b.status,
                                )}
                              </span>
                            </div>
                            {b.status == "pending"
                              ? <button
                                  className="btn btn-primary"
                                  onClick={_ => {let _ = onAcceptBid(b.id, s)}}>
                                  {React.string("Принять → Создать рейс")}
                                </button>
                              : <span className="badge"> {React.string(b.status)} </span>}
                          </div>
                        )
                        ->React.array}
                      </div>
                    : React.null}
                </article>
              )
              ->React.array}
            </div>

            <form className="card" onSubmit={e => {let _ = onPostCargo(e, s)}}>
              <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                {React.string("Опубликовать груз (PostgreSQL + PostGIS)")}
              </h3>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Откуда")} </label>
                  <input
                    className="input"
                    value={cargoOrigin}
                    onChange={e => setCargoOrigin(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Куда")} </label>
                  <input
                    className="input"
                    value={cargoDest}
                    onChange={e => setCargoDest(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
              </div>
              <div className="field">
                <label> {React.string("Наименование груза")} </label>
                <input
                  className="input"
                  value={cargoName}
                  onChange={e => setCargoName(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Коридор")} </label>
                  <select
                    className="select"
                    value={cargoCorridor}
                    onChange={e => setCargoCorridor(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="KZ-CN"> {React.string("KZ-CN")} </option>
                    <option value="KZ-RU"> {React.string("KZ-RU")} </option>
                    <option value="RU-KZ"> {React.string("RU-KZ (обратка)")} </option>
                    <option value="KZ-UZ"> {React.string("KZ-UZ")} </option>
                    <option value="KZ"> {React.string("По РК")} </option>
                  </select>
                </div>
                <div className="field">
                  <label> {React.string("Стоимость (₸) / Модель")} </label>
                  <div className="row" style={{flexWrap: "nowrap"}}>
                    <input
                      className="input"
                      value={cargoPrice}
                      onChange={e => setCargoPrice(_ => JsxEvent.Form.target(e)["value"])}
                    />
                    <select
                      className="select"
                      style={{width: "100px"}}
                      value={cargoModel}
                      onChange={e => setCargoModel(_ => JsxEvent.Form.target(e)["value"])}>
                      <option value="SAFE"> {React.string("SAFE")} </option>
                      <option value="FREE"> {React.string("FREE")} </option>
                    </select>
                  </div>
                </div>
              </div>
              <button className="btn btn-primary" type_="submit">
                {React.string("Опубликовать груз")}
              </button>
            </form>
          </div>

        | Trucks =>
          <div className="grid-2">
            <div>
              {trucks
              ->Array.map((t: Domain.truckAvailability) =>
                <article key={t.id} className="card">
                  <div className="row">
                    <strong>
                      {React.string(t.vehicle_label ++ " (" ++ t.plate_number ++ ")")}
                    </strong>
                    <span className="badge">
                      {React.string(Domain.verificationLabelRu(t.carrier_verification))}
                    </span>
                  </div>
                  <p className="muted">
                    {React.string(
                      "Локация: " ++
                      t.location_city ++
                      " • с " ++
                      t.available_from ++
                      " • " ++
                      t.carrier_name,
                    )}
                  </p>
                </article>
              )
              ->React.array}
            </div>
            <form className="card" onSubmit={e => {let _ = onPostTruck(e, s)}}>
              <h3 style={{marginBottom: "10px", fontSize: "15px"}}>
                {React.string("Разместить свободную машину (без повторного ввода)")}
              </h3>
              <div className="field">
                <label> {React.string("Город нахождения")} </label>
                <input
                  className="input"
                  value={truckCity}
                  onChange={e => setTruckCity(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="field">
                <label> {React.string("Свободна с даты")} </label>
                <input
                  className="input"
                  type_="date"
                  value={truckDate}
                  onChange={e => setTruckDate(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <button className="btn btn-emerald" type_="submit">
                {React.string("Опубликовать свободное ТС")}
              </button>
            </form>
          </div>

        | Shipments =>
          <div>
            {switch activeCard {
            | Some(card) =>
              <div className="card" style={{borderColor: "#93c5fd", background: "#f8fafc"}}>
                <div className="row" style={{marginBottom: "10px"}}>
                  <div>
                    <span className="badge badge-neutral" style={{marginRight: "8px"}}>
                      {React.string("ЕДИНАЯ КАРТОЧКА • " ++ card.shipment.code)}
                    </span>
                    <strong>
                      {React.string(
                        card.shipment.origin_city ++ " → " ++ card.shipment.destination_city,
                      )}
                    </strong>
                  </div>
                  <div className="row">
                    <span className="badge">
                      {React.string(Domain.stageLabelRu(card.shipment.stage))}
                    </span>
                    <button
                      className="btn btn-outline"
                      onClick={_ => setActiveCard(_ => None)}>
                      {React.string("Закрыть")}
                    </button>
                  </div>
                </div>

                <p className="muted" style={{marginBottom: "12px"}}>
                  {React.string(
                    "Заказчик: " ++
                    card.shipper_name ++
                    " (БИН " ++
                    card.shipper_bin ++
                    ") • Перевозчик: " ++
                    card.carrier_name ++
                    " (БИН " ++
                    card.carrier_bin ++ ")",
                  )}
                </p>

                <div className="row" style={{marginBottom: "14px"}}>
                  <button
                    className="btn btn-primary"
                    onClick={_ => {let _ = onGenerateDoc(card.shipment.code, "dogovor_zayavka", s)}}>
                    {React.string("+ Договор-заявка")}
                  </button>
                  <button
                    className="btn btn-outline"
                    onClick={_ => {let _ = onGenerateDoc(card.shipment.code, "avr", s)}}>
                    {React.string("+ АВР")}
                  </button>
                  <button
                    className="btn btn-outline"
                    onClick={_ => {let _ = onGenerateDoc(card.shipment.code, "cmr_draft", s)}}>
                    {React.string("+ CMR")}
                  </button>
                  <button
                    className="btn btn-emerald"
                    onClick={_ => {let _ = onExportBundle(card.shipment.code, s)}}>
                    <Icons.Icon name="download" size={14} />
                    {React.string("Выгрузить комплект (.zip)")}
                  </button>
                </div>

                <div className="grid-2">
                  <div className="card">
                    <h3 style={{fontSize: "14px", marginBottom: "8px"}}>
                      {React.string(
                        "Документы и ЭЦП (" ++ Int.toString(Array.length(card.documents)) ++ ")",
                      )}
                    </h3>
                    {card.documents
                    ->Array.map((doc: Domain.documentRecord) =>
                      <div
                        key={doc.id}
                        style={{padding: "8px 0", borderBottom: "1px solid #f1f5f9"}}>
                        <div className="row">
                          <strong> {React.string(doc.title)} </strong>
                          <span className={doc.eds_signed ? "badge" : "badge badge-warn"}>
                            {doc.eds_signed ? <Icons.Icon name="check" size={13} /> : React.null}
                            {React.string(doc.eds_signed ? "ЭЦП" : "Без ЭЦП")}
                          </span>
                        </div>
                        <p className="muted inline-icon">
                          <span> {React.string("Хранение до " ++ doc.retention_until)} </span>
                          {doc.legal_hold
                            ? <span className="inline-icon" style={{color: "#b45309", fontWeight: "600"}}>
                                <Icons.Icon name="lock" size={12} />
                                {React.string("Legal Hold")}
                              </span>
                            : React.null}
                        </p>
                        <div className="row" style={{marginTop: "6px"}}>
                          {doc.eds_signed
                            ? React.null
                            : <button
                                className="btn btn-primary"
                                onClick={_ => {let _ = onSignEds(doc.id, card.shipment.code, s)}}>
                                <Icons.Icon name="shield-check" size={14} />
                                {React.string("Подписать ЭЦП")}
                              </button>}
                          <button
                            className="btn btn-outline"
                            onClick={_ => {let _ = onToggleLegalHold(doc, card.shipment.code, s)}}>
                            <Icons.Icon name={doc.legal_hold ? "unlock" : "lock"} size={14} />
                            {React.string(doc.legal_hold ? "Снять Legal Hold" : "Legal Hold")}
                          </button>
                        </div>
                      </div>
                    )
                    ->React.array}
                  </div>

                  <div className="card">
                    <h3 style={{fontSize: "14px", marginBottom: "8px"}}>
                      {React.string(
                        "Единый чат рейса (" ++ Int.toString(Array.length(card.messages)) ++ ")",
                      )}
                    </h3>
                    <div style={{maxHeight: "220px", overflowY: "auto", marginBottom: "10px"}}>
                      {card.messages
                      ->Array.map((m: Domain.chatMessage) =>
                        <div
                          key={m.id}
                          style={{
                            padding: "7px 10px",
                            marginBottom: "6px",
                            background: "#f8fafc",
                            borderRadius: "8px",
                            border: "1px solid #e2e8f0",
                          }}>
                          <div style={{fontSize: "11px", color: "#64748b"}}>
                            <strong> {React.string(m.sender_name)} </strong>
                            {React.string(" (" ++ m.sender_role_label ++ ")")}
                          </div>
                          <div style={{fontSize: "13px", marginTop: "2px"}}>
                            {React.string(m.body)}
                          </div>
                        </div>
                      )
                      ->React.array}
                    </div>
                    <form
                      className="row"
                      onSubmit={e => {let _ = onSendChat(e, card.shipment.code, s)}}>
                      <input
                        className="input"
                        style={{flex: "1"}}
                        value={chatText}
                        placeholder="Сообщение в чат рейса..."
                        onChange={e => setChatText(_ => JsxEvent.Form.target(e)["value"])}
                      />
                      <button className="btn btn-primary" type_="submit">
                        {React.string("Отправить")}
                      </button>
                    </form>
                  </div>
                </div>

                {switch logisticsBundle {
                | Some(lb) =>
                  <div className="grid-2" style={{marginBottom: "14px"}}>
                    <div className="card" style={{marginBottom: "0"}}>
                      <h3 style={{fontSize: "14px", marginBottom: "6px"}}>
                        {React.string("Граница и CarGoRuqsat (" ++ lb.corridor ++ ")")}
                      </h3>
                      <p className="muted" style={{fontSize: "11px", marginBottom: "8px"}}>
                        {React.string(
                          "CarGoRuqsat — электронная очередь РК на выезд; требования КНР оформляются отдельно. Ключи ЭЦП и пароли не хранятся.",
                        )}
                      </p>
                      {lb.border_bookings
                      ->Array.map((b: Domain.borderBooking) =>
                        <div
                          key={b.id}
                          style={{
                            padding: "8px",
                            border: "1px solid #e2e8f0",
                            borderRadius: "8px",
                            marginBottom: "8px",
                          }}>
                          <div className="row">
                            <strong> {React.string(b.checkpoint)} </strong>
                            <span className={b.status == "booked" ? "badge" : "badge badge-warn"}>
                              {b.status == "booked" ? <Icons.Icon name="check" size={13} /> : React.null}
                              {React.string(b.status == "booked" ? "Талон получен" : "Подготовлено")}
                            </span>
                          </div>
                          <p className="muted" style={{fontSize: "12px"}}>
                            {React.string(
                              b.driver_name ++
                              " • " ++
                              b.tractor_plate ++
                              " • Слот: " ++
                              b.slot_at ++
                              switch b.external_ticket_no {
                              | Some(t) => " • Талон №" ++ t
                              | None => ""
                              },
                            )}
                          </p>
                          <div className="row" style={{marginTop: "6px"}}>
                            {switch b.handoff_url {
                            | Some(u) =>
                              <a
                                href={u}
                                target="_blank"
                                className="btn btn-outline"
                                style={{fontSize: "12px", textDecoration: "none"}}>
                                {React.string("Открыть CarGoRuqsat")}
                                <Icons.Icon name="external-link" size={13} />
                              </a>
                            | None => React.null
                            }}
                            {b.status != "booked"
                              ? <button
                                  className="btn btn-emerald"
                                  onClick={_ => {
                                    let _ = onConfirmBorderTicket(b.id, card.shipment.code, s)
                                  }}>
                                  {React.string("Загрузить талон")}
                                </button>
                              : React.null}
                          </div>
                        </div>
                      )
                      ->React.array}
                      <form
                        onSubmit={e => {let _ = onPrepareBorder(e, card.shipment.code, s)}}
                        style={{marginTop: "8px", paddingTop: "8px", borderTop: "1px solid #f1f5f9"}}>
                        <div className="grid-2">
                          <select
                            className="select"
                            value={borderCheckpoint}
                            onChange={e => setBorderCheckpoint(_ => JsxEvent.Form.target(e)["value"])}>
                            <option value="ПП «Нур Жолы» — Хоргос">
                              {React.string("ПП «Нур Жолы» — Хоргос")}
                            </option>
                            <option value="ПП «Достык» — Алашанькоу">
                              {React.string("ПП «Достык» — Алашанькоу")}
                            </option>
                            <option value="ПП «Бахты» — Покиту">
                              {React.string("ПП «Бахты» — Покиту")}
                            </option>
                            <option value="ПП «Майкапчагай» — Зимунай">
                              {React.string("ПП «Майкапчагай» — Зимунай")}
                            </option>
                          </select>
                          <input
                            className="input"
                            value={borderSlot}
                            onChange={e => setBorderSlot(_ => JsxEvent.Form.target(e)["value"])}
                          />
                        </div>
                        <button className="btn btn-primary" type_="submit" style={{marginTop: "6px"}}>
                          {React.string("Подготовить очередь CarGoRuqsat")}
                        </button>
                      </form>
                      <div style={{marginTop: "8px"}}>
                        <strong style={{fontSize: "12px"}}>
                          {React.string("Обязательные документы по коридору:")}
                        </strong>
                        {lb.required_permits
                        ->Array.mapWithIndex((req, idx) =>
                          <p key={Int.toString(idx)} className="muted" style={{fontSize: "11px"}}>
                            {React.string("• " ++ req)}
                          </p>
                        )
                        ->React.array}
                      </div>
                    </div>

                    <div className="card" style={{marginBottom: "0"}}>
                      <h3 style={{fontSize: "14px", marginBottom: "6px"}}>
                        {React.string("Страхование груза и SAFE-эскроу")}
                      </h3>
                      {switch lb.safe_escrow {
                      | Some(esc) =>
                        <div
                          style={{
                            padding: "8px",
                            background: "#f8fafc",
                            border: "1px solid #cbd5e1",
                            borderRadius: "8px",
                            marginBottom: "10px",
                          }}>
                          <div className="row">
                            <strong> {React.string("SAFE • " ++ esc.provider_name)} </strong>
                            <span className="badge">
                              {React.string(Domain.escrowStatusLabelRu(esc.status))}
                            </span>
                          </div>
                          <p className="muted" style={{fontSize: "12px"}}>
                            {React.string(
                              "Сумма: " ++
                              Domain.formatKzt(esc.gross_amount_kzt) ++
                              " • Комиссия: " ++
                              Domain.formatKzt(esc.platform_fee_kzt) ++
                              " • Перевозчику: " ++
                              Domain.formatKzt(esc.carrier_payout_kzt),
                            )}
                          </p>
                          <div className="row" style={{marginTop: "6px", flexWrap: "wrap"}}>
                            <button
                              className="btn btn-outline"
                              onClick={_ => {let _ = onSafeAction(card.shipment.code, "reserve", s)}}>
                              {React.string("Резерв эскроу")}
                            </button>
                            <button
                              className="btn btn-emerald"
                              onClick={_ => {
                                let _ = onSafeAction(
                                  card.shipment.code,
                                  "confirm_delivery_and_release",
                                  s,
                                )
                              }}>
                              {React.string("Подтвердить доставку и выплатить")}
                            </button>
                          </div>
                        </div>
                      | None => React.null
                      }}

                      <form
                        onSubmit={e => {let _ = onQuoteInsurance(e, card.shipment.code, s)}}
                        style={{marginBottom: "8px"}}>
                        <div className="grid-2">
                          <select
                            className="select"
                            value={insurerName}
                            onChange={e => setInsurerName(_ => JsxEvent.Form.target(e)["value"])}>
                            <option value="АО «Евразия»"> {React.string("АО «Евразия»")} </option>
                            <option value="АО «Халык-Казахинстрах»">
                              {React.string("АО «Халык-Казахинстрах»")}
                            </option>
                            <option value="АО «Номад Иншуранс»">
                              {React.string("АО «Номад Иншуранс»")}
                            </option>
                          </select>
                          <input
                            className="input"
                            value={insCargoValue}
                            placeholder="Стоимость груза (₸)"
                            onChange={e => setInsCargoValue(_ => JsxEvent.Form.target(e)["value"])}
                          />
                        </div>
                        <div className="row" style={{marginTop: "6px"}}>
                          <select
                            className="select"
                            style={{flex: "1"}}
                            value={insCoverage}
                            onChange={e => setInsCoverage(_ => JsxEvent.Form.target(e)["value"])}>
                            <option value="all_risks"> {React.string("С ответственностью за все риски (0.22%)")} </option>
                            <option value="named_perils"> {React.string("Поименованные риски (0.14%)")} </option>
                          </select>
                          <button className="btn btn-primary" type_="submit">
                            {React.string("Застраховать груз")}
                          </button>
                        </div>
                      </form>
                      {lb.insurance_policies
                      ->Array.map((pol: Domain.insurancePolicy) =>
                        <div
                          key={pol.id}
                          style={{
                            padding: "8px",
                            border: "1px solid #e2e8f0",
                            borderRadius: "8px",
                            marginBottom: "6px",
                          }}>
                          <div className="row">
                            <strong>
                              {React.string(
                                pol.insurer_name ++ " • Премия " ++ Domain.formatKzt(pol.premium_kzt),
                              )}
                            </strong>
                            <span
                              className={pol.status == "active_policy" ? "badge" : "badge badge-warn"}>
                              {pol.status == "active_policy"
                                ? <Icons.Icon name="check" size={13} />
                                : React.null}
                              {React.string(
                                pol.status == "active_policy"
                                  ? "Полис активен"
                                  : "Предварительный расчёт",
                              )}
                            </span>
                          </div>
                          <p className="muted" style={{fontSize: "11px"}}>
                            {React.string(
                              switch pol.policy_number {
                              | Some(no) => "Полис №" ++ no ++ " (сохранён в архиве)"
                              | None => pol.legal_disclaimer
                              },
                            )}
                          </p>
                          {pol.status != "active_policy"
                            ? <button
                                className="btn btn-emerald"
                                style={{marginTop: "6px"}}
                                onClick={_ => {
                                  let _ = onActivateInsurance(pol.id, card.shipment.code, s)
                                }}>
                                {React.string("Оплатить и выпустить полис")}
                              </button>
                            : React.null}
                        </div>
                      )
                      ->React.array}

                      <div
                        style={{
                          marginTop: "10px",
                          paddingTop: "8px",
                          borderTop: "1px solid #f1f5f9",
                        }}>
                        <div className="row" style={{marginBottom: "6px"}}>
                          <strong style={{fontSize: "13px"}}>
                            {React.string("GPS-трекинг и контроль водителя")}
                          </strong>
                          <button
                            className="btn btn-outline"
                            onClick={_ => {
                              let _ = onToggleGpsSharing(
                                card.shipment.code,
                                !lb.gps_sharing_enabled,
                                s,
                              )
                            }}>
                            {React.string(
                              lb.gps_sharing_enabled ? "GPS: Вкл (выключить)" : "GPS: Выкл (включить)",
                            )}
                          </button>
                        </div>
                        {switch lb.gps_share_url {
                        | Some(url) =>
                          <p className="muted" style={{fontSize: "11px"}}>
                            {React.string("Временная ссылка отслеживания: " ++ url)}
                          </p>
                        | None => React.null
                        }}
                        <div className="row" style={{marginTop: "6px"}}>
                          <input
                            className="input"
                            style={{flex: "1"}}
                            value={gpsLabel}
                            onChange={e => setGpsLabel(_ => JsxEvent.Form.target(e)["value"])}
                          />
                          <button
                            className="btn btn-primary"
                            onClick={_ => {let _ = onSendGpsPing(card.shipment.code, s)}}>
                            {React.string("Отправить GPS-точку")}
                          </button>
                        </div>
                        {lb.gps_pings
                        ->Array.map((gp: Domain.gpsPing) =>
                          <p key={Int.toString(gp.id)} className="muted inline-icon" style={{fontSize: "11px", marginTop: "4px"}}>
                            <Icons.Icon name="map-pin" size={13} color="#2563eb" />
                            <span>
                              {React.string(
                                gp.location_label ++
                                " (" ++
                                Float.toString(gp.lat) ++
                                ", " ++
                                Float.toString(gp.lng) ++
                                " • " ++
                                Float.toString(gp.speed_kmh) ++
                                " км/ч)",
                              )}
                            </span>
                          </p>
                        )
                        ->React.array}
                      </div>
                    </div>
                  </div>
                | None => React.null
                }}

                <div className="card" style={{marginBottom: "0"}}>
                  <h3 style={{fontSize: "14px", marginBottom: "8px"}}>
                    {React.string(
                      "Журнал действий / Аудит (" ++ Int.toString(Array.length(card.audit_log)) ++ ")",
                    )}
                  </h3>
                  {card.audit_log
                  ->Array.map((ev: Domain.auditEvent) =>
                    <p key={Int.toString(ev.id)} className="muted">
                      {React.string(ev.created_at ++ " • " ++ ev.actor_label ++ ": " ++ ev.summary)}
                    </p>
                  )
                  ->React.array}
                </div>
              </div>
            | None => React.null
            }}

            {shipments
            ->Array.map((sh: Domain.shipmentSummary) =>
              <article key={sh.id} className="card">
                <div className="row">
                  <div>
                    <span className="badge badge-neutral" style={{marginRight: "8px"}}>
                      {React.string(sh.code)}
                    </span>
                    <strong> {React.string(sh.origin_city ++ " → " ++ sh.destination_city)} </strong>
                  </div>
                  <div className="row">
                    <span className="badge"> {React.string(Domain.stageLabelRu(sh.stage))} </span>
                    <button
                      className="btn btn-primary"
                      onClick={_ => {let _ = onOpenUnifiedCard(sh.code, s)}}>
                      {React.string("Единая карточка →")}
                    </button>
                  </div>
                </div>
                <p className="muted">
                  {React.string(
                    "Стоимость: " ++
                    Domain.formatKzt(sh.agreed_price_kzt) ++
                    " • Комиссия: " ++
                    Domain.formatKzt(sh.platform_fee_kzt) ++
                    " • К выплате перевозчику: " ++
                    Domain.formatKzt(sh.carrier_payout_kzt),
                  )}
                </p>
                <div
                  className="row"
                  style={{
                    marginTop: "12px",
                    paddingTop: "10px",
                    borderTop: "1px solid #f1f5f9",
                  }}>
                  <select
                    className="select"
                    style={{width: "110px"}}
                    value={reviewScore}
                    onChange={e => setReviewScore(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="5"> {React.string("★★★★★ (5)")} </option>
                    <option value="4"> {React.string("★★★★ (4)")} </option>
                    <option value="3"> {React.string("★★★ (3)")} </option>
                  </select>
                  <input
                    className="input"
                    style={{flex: "1"}}
                    value={reviewComment}
                    onChange={e => setReviewComment(_ => JsxEvent.Form.target(e)["value"])}
                  />
                  <button
                    className="btn btn-outline"
                    onClick={_ => {let _ = onSubmitReview(sh.id, s)}}>
                    {React.string("Оставить отзыв")}
                  </button>
                </div>
              </article>
            )
            ->React.array}
          </div>

        | Customs =>
          <div className="grid-2">
            <div>
              <div className="card row" style={{marginBottom: "12px"}}>
                <strong> {React.string("Проверенные таможенные брокеры (реестр КГД МФ РК)")} </strong>
                <select
                  className="select"
                  style={{width: "150px"}}
                  value={brokerCorridor}
                  onChange={e => {let _ = onFilterBrokers(JsxEvent.Form.target(e)["value"])}}>
                  <option value="ALL"> {React.string("Все коридоры")} </option>
                  <option value="KZ-CN"> {React.string("Казахстан — Китай")} </option>
                  <option value="KZ-RU"> {React.string("Казахстан — Россия")} </option>
                  <option value="KZ-UZ"> {React.string("Казахстан — Узбекистан")} </option>
                  <option value="KZ-EU"> {React.string("Казахстан — Европа")} </option>
                </select>
              </div>
              {brokers
              ->Array.map((b: Domain.customsBroker) =>
                <article key={b.id} className="card">
                  <div className="row">
                    <strong> {React.string(b.company_name)} </strong>
                    <span className="badge">
                      <Icons.Icon name="star" size={12} color="#d97706" />
                      {React.string(
                        Float.toString(b.rating_avg) ++
                        " (" ++
                        Int.toString(b.reviews_count) ++
                        ")",
                      )}
                    </span>
                  </div>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(
                      "БИН " ++
                      b.bin_iin ++
                      " • " ++
                      b.license_ref ++
                      " • Опыт " ++
                      Int.toString(b.experience_years) ++
                      " лет",
                    )}
                  </p>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(
                      "Пункты пропуска: " ++
                      Array.join(b.checkpoints, ", ") ++
                      " • Специализация: " ++
                      Array.join(b.specializations, ", "),
                    )}
                  </p>
                  <div className="row" style={{marginTop: "8px"}}>
                    <span className="badge badge-neutral">
                      {React.string(
                        switch b.base_fee_kzt {
                        | Some(fee) => "От " ++ Domain.formatKzt(fee)
                        | None => "По запросу"
                        },
                      )}
                    </span>
                    <button
                      className="btn btn-primary"
                      onClick={_ => {let _ = onRequestBroker(b.id, b.company_name, s)}}>
                      {React.string("Отправить запрос по рейсу")}
                    </button>
                  </div>
                </article>
              )
              ->React.array}
            </div>

            <div>
              <form className="card" onSubmit={e => {let _ = onAddPermit(e, s)}}>
                <h3 style={{fontSize: "15px", marginBottom: "10px"}}>
                  {React.string("Разрешительные документы и дозволы (автоконтроль сроков)")}
                </h3>
                <div className="grid-2">
                  <div className="field">
                    <label> {React.string("Тип разрешения")} </label>
                    <select
                      className="select"
                      value={prmKind}
                      onChange={e => setPrmKind(_ => JsxEvent.Form.target(e)["value"])}>
                      <option value="dozvol_bilateral"> {React.string("Двусторонний дозвол")} </option>
                      <option value="dozvol_transit"> {React.string("Транзитный дозвол")} </option>
                      <option value="oversize_special"> {React.string("Негабарит (спецразрешение)")} </option>
                      <option value="adr_dangerous"> {React.string("Опасный груз (ADR)")} </option>
                      <option value="tir_carnet"> {React.string("Книжка МДП (TIR Carnet)")} </option>
                    </select>
                  </div>
                  <div className="field">
                    <label> {React.string("Коридор")} </label>
                    <select
                      className="select"
                      value={prmCorridor}
                      onChange={e => setPrmCorridor(_ => JsxEvent.Form.target(e)["value"])}>
                      <option value="KZ-CN"> {React.string("KZ-CN (Китай)")} </option>
                      <option value="KZ-RU"> {React.string("KZ-RU (Россия)")} </option>
                      <option value="KZ-UZ"> {React.string("KZ-UZ (Узбекистан)")} </option>
                      <option value="KZ-EU"> {React.string("KZ-EU (Европа)")} </option>
                    </select>
                  </div>
                </div>
                <div className="grid-2">
                  <div className="field">
                    <label> {React.string("Номер документа")} </label>
                    <input
                      className="input"
                      value={prmNumber}
                      onChange={e => setPrmNumber(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                  <div className="field">
                    <label> {React.string("Действует до")} </label>
                    <input
                      className="input"
                      value={prmExpires}
                      onChange={e => setPrmExpires(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                </div>
                <button className="btn btn-emerald" type_="submit">
                  {React.string("Зарегистрировать дозвол")}
                </button>
              </form>

              {permits
              ->Array.map((p: Domain.intlPermit) =>
                <article key={p.id} className="card">
                  <div className="row">
                    <strong>
                      {React.string(Domain.permitKindLabelRu(p.permit_kind) ++ " №" ++ p.permit_number)}
                    </strong>
                    <span className="badge"> {React.string(p.corridor)} </span>
                  </div>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(
                      p.issuer ++
                      " • Действует до " ++
                      p.expires_at ++
                      switch p.shipment_code {
                      | Some(sc) => " • Рейс " ++ sc
                      | None => ""
                      },
                    )}
                  </p>
                </article>
              )
              ->React.array}
            </div>
          </div>

        | Archive =>
          <div>
            <form className="card row" onSubmit={e => {let _ = onSearchArchive(e, s)}}>
              <input
                className="input"
                style={{flex: "1"}}
                value={archiveQuery}
                placeholder="Поиск по БИН, компании, № договора, № рейса, CMR или OCR-тексту..."
                onChange={e => setArchiveQuery(_ => JsxEvent.Form.target(e)["value"])}
              />
              <select
                className="select"
                style={{width: "170px"}}
                value={archiveCat}
                onChange={e => setArchiveCat(_ => JsxEvent.Form.target(e)["value"])}>
                <option value="ALL"> {React.string("Все категории")} </option>
                <option value="contract"> {React.string("Договорные")} </option>
                <option value="transport"> {React.string("Транспортные (CMR/ТТН)")} </option>
                <option value="tax"> {React.string("Налоговые (АВР/ЭСФ)")} </option>
                <option value="border"> {React.string("Пограничные (CarGoRuqsat)")} </option>
                <option value="insurance"> {React.string("Страховые полисы")} </option>
                <option value="verification"> {React.string("Проверка компании")} </option>
              </select>
              <button className="btn btn-primary" type_="submit">
                {React.string("Найти в архиве")}
              </button>
            </form>

            {archiveItems
            ->Array.map((entry: Domain.archiveEntry) =>
              <article key={entry.document.id} className="card">
                <div className="row">
                  <strong> {React.string(entry.document.title)} </strong>
                  <div className="row">
                    <span className={entry.document.eds_signed ? "badge" : "badge badge-warn"}>
                      {entry.document.eds_signed ? <Icons.Icon name="check" size={13} /> : React.null}
                      {React.string(entry.document.eds_signed ? "ЭЦП проверена" : "Ожидает ЭЦП")}
                    </span>
                    {entry.document.legal_hold
                      ? <span className="badge badge-warn">
                          <Icons.Icon name="lock" size={13} />
                          {React.string("Legal Hold")}
                        </span>
                      : React.null}
                  </div>
                </div>
                <p className="muted">
                  {React.string(
                    entry.org_name ++
                    " (БИН " ++
                    entry.org_bin ++
                    ") • Хранение до " ++
                    entry.document.retention_until ++
                    " • " ++
                    entry.document.s3_bucket,
                  )}
                </p>
              </article>
            )
            ->React.array}
          </div>

        | Crm =>
          <div className="grid-2">
            <div>
              {crmLeads
              ->Array.map((lead: Domain.crmLead) =>
                <article key={lead.id} className="card">
                  <div className="row">
                    <strong> {React.string(lead.company_name)} </strong>
                    <select
                      className="select"
                      style={{width: "155px"}}
                      value={lead.stage}
                      onChange={e => {
                        let _ = onUpdateCrmStage(lead.id, JsxEvent.Form.target(e)["value"], s)
                      }}>
                      <option value="new"> {React.string("Новый лид")} </option>
                      <option value="contacted"> {React.string("Контакт")} </option>
                      <option value="proposal_sent"> {React.string("КП отправлено")} </option>
                      <option value="negotiation"> {React.string("Переговоры")} </option>
                      <option value="won"> {React.string("Подключён ✓")} </option>
                      <option value="lost"> {React.string("Отказ")} </option>
                    </select>
                  </div>
                  <p className="muted">
                    {React.string(
                      lead.industry ++
                      " • " ++
                      lead.contact_name ++
                      " (" ++
                      lead.phone ++
                      ") • Менеджер: " ++
                      lead.manager_name,
                    )}
                  </p>
                  {switch lead.proposal_summary {
                  | Some(prop) => <p className="muted"> {React.string("КП: " ++ prop)} </p>
                  | None => React.null
                  }}
                </article>
              )
              ->React.array}
            </div>

            <form className="card" onSubmit={e => {let _ = onAddCrmLead(e, s)}}>
              <h3 style={{fontSize: "15px", marginBottom: "10px"}}>
                {React.string("Добавить клиента в CRM отдела продаж")}
              </h3>
              <div className="field">
                <label> {React.string("Компания")} </label>
                <input
                  className="input"
                  value={crmCompany}
                  onChange={e => setCrmCompany(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("БИН")} </label>
                  <input
                    className="input"
                    value={crmBin}
                    onChange={e => setCrmBin(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Сегмент")} </label>
                  <select
                    className="select"
                    value={crmSegment}
                    onChange={e => setCrmSegment(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="shipper"> {React.string("Грузовладелец")} </option>
                    <option value="carrier"> {React.string("Перевозчик")} </option>
                    <option value="forwarder"> {React.string("Экспедитор")} </option>
                    <option value="broker"> {React.string("Таможенный брокер")} </option>
                  </select>
                </div>
              </div>
              <div className="grid-2">
                <div className="field">
                  <label> {React.string("Отрасль")} </label>
                  <input
                    className="input"
                    value={crmIndustry}
                    onChange={e => setCrmIndustry(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
                <div className="field">
                  <label> {React.string("Контактное лицо")} </label>
                  <input
                    className="input"
                    value={crmContact}
                    onChange={e => setCrmContact(_ => JsxEvent.Form.target(e)["value"])}
                  />
                </div>
              </div>
              <div className="field">
                <label> {React.string("Телефон")} </label>
                <input
                  className="input"
                  value={crmPhone}
                  onChange={e => setCrmPhone(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <div className="field">
                <label> {React.string("Коммерческое предложение / задача")} </label>
                <input
                  className="input"
                  value={crmProposal}
                  onChange={e => setCrmProposal(_ => JsxEvent.Form.target(e)["value"])}
                />
              </div>
              <button className="btn btn-emerald" type_="submit">
                {React.string("Создать лид в CRM")}
              </button>
            </form>
          </div>

        | AiDispatcher =>
          <div>
            <div className="grid-2" style={{marginBottom: "14px"}}>
              <div className="card">
                <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                  <Icons.Icon name="sparkles" size={16} color="#2563eb" />
                  {React.string("Создание заявки из текста или голоса (AI-диспетчер)")}
                </h3>
                <p className="muted" style={{fontSize: "12px", marginBottom: "8px"}}>
                  {React.string(
                    "Вставьте сообщение из WhatsApp/Telegram или продиктуйте голосом — AI автоматически соберёт заявку.",
                  )}
                </p>
                <form onSubmit={e => {let _ = onAiParseOrder(e, s)}}>
                  <div className="field">
                    <textarea
                      className="input"
                      rows={3}
                      value={aiInputText}
                      onChange={e => setAiInputText(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                  <div className="row">
                    <button className="btn btn-primary" type_="submit">
                      {React.string("Распознать AI-диспетчером")}
                    </button>
                    <button
                      type_="button"
                      className="btn btn-outline"
                      onClick={_ =>
                        setAiInputText(_ =>
                          "Алматы — Урумчи, 22 тонны, рефрижератор, продукты питания, загрузка 18 декабря"
                        )}>
                      <Icons.Icon name="mic" size={14} />
                      {React.string("Пример голосовой заявки KZ-CN")}
                    </button>
                  </div>
                </form>

                {switch aiParsed {
                | Some(p) =>
                  <div
                    style={{
                      marginTop: "12px",
                      padding: "10px",
                      background: "#f8fafc",
                      border: "1px solid #cbd5e1",
                      borderRadius: "8px",
                    }}>
                    <div className="row">
                      <strong>
                        {React.string(
                          p.origin_city ++ " → " ++ p.destination_city ++ " (" ++ p.corridor ++ ")",
                        )}
                      </strong>
                      <span className="badge">
                        {React.string("Точность " ++ Int.toString(Float.toInt(p.confidence *. 100.0)) ++ "%")}
                      </span>
                    </div>
                    <p className="muted" style={{fontSize: "12px", marginTop: "4px"}}>
                      {React.string(
                        p.cargo_name ++
                        " • " ++
                        Float.toString(p.weight_tons) ++
                        " т • Кузов: " ++
                        p.body_type ++
                        " • Загрузка: " ++
                        p.load_date,
                      )}
                    </p>
                    <p style={{fontSize: "13px", fontWeight: "600", marginTop: "4px"}}>
                      {React.string("Ориентировочная ставка: " ++ Domain.formatKzt(p.estimated_price_kzt))}
                    </p>
                    <p className="muted" style={{fontSize: "11px"}}>
                      {React.string(p.assistant_notes)}
                    </p>
                    <p className="muted" style={{fontSize: "11px", marginTop: "4px"}}>
                      {React.string(p.price_disclaimer)}
                    </p>
                    <button
                      className="btn btn-emerald"
                      style={{marginTop: "8px"}}
                      onClick={_ => {let _ = onPublishAiCargo(p, s)}}>
                      {React.string("Опубликовать груз на бирже")}
                    </button>
                  </div>
                | None => React.null
                }}
              </div>

              <div className="card">
                <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                  {React.string("AI-анализ ориентировочной стоимости (Раздел 5.3)")}
                </h3>
                <form onSubmit={e => {let _ = onAiPriceEstimate(e, s)}}>
                  <div className="grid-2">
                    <div className="field">
                      <label> {React.string("Откуда")} </label>
                      <input
                        className="input"
                        value={aiEstOrig}
                        onChange={e => setAiEstOrig(_ => JsxEvent.Form.target(e)["value"])}
                      />
                    </div>
                    <div className="field">
                      <label> {React.string("Куда")} </label>
                      <input
                        className="input"
                        value={aiEstDest}
                        onChange={e => setAiEstDest(_ => JsxEvent.Form.target(e)["value"])}
                      />
                    </div>
                  </div>
                  <div className="grid-2">
                    <div className="field">
                      <label> {React.string("Тип кузова")} </label>
                      <select
                        className="select"
                        value={aiEstBody}
                        onChange={e => setAiEstBody(_ => JsxEvent.Form.target(e)["value"])}>
                        <option value="tent"> {React.string("Тент 20т")} </option>
                        <option value="reefer"> {React.string("Рефрижератор")} </option>
                        <option value="container"> {React.string("Контейнер")} </option>
                        <option value="lowboy"> {React.string("Трал (негабарит)")} </option>
                      </select>
                    </div>
                    <div className="field">
                      <label> {React.string("Вес (тонн)")} </label>
                      <input
                        className="input"
                        value={aiEstWeight}
                        onChange={e => setAiEstWeight(_ => JsxEvent.Form.target(e)["value"])}
                      />
                    </div>
                  </div>
                  <div className="row" style={{marginBottom: "10px"}}>
                    <label style={{fontSize: "13px"}}>
                      <input
                        type_="checkbox"
                        checked={aiEstBackhaul}
                        onChange={e => setAiEstBackhaul(_ => JsxEvent.Form.target(e)["checked"])}
                      />
                      {React.string(" Учесть обратную / попутную загрузку (-15%)")}
                    </label>
                    <button className="btn btn-primary" type_="submit">
                      {React.string("Рассчитать ставку")}
                    </button>
                  </div>
                </form>

                {switch aiEstimate {
                | Some(est) =>
                  <div
                    style={{
                      padding: "10px",
                      background: "#f8fafc",
                      border: "1px solid #cbd5e1",
                      borderRadius: "8px",
                    }}>
                    <div className="row">
                      <strong>
                        {React.string(
                          "Рекомендуемая: " ++ Domain.formatKzt(est.recommended_kzt),
                        )}
                      </strong>
                      <span className="badge badge-neutral">
                        {React.string("~" ++ Int.toString(est.distance_km) ++ " км")}
                      </span>
                    </div>
                    <p className="muted" style={{fontSize: "12px"}}>
                      {React.string(
                        "Диапазон рынка: " ++
                        Domain.formatKzt(est.min_kzt) ++
                        " — " ++
                        Domain.formatKzt(est.max_kzt),
                      )}
                    </p>
                    {est.factors
                    ->Array.mapWithIndex((f, i) =>
                      <p key={Int.toString(i)} className="muted" style={{fontSize: "11px"}}>
                        {React.string("• " ++ f)}
                      </p>
                    )
                    ->React.array}
                    <p className="muted" style={{fontSize: "11px", marginTop: "4px"}}>
                      {React.string(est.disclaimer)}
                    </p>
                  </div>
                | None => React.null
                }}
              </div>
            </div>

            <div className="grid-2">
              <div className="card">
                <div className="row" style={{marginBottom: "8px"}}>
                  <h3 style={{fontSize: "15px"}}>
                    {React.string("AI-проверка комплектности документов (Раздел 5.4)")}
                  </h3>
                  <button
                    className="btn btn-primary"
                    onClick={_ => {let _ = onAiDocCheck("GRZ-2026-0842", s)}}>
                    {React.string("Проверить рейс GRZ-2026-0842")}
                  </button>
                </div>
                {switch aiDocReport {
                | Some(rep) =>
                  <div>
                    <div className="row" style={{marginBottom: "8px"}}>
                      <strong> {React.string("Рейс " ++ rep.shipment_code)} </strong>
                      <span className={rep.score_pct >= 80 ? "badge" : "badge badge-warn"}>
                        {React.string("Готовность комплекта: " ++ Int.toString(rep.score_pct) ++ "%")}
                      </span>
                    </div>
                    {rep.items
                    ->Array.map((it: Domain.aiDocCheckItem) =>
                      <div
                        key={it.check_code}
                        style={{
                          padding: "7px",
                          border: "1px solid #e2e8f0",
                          borderRadius: "6px",
                          marginBottom: "6px",
                        }}>
                        <div className="row">
                          <strong style={{fontSize: "13px"}}> {React.string(it.title)} </strong>
                          <span className={it.status == "ok" ? "badge" : "badge badge-warn"}>
                            <Icons.Icon
                              name={it.status == "ok"
                                ? "check"
                                : it.status == "warning"
                                ? "alert"
                                : "x-circle"}
                              size={13}
                            />
                            {React.string(
                              it.status == "ok"
                                ? "ОК"
                                : it.status == "warning"
                                ? "Проверить"
                                : "Отсутствует",
                            )}
                          </span>
                        </div>
                        <p className="muted" style={{fontSize: "11px"}}> {React.string(it.detail)} </p>
                      </div>
                    )
                    ->React.array}
                    <p className="muted" style={{fontSize: "11px", marginTop: "6px"}}>
                      {React.string(rep.human_review_disclaimer)}
                    </p>
                  </div>
                | None =>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(
                      "Нажмите «Проверить рейс GRZ-2026-0842», чтобы сверить договор, ЭЦП, CMR, CarGoRuqsat, страховку и АВР.",
                    )}
                  </p>
                }}
              </div>

              <div className="card">
                <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                  {React.string("AI-помощник логиста (Раздел 5.2)")}
                </h3>
                <form className="row" onSubmit={e => {let _ = onAskAiAssistant(e, s)}}>
                  <input
                    className="input"
                    style={{flex: "1"}}
                    value={aiQuestion}
                    onChange={e => setAiQuestion(_ => JsxEvent.Form.target(e)["value"])}
                  />
                  <button className="btn btn-primary" type_="submit">
                    {React.string("Спросить AI")}
                  </button>
                </form>
                {switch aiReply {
                | Some(rep) =>
                  <div
                    style={{
                      marginTop: "10px",
                      padding: "10px",
                      background: "#f8fafc",
                      borderRadius: "8px",
                      border: "1px solid #e2e8f0",
                    }}>
                    <p style={{fontSize: "13px"}}> {React.string(rep.answer)} </p>
                    <div style={{marginTop: "8px"}}>
                      {rep.suggested_actions
                      ->Array.mapWithIndex((act, idx) =>
                        <p key={Int.toString(idx)} className="muted" style={{fontSize: "12px"}}>
                          {React.string("→ " ++ act)}
                        </p>
                      )
                      ->React.array}
                    </div>
                  </div>
                | None => React.null
                }}
              </div>
            </div>
          </div>

        | Ecosystem =>
          <div className="grid-2">
            <div>
              <form className="card" onSubmit={e => {let _ = onBookWarehouseSlot(e, s)}}>
                <h3 style={{fontSize: "15px", marginBottom: "10px"}}>
                  {React.string("Электронная запись на склады и СВХ (Раздел 14)")}
                </h3>
                <div className="field">
                  <label> {React.string("Склад / терминал")} </label>
                  <select
                    className="select"
                    value={whName}
                    onChange={e => setWhName(_ => JsxEvent.Form.target(e)["value"])}>
                    <option value="СВХ «Алматы-Логистик Парк»">
                      {React.string("СВХ «Алматы-Логистик Парк»")}
                    </option>
                    <option value="Терминал «Хоргос — Восточные Ворота»">
                      {React.string("Терминал «Хоргос — Восточные Ворота»")}
                    </option>
                    <option value="Логистический центр «Астана-Склад»">
                      {React.string("Логистический центр «Астана-Склад»")}
                    </option>
                  </select>
                </div>
                <div className="grid-2">
                  <div className="field">
                    <label> {React.string("Город")} </label>
                    <input
                      className="input"
                      value={whCity}
                      onChange={e => setWhCity(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                  <div className="field">
                    <label> {React.string("Ворота / рампа")} </label>
                    <input
                      className="input"
                      value={whGate}
                      onChange={e => setWhGate(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                </div>
                <div className="grid-2">
                  <div className="field">
                    <label> {React.string("Дата")} </label>
                    <input
                      className="input"
                      value={whDate}
                      onChange={e => setWhDate(_ => JsxEvent.Form.target(e)["value"])}
                    />
                  </div>
                  <div className="field">
                    <label> {React.string("Временной слот")} </label>
                    <select
                      className="select"
                      value={whWindow}
                      onChange={e => setWhWindow(_ => JsxEvent.Form.target(e)["value"])}>
                      <option value="08:00–10:00"> {React.string("08:00–10:00")} </option>
                      <option value="10:00–12:00"> {React.string("10:00–12:00")} </option>
                      <option value="14:00–16:00"> {React.string("14:00–16:00")} </option>
                      <option value="16:00–18:00"> {React.string("16:00–18:00")} </option>
                    </select>
                  </div>
                </div>
                <button className="btn btn-emerald" type_="submit">
                  {React.string("Забронировать слот")}
                </button>
              </form>

              {warehouseSlots
              ->Array.map((sl: Domain.warehouseSlot) =>
                <article key={sl.id} className="card">
                  <div className="row">
                    <strong> {React.string(sl.warehouse_name)} </strong>
                    <span className="badge">
                      <Icons.Icon name="check" size={13} />
                      {React.string("Подтверждён")}
                    </span>
                  </div>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(
                      sl.city ++
                      " • " ++
                      sl.dock_gate ++
                      " • " ++
                      sl.slot_date ++
                      " (" ++
                      sl.time_window ++
                      ")",
                    )}
                  </p>
                </article>
              )
              ->React.array}
            </div>

            <div>
              <div className="card">
                <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                  {React.string("Сервисы для водителей на маршрутах (Раздел 15)")}
                </h3>
                <div className="grid-2">
                  <select
                    className="select"
                    value={rdsCat}
                    onChange={e => {
                      let _ = onFilterRoadside(JsxEvent.Form.target(e)["value"], rdsCorridor)
                    }}>
                    <option value="ALL"> {React.string("Все категории")} </option>
                    <option value="parking"> {React.string("Стоянки TIR")} </option>
                    <option value="fuel"> {React.string("АЗС")} </option>
                    <option value="sto"> {React.string("Грузовое СТО")} </option>
                    <option value="hotel_shower"> {React.string("Гостиницы / Душ / Кафе")} </option>
                    <option value="evacuation"> {React.string("Эвакуация 24/7")} </option>
                  </select>
                  <select
                    className="select"
                    value={rdsCorridor}
                    onChange={e => {
                      let _ = onFilterRoadside(rdsCat, JsxEvent.Form.target(e)["value"])
                    }}>
                    <option value="ALL"> {React.string("Все трассы")} </option>
                    <option value="KZ-CN"> {React.string("KZ-CN (Хоргос)")} </option>
                    <option value="KZ-RU"> {React.string("KZ-RU (Север/Запад)")} </option>
                    <option value="KZ-UZ"> {React.string("KZ-UZ (Юг)")} </option>
                    <option value="KZ"> {React.string("Внутренние трассы РК")} </option>
                  </select>
                </div>
              </div>

              {roadsideList
              ->Array.map((r: Domain.roadsideService) =>
                <article key={r.id} className="card">
                  <div className="row">
                    <strong> {React.string(r.name)} </strong>
                    <span className="badge">
                      {React.string(Domain.roadsideCategoryLabelRu(r.category))}
                      <Icons.Icon name="star" size={12} color="#d97706" />
                      {React.string(Float.toString(r.rating_avg))}
                    </span>
                  </div>
                  <p className="muted" style={{fontSize: "12px"}}>
                    {React.string(r.highway_km ++ " • " ++ r.phone ++ (r.open_24h ? " • 24/7" : ""))}
                  </p>
                  {switch r.partner_perk {
                  | Some(perk) =>
                    <p className="inline-icon" style={{fontSize: "12px", color: "#047857", marginTop: "4px", fontWeight: "500"}}>
                      <Icons.Icon name="gift" size={13} color="#059669" />
                      <span> {React.string(perk)} </span>
                    </p>
                  | None => React.null
                  }}
                </article>
              )
              ->React.array}
            </div>
          </div>

        | Analytics =>
          <div>
            {switch analytics {
            | None =>
              <div className="card">
                <p className="muted"> {React.string("Загрузка корпоративной аналитики...")} </p>
              </div>
            | Some(an) =>
              <div>
                <div className="grid-2" style={{marginBottom: "14px"}}>
                  <div className="card" style={{marginBottom: "0"}}>
                    <div className="row">
                      <h3 style={{fontSize: "15px"}}>
                        {React.string("Корпоративный кабинет аналитики (Раздел 18)")}
                      </h3>
                      <span className="badge">
                        {React.string("Своевременность: " ++ Int.toString(an.on_time_rate_pct) ++ "%")}
                      </span>
                    </div>
                    <p style={{fontSize: "22px", fontWeight: "700", margin: "10px 0 4px"}}>
                      {React.string(Domain.formatKzt(an.total_spend_kzt))}
                    </p>
                    <p className="muted" style={{fontSize: "12px"}}>
                      {React.string(
                        "Всего рейсов: " ++
                        Int.toString(an.total_shipments) ++
                        " (активных: " ++
                        Int.toString(an.active_shipments) ++
                        ", доставлено: " ++
                        Int.toString(an.delivered_shipments) ++
                        ") • Средняя цена: " ++
                        Domain.formatKzt(an.avg_price_kzt) ++
                        " • Доля SAFE: " ++
                        Int.toString(an.safe_share_pct) ++
                        "%",
                      )}
                    </p>
                  </div>

                  <div className="card" style={{marginBottom: "0"}}>
                    <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                      {React.string("Расходы по месяцам")}
                    </h3>
                    {an.monthly_spend
                    ->Array.map((m: Domain.monthlySpend) =>
                      <div key={m.month} className="row" style={{marginBottom: "6px"}}>
                        <span> {React.string(m.month ++ " (" ++ Int.toString(m.trips_count) ++ " рейсов)")} </span>
                        <strong> {React.string(Domain.formatKzt(m.total_kzt))} </strong>
                      </div>
                    )
                    ->React.array}
                  </div>
                </div>

                <div className="grid-2">
                  <div className="card">
                    <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                      {React.string("Статистика по направлениям")}
                    </h3>
                    {an.corridor_breakdown
                    ->Array.map((c: Domain.corridorStat) =>
                      <div key={c.corridor} className="row" style={{marginBottom: "8px"}}>
                        <div>
                          <strong> {React.string(c.corridor)} </strong>
                          <span className="muted" style={{marginLeft: "8px", fontSize: "12px"}}>
                            {React.string(Int.toString(c.shipments_count) ++ " рейс(ов)")}
                          </span>
                        </div>
                        <span>
                          {React.string(
                            Domain.formatKzt(c.total_kzt) ++
                            " (ср. " ++
                            Domain.formatKzt(c.avg_kzt) ++
                            ")",
                          )}
                        </span>
                      </div>
                    )
                    ->React.array}
                  </div>

                  <div className="card">
                    <h3 style={{fontSize: "15px", marginBottom: "8px"}}>
                      {React.string("Рейтинг поставщиков (перевозчиков)")}
                    </h3>
                    {an.carrier_ranking
                    ->Array.map((r: Domain.carrierRank) =>
                      <div key={r.carrier_name} className="row" style={{marginBottom: "8px"}}>
                        <div>
                          <strong> {React.string(r.carrier_name)} </strong>
                          <p className="muted" style={{fontSize: "12px"}}>
                            {React.string(
                              Int.toString(r.trips_count) ++
                              " рейсов • Средняя ставка " ++
                              Domain.formatKzt(r.avg_price_kzt),
                            )}
                          </p>
                        </div>
                        <span className="badge">
                          {React.string("SLA " ++ Int.toString(r.on_time_pct) ++ "%")}
                        </span>
                      </div>
                    )
                    ->React.array}
                  </div>
                </div>
              </div>
            }}
          </div>
        }}

          <footer
            style={{
              marginTop: "32px",
              paddingTop: "16px",
              borderTop: "1px solid #e2e8f0",
              fontSize: "12px",
              color: "#64748b",
            }}>
            <div className="row">
              <span style={{fontWeight: "600", color: "#334155"}}>
                {React.string("gruz.com — Вся логистика в одном месте")}
              </span>
              <div className="row">
                <a href="/routes/kz-ru" target="_blank" style={{color: "#2563eb"}}>
                  {React.string("Казахстан — Россия")}
                </a>
                <a href="/routes/kz-cn" target="_blank" style={{color: "#2563eb"}}>
                  {React.string("Казахстан — Китай")}
                </a>
                <a href="/routes/kz-uz" target="_blank" style={{color: "#2563eb"}}>
                  {React.string("Казахстан — Узбекистан")}
                </a>
                <a href="/routes/kz" target="_blank" style={{color: "#2563eb"}}>
                  {React.string("По Казахстану")}
                </a>
              </div>
            </div>
          </footer>
        </main>
      </div>
    </div>
  }
}
