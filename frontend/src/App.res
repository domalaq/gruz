// Sprint 1 Web SPA — Auth (BIN/IIN + KZ PD Consent), Verification & PS Cloud S3 Docs,
// Fleet Vehicles, Drivers, Admin Moderation, and Freight Exchange.

@val external fetchWithInit: (string, {..}) => promise<{..}> = "fetch"
@val external jsonStringify: {..} => string = "JSON.stringify"
@val external jsonParse: string => {..} = "JSON.parse"
@val external encodeURIComponent: string => string = "encodeURIComponent"

type authMode = OtpLogin | PasswordLogin | Register
type appTab = Profile | Vehicles | Drivers | Calendar | Cargos | Trucks | Shipments | Archive | Crm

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
  let (tab, setTab) = React.useState(() => Profile)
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
  }

  // Subscribe to Mist WebSocket live notifications while authenticated
  React.useEffect1(() => {
    switch session {
    | None => None
    | Some(s) =>
      let cleanup = LiveSocket.connectNotifications(~token=s.token, ~onNotification=ntf => {
        setNotifications(prev => Array.concat([ntf], prev))
        setInfoMsg(_ => Some("🔔 " ++ ntf.title ++ ": " ++ ntf.body))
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

  <div className="app-wrap">
    <header className="header">
      <div>
        <h1> {React.string("ГРУЗ.КОМ")} </h1>
        <p className="muted">
          {React.string("Этап 2 • Единая карточка, ЭДО с ЭЦП, 5-летний архив и CRM продаж")}
        </p>
      </div>
      {switch session {
      | None => <span className="badge badge-neutral"> {React.string("Не авторизован")} </span>
      | Some(s) =>
        <div className="row">
          <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
          <span className="badge">
            {React.string(
              s.organization.name ++
              " • " ++
              Domain.verificationLabelRu(s.organization.verification_status),
            )}
          </span>
          <button
            className="btn btn-outline"
            onClick={_ => {let _ = onLogout(s)}}>
            {React.string("Выйти")}
          </button>
        </div>
      }}
    </header>

    {switch errorMsg {
    | Some(err) => <div className="alert alert-error"> {React.string(err)} </div>
    | None => React.null
    }}
    {switch infoMsg {
    | Some(msg) => <div className="alert alert-info"> {React.string(msg)} </div>
    | None => React.null
    }}

    {switch session {
    | None =>
      <div className="card" style={{maxWidth: "560px", margin: "0 auto"}}>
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
    | Some(s) if s.user.user_role == "driver" =>
      // Simplified mobile-first Driver View (Spec Sections 2.3 & 19.3)
      <div style={{maxWidth: "460px", margin: "0 auto"}}>
        <div className="card">
          <div className="row">
            <strong> {React.string("Режим водителя • " ++ s.user.full_name)} </strong>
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
                {React.string(
                  sh.gps_sharing_enabled
                    ? "📡 Геолокация ВКЛ (нажмите, чтобы приостановить)"
                    : "📡 Геолокация ВЫКЛ (нажмите, чтобы включить)",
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
      <div>
        <div className="tabs">
          <button
            className={"tab-btn " ++ (tab == Profile ? "active" : "")}
            onClick={_ => setTab(_ => Profile)}>
            {React.string("Профиль и Проверка")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Vehicles ? "active" : "")}
            onClick={_ => setTab(_ => Vehicles)}>
            {React.string("Мои автомобили (" ++ Int.toString(Array.length(vehicles)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Drivers ? "active" : "")}
            onClick={_ => setTab(_ => Drivers)}>
            {React.string("Мои водители (" ++ Int.toString(Array.length(drivers)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Calendar ? "active" : "")}
            onClick={_ => setTab(_ => Calendar)}>
            {React.string("Календарь (" ++ Int.toString(Array.length(calendarEntries)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Cargos ? "active" : "")}
            onClick={_ => setTab(_ => Cargos)}>
            {React.string("Биржа грузов (" ++ Int.toString(Array.length(cargos)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Trucks ? "active" : "")}
            onClick={_ => setTab(_ => Trucks)}>
            {React.string("Свободный транспорт (" ++ Int.toString(Array.length(trucks)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Shipments ? "active" : "")}
            onClick={_ => setTab(_ => Shipments)}>
            {React.string("Мои рейсы (" ++ Int.toString(Array.length(shipments)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Archive ? "active" : "")}
            onClick={_ => setTab(_ => Archive)}>
            {React.string("5-летний архив (" ++ Int.toString(Array.length(archiveItems)) ++ ")")}
          </button>
          <button
            className={"tab-btn " ++ (tab == Crm ? "active" : "")}
            onClick={_ => setTab(_ => Crm)}>
            {React.string("CRM продаж (" ++ Int.toString(Array.length(crmLeads)) ++ ")")}
          </button>
        </div>

        {switch tab {
        | Profile =>
          <div className="grid-2">
            <div>
              <div className="card">
                <div className="row">
                  <strong> {React.string(s.organization.name)} </strong>
                  <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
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
                    <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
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
                    <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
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
                      <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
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
                    <span className="badge badge-neutral">
            {React.string("🔔 " ++ Int.toString(Array.length(notifications)))}
          </span>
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
                    {React.string("⬇ Выгрузить комплект (.zip)")}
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
                            {React.string(doc.eds_signed ? "✓ ЭЦП" : "Без ЭЦП")}
                          </span>
                        </div>
                        <p className="muted">
                          {React.string(
                            "Хранение до " ++
                            doc.retention_until ++
                            (doc.legal_hold ? " • 🔒 Legal Hold" : ""),
                          )}
                        </p>
                        <div className="row" style={{marginTop: "6px"}}>
                          {doc.eds_signed
                            ? React.null
                            : <button
                                className="btn btn-primary"
                                onClick={_ => {let _ = onSignEds(doc.id, card.shipment.code, s)}}>
                                {React.string("Подписать ЭЦП")}
                              </button>}
                          <button
                            className="btn btn-outline"
                            onClick={_ => {let _ = onToggleLegalHold(doc, card.shipment.code, s)}}>
                            {React.string(doc.legal_hold ? "Снять Legal Hold" : "🔒 Legal Hold")}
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
                      {React.string(entry.document.eds_signed ? "✓ ЭЦП проверена" : "Ожидает ЭЦП")}
                    </span>
                    {entry.document.legal_hold
                      ? <span className="badge badge-warn"> {React.string("🔒 Legal Hold")} </span>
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
        }}
      </div>
    }}

    <footer
      style={{
        marginTop: "36px",
        paddingTop: "16px",
        borderTop: "1px solid #e2e8f0",
        fontSize: "12px",
        color: "#64748b",
      }}>
      <div className="row">
        <span> {React.string("ГРУЗ.КОМ — Вся логистика в одном месте")} </span>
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
  </div>
}
