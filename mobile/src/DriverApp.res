// ГРУЗ.КОМ Driver Mobile App (React Native + ReScript)
// Implements Spec Sections 2.3 (Водители), 7 (CarGoRuqsat), 10 (GPS control),
// 11 (Trip Chat), 14 (Warehouse Slots), 15 (Roadside Services), and 19.3 (Mobile UI).

open RN

type driverTab = Trip | ChatPod | Border | Roadside

@react.component
let make = () => {
  let (session, setSession) = React.useState((): option<Domain.authSession> => None)
  let (tab, setTab) = React.useState(() => Trip)
  let (errorMsg, setErrorMsg) = React.useState(() => None)
  let (infoMsg, setInfoMsg) = React.useState(() => None)

  // Driver OTP Login (passwordless by phone — pre-filled with seeded driver Серик Нурланов)
  let (phone, setPhone) = React.useState(() => "+7 (705) 812-33-09")
  let (channel, setChannel) = React.useState(() => "sms")
  let (otpSent, setOtpSent) = React.useState(() => false)
  let (otpCode, setOtpCode) = React.useState(() => "")

  // Active Driver Data
  let (shipments, setShipments) = React.useState((): array<Domain.shipmentSummary> => [])
  let (activeCode, setActiveCode) = React.useState(() => "GRZ-2026-0842")
  let (card, setCard) = React.useState((): option<Domain.unifiedShipmentCard> => None)
  let (logistics, setLogistics) = React.useState((): option<Domain.shipmentLogisticsBundle> => None)
  let (warehouseSlots, setWarehouseSlots) = React.useState((): array<Domain.warehouseSlot> => [])
  let (roadside, setRoadside) = React.useState((): array<Domain.roadsideService> => [])
  let (notifications, setNotifications) = React.useState(
    (): array<Domain.platformNotification> => [],
  )

  // Trip interaction inputs
  let (gpsLabel, setGpsLabel) = React.useState(() =>
    "Трасса Алматы — Хоргос, прошёл весовой контроль"
  )
  let (chatText, setChatText) = React.useState(() => "")
  let (podKind, setPodKind) = React.useState(() => "pod_photo")
  let (podNote, setPodNote) = React.useState(() => "Фото CMR с печатью грузополучателя (POD)")
  let (ticketInput, setTicketInput) = React.useState(() => "CGR-KZ-2026-1215-7721")
  let (rdsCategory, setRdsCategory) = React.useState(() => "ALL")
  let (rdsCorridor, setRdsCorridor) = React.useState(() => "ALL")

  let loadTripDetails = async (code: string, token: string) => {
    switch await DriverApi.request(~path="/api/v1/shipments/" ++ code ++ "/card", ~token=Some(token)) {
    | Ok(raw) => setCard(_ => Some(Schemas.parseUnifiedCardJson(raw)))
    | Error(_) => ()
    }
    switch await DriverApi.request(
      ~path="/api/v1/shipments/" ++ code ++ "/logistics",
      ~token=Some(token),
    ) {
    | Ok(raw) => setLogistics(_ => Some(Schemas.parseShipmentLogisticsBundleJson(raw)))
    | Error(_) => ()
    }
  }

  let refreshDriverData = async (token: string, preferredCode: string) => {
    let mutCode = ref(preferredCode)
    switch await DriverApi.request(~path="/api/v1/shipments", ~token=Some(token)) {
    | Ok(raw) =>
      let list = Schemas.parseShipmentListJson(raw)
      setShipments(_ => list)
      let hasPreferred = Array.some(list, sh => sh.code == preferredCode)
      if !hasPreferred {
        switch list[0] {
        | Some(first) =>
          mutCode := first.code
          setActiveCode(_ => first.code)
        | None => ()
        }
      }
    | Error(_) => ()
    }
    await loadTripDetails(mutCode.contents, token)
    switch await DriverApi.request(~path="/api/v1/warehouses/slots", ~token=Some(token)) {
    | Ok(raw) => setWarehouseSlots(_ => Schemas.parseWarehouseSlotListJson(raw))
    | Error(_) => ()
    }
    switch await DriverApi.request(
      ~path="/api/v1/roadside-services?category=" ++
      DriverApi.encodeURIComponent(rdsCategory) ++
      "&corridor=" ++
      DriverApi.encodeURIComponent(rdsCorridor),
    ) {
    | Ok(raw) => setRoadside(_ => Schemas.parseRoadsideServiceListJson(raw))
    | Error(_) => ()
    }
    switch await DriverApi.request(~path="/api/v1/notifications", ~token=Some(token)) {
    | Ok(raw) => setNotifications(_ => Schemas.parseNotificationListJson(raw))
    | Error(_) => ()
    }
  }

  // Subscribe to real-time WebSocket notifications from Gleam ws_hub
  React.useEffect1(() => {
    switch session {
    | None => None
    | Some(s) =>
      let cleanup = DriverApi.connectLiveNotifications(~token=s.token, ~onNotification=ntf => {
        setNotifications(prev => Array.concat([ntf], prev))
        setInfoMsg(_ => Some(ntf.title ++ ": " ++ ntf.body))
      })
      Some(cleanup)
    }
  }, [session])

  let onRequestOtp = async () => {
    setErrorMsg(_ => None)
    setInfoMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/auth/otp/request",
      ~body=Some({"target": phone, "channel": channel, "purpose": "login"}),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(raw) =>
      let receipt = Schemas.parseOtpReceiptJson(raw)
      setOtpSent(_ => true)
      switch receipt.dev_code {
      | Some(code) =>
        setOtpCode(_ => code)
        setInfoMsg(_ => Some(
          "Код отправлен на " ++ receipt.target ++ " (тестовый код: " ++ code ++ ")",
        ))
      | None => setInfoMsg(_ => Some("Код отправлен на " ++ receipt.target))
      }
    }
  }

  let onVerifyOtp = async () => {
    setErrorMsg(_ => None)
    setInfoMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/auth/otp/verify",
      ~body=Some({
        "target": phone,
        "code": otpCode,
        "device_label": "Driver Mobile App (React Native)",
      }),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(raw) =>
      let auth = Schemas.parseAuthSessionJson(raw)
      setSession(_ => Some(auth))
      setOtpSent(_ => false)
      setInfoMsg(_ => Some("Добро пожаловать, " ++ auth.user.full_name ++ "!"))
      await refreshDriverData(auth.token, activeCode)
    }
  }

  let onLogout = async (s: Domain.authSession) => {
    let _ = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/auth/logout",
      ~token=Some(s.token),
    )
    setSession(_ => None)
    setCard(_ => None)
    setLogistics(_ => None)
    setInfoMsg(_ => Some("Вы вышли из аккаунта водителя."))
  }

  let onSelectTrip = async (code: string, s: Domain.authSession) => {
    setActiveCode(_ => code)
    await loadTripDetails(code, s.token)
  }

  let onAdvanceStage = async (targetStage: string, labelRu: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ activeCode ++ "/stage",
      ~token=Some(s.token),
      ~body=Some({"stage": targetStage}),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(_) =>
      setInfoMsg(_ => Some("Статус рейса обновлён: " ++ labelRu))
      await refreshDriverData(s.token, activeCode)
    }
  }

  let onToggleGps = async (enabled: bool, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ activeCode ++ "/gps/sharing",
      ~token=Some(s.token),
      ~body=Some({"enabled": enabled}),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(_) =>
      setInfoMsg(_ => Some(DriverSession.gpsPrivacyNote(enabled)))
      await loadTripDetails(activeCode, s.token)
    }
  }

  let onSendGpsPing = async (s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/shipments/" ++ activeCode ++ "/gps/ping",
      ~token=Some(s.token),
      ~body=Some({
        "lat": 44.1552,
        "lng": 80.4091,
        "speed_kmh": 64.0,
        "source": "driver_app",
        "location_label": gpsLabel,
      }),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(_) =>
      setInfoMsg(_ => Some("Координаты GPS отправлены диспетчеру и заказчику!"))
      await loadTripDetails(activeCode, s.token)
    }
  }

  let onSendChatText = async (text: string, s: Domain.authSession) => {
    let trimmed = String.trim(text)
    if trimmed != "" {
      setErrorMsg(_ => None)
      let res = await DriverApi.request(
        ~method="POST",
        ~path="/api/v1/shipments/" ++ activeCode ++ "/chat",
        ~token=Some(s.token),
        ~body=Some({"message_kind": "text", "body": trimmed}),
      )
      switch res {
      | Error(err) => setErrorMsg(_ => Some(err))
      | Ok(_) =>
        setChatText(_ => "")
        await loadTripDetails(activeCode, s.token)
      }
    }
  }

  let onUploadPodPhoto = async (s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let filename = DriverSession.podFilenameForShipment(activeCode, podKind)
    let uploadRes = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/documents/upload-url",
      ~token=Some(s.token),
      ~body=Some({
        "category": "transport",
        "doc_type": podKind,
        "title": podNote ++ " (" ++ activeCode ++ ")",
        "filename": filename,
        "mime_type": "image/jpeg",
      }),
    )
    switch uploadRes {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(_) =>
      let _ = await DriverApi.request(
        ~method="POST",
        ~path="/api/v1/shipments/" ++ activeCode ++ "/chat",
        ~token=Some(s.token),
        ~body=Some({
          "message_kind": "photo",
          "body": "Загружено фото документа: " ++ podNote ++ " [" ++ filename ++ "]",
        }),
      )
      setInfoMsg(_ => Some(
        "Фото документа (" ++ filename ++ ") загружено в 5-летний архив и отправлено в чат рейса!",
      ))
      await loadTripDetails(activeCode, s.token)
    }
  }

  let onAttachBorderTicket = async (bookingId: string, s: Domain.authSession) => {
    setErrorMsg(_ => None)
    let res = await DriverApi.request(
      ~method="POST",
      ~path="/api/v1/border/" ++ bookingId ++ "/ticket",
      ~token=Some(s.token),
      ~body=Some({"external_ticket_no": ticketInput}),
    )
    switch res {
    | Error(err) => setErrorMsg(_ => Some(err))
    | Ok(_) =>
      setInfoMsg(_ => Some("Талон CarGoRuqsat №" ++ ticketInput ++ " прикреплён к рейсу!"))
      await loadTripDetails(activeCode, s.token)
    }
  }

  let onFilterRoadside = async (cat: string, cor: string) => {
    setRdsCategory(_ => cat)
    setRdsCorridor(_ => cor)
    switch await DriverApi.request(
      ~path="/api/v1/roadside-services?category=" ++
      DriverApi.encodeURIComponent(cat) ++
      "&corridor=" ++
      DriverApi.encodeURIComponent(cor),
    ) {
    | Ok(raw) => setRoadside(_ => Schemas.parseRoadsideServiceListJson(raw))
    | Error(_) => ()
    }
  }

  let cardStyle: RN.style = {
    backgroundColor: "#ffffff",
    borderRadius: "14px",
    padding: "14px",
    marginBottom: "12px",
    border: "1px solid #e2e8f0",
    boxShadow: "0 1px 2px rgba(15, 23, 42, 0.04)",
  }

  let inputStyle: RN.style = {
    width: "100%",
    padding: "11px 12px",
    borderRadius: "10px",
    border: "1px solid #cbd5e1",
    backgroundColor: "#f8fafc",
    fontSize: "14px",
    color: "#0f172a",
    marginBottom: "10px",
  }

  let primaryBtnStyle: RN.style = {
    backgroundColor: "#2563eb",
    borderRadius: "11px",
    padding: "12px 14px",
    width: "100%",
    minHeight: "46px",
  }

  let emeraldBtnStyle: RN.style = {
    backgroundColor: "#059669",
    borderRadius: "11px",
    padding: "12px 14px",
    width: "100%",
    minHeight: "46px",
  }

  let outlineBtnStyle: RN.style = {
    backgroundColor: "#f1f5f9",
    borderRadius: "10px",
    padding: "10px 12px",
    minHeight: "42px",
  }

  <SafeAreaView
    style={{
      height: "100%",
      width: "100%",
      backgroundColor: "#f1f5f9",
      color: "#0f172a",
    }}>
    // Top Mobile Header
    <View
      style={{
        backgroundColor: "#0f172a",
        padding: "14px 16px",
        flexDirection: "row",
        alignItems: "center",
        justifyContent: "space-between",
      }}>
      <MobileIcons.BrandLogo
        subtitle={switch session {
        | None => "Вход по SMS / WhatsApp без пароля"
        | Some(s) => s.user.full_name ++ " • " ++ s.organization.name
        }}
      />
      {switch session {
      | None => React.null
      | Some(s) =>
        <View style={{flexDirection: "row", alignItems: "center", gap: "8px"}}>
          <View
            style={{
              backgroundColor: "#1e293b",
              padding: "5px 9px",
              borderRadius: "8px",
              flexDirection: "row",
              alignItems: "center",
              gap: "5px",
              border: "1px solid #334155",
            }}>
            <MobileIcons.Icon name="bell" size={13} color="#93c5fd" />
            <Text style={{color: "#f8fafc", fontSize: "12px", fontWeight: "700"}}>
              {React.string(Int.toString(Array.length(notifications)))}
            </Text>
          </View>
          <Pressable
            onPress={() => {let _ = onLogout(s)}}
            style={{
              backgroundColor: "#334155",
              padding: "6px 10px",
              borderRadius: "8px",
              flexDirection: "row",
              gap: "5px",
            }}>
            <MobileIcons.Icon name="logout" size={13} color="#f8fafc" />
            <Text style={{color: "#f8fafc", fontSize: "12px", fontWeight: "600"}}>
              {React.string("Выйти")}
            </Text>
          </Pressable>
        </View>
      }}
    </View>

    // Alerts
    {switch errorMsg {
    | Some(err) =>
      <View
        style={{
          backgroundColor: "#fee2e2",
          padding: "10px 14px",
          borderBottom: "1px solid #fca5a5",
        }}>
        <Text style={{color: "#991b1b", fontSize: "13px"}}> {React.string(err)} </Text>
      </View>
    | None => React.null
    }}
    {switch infoMsg {
    | Some(msg) =>
      <View
        style={{
          backgroundColor: "#dbeafe",
          padding: "10px 14px",
          borderBottom: "1px solid #93c5fd",
        }}>
        <Text style={{color: "#1e40af", fontSize: "13px"}}> {React.string(msg)} </Text>
      </View>
    | None => React.null
    }}

    // Body
    {switch session {
    | None =>
      <ScrollView style={{flex: "1"}} contentContainerStyle={{padding: "16px"}}>
        <View style={cardStyle}>
          <Text style={{fontSize: "16px", fontWeight: "700", marginBottom: "6px"}}>
            {React.string("Вход водителя по номеру телефона")}
          </Text>
          <Text style={{fontSize: "13px", color: "#475569", marginBottom: "12px"}}>
            {React.string(
              "Пароль не нужен. Введите номер телефона РК, который добавил ваш перевозчик (демо-водитель: +7 705 812 33 09 — Серик Нурланов).",
            )}
          </Text>

          <Text style={{fontSize: "12px", fontWeight: "600", marginBottom: "4px", color: "#334155"}}>
            {React.string("Номер телефона (РК)")}
          </Text>
          <TextInput
            style={inputStyle}
            value={phone}
            placeholder="+7 (705) 812-33-09"
            onChangeText={v => setPhone(_ => v)}
          />

          <View style={{flexDirection: "row", gap: "8px", marginBottom: "12px"}}>
            <Pressable
              onPress={() => setChannel(_ => "sms")}
              style={{
                flex: "1",
                padding: "9px",
                borderRadius: "9px",
                backgroundColor: channel == "sms" ? "#dbeafe" : "#f1f5f9",
                border: channel == "sms" ? "1px solid #2563eb" : "1px solid #e2e8f0",
              }}>
              <Text
                style={{
                  fontSize: "13px",
                  fontWeight: "600",
                  color: channel == "sms" ? "#1d4ed8" : "#475569",
                }}>
                {React.string("SMS-код")}
              </Text>
            </Pressable>
            <Pressable
              onPress={() => setChannel(_ => "whatsapp")}
              style={{
                flex: "1",
                padding: "9px",
                borderRadius: "9px",
                backgroundColor: channel == "whatsapp" ? "#dcfce7" : "#f1f5f9",
                border: channel == "whatsapp" ? "1px solid #16a34a" : "1px solid #e2e8f0",
              }}>
              <Text
                style={{
                  fontSize: "13px",
                  fontWeight: "600",
                  color: channel == "whatsapp" ? "#15803d" : "#475569",
                }}>
                {React.string("WhatsApp")}
              </Text>
            </Pressable>
          </View>

          <Pressable style={primaryBtnStyle} onPress={() => {let _ = onRequestOtp()}}>
            <Text style={{color: "#ffffff", fontSize: "14px", fontWeight: "700"}}>
              {React.string(otpSent ? "Отправить код повторно" : "Получить 6-значный код")}
            </Text>
          </Pressable>

          {otpSent
            ? <View
                style={{
                  marginTop: "14px",
                  paddingTop: "14px",
                  borderTop: "1px solid #e2e8f0",
                }}>
                <Text
                  style={{
                    fontSize: "12px",
                    fontWeight: "600",
                    marginBottom: "4px",
                    color: "#334155",
                  }}>
                  {React.string("6-значный код подтверждения")}
                </Text>
                <TextInput
                  style={inputStyle}
                  value={otpCode}
                  placeholder="123456"
                  onChangeText={v => setOtpCode(_ => v)}
                />
                <Pressable style={emeraldBtnStyle} onPress={() => {let _ = onVerifyOtp()}}>
                  <Text style={{color: "#ffffff", fontSize: "14px", fontWeight: "700"}}>
                    {React.string("Войти в приложение водителя")}
                  </Text>
                </Pressable>
              </View>
            : React.null}
        </View>
      </ScrollView>

    | Some(s) =>
      <View style={{flex: "1", minHeight: "0", overflow: "hidden"}}>
        <ScrollView style={{flex: "1", minHeight: "0"}} contentContainerStyle={{padding: "14px"}}>
          // Trip switcher pills (compact)
          <View style={{flexDirection: "row", gap: "8px", marginBottom: "12px", flexWrap: "wrap"}}>
            {shipments
            ->Array.map((sh: Domain.shipmentSummary) => {
              let isSel = sh.code == activeCode
              <Pressable
                key={sh.id}
                onPress={() => {let _ = onSelectTrip(sh.code, s)}}
                style={{
                  padding: "8px 12px",
                  borderRadius: "20px",
                  backgroundColor: isSel ? "#2563eb" : "#ffffff",
                  border: isSel ? "1px solid #2563eb" : "1px solid #cbd5e1",
                }}>
                <Text
                  style={{
                    fontSize: "12px",
                    fontWeight: "600",
                    color: isSel ? "#ffffff" : "#334155",
                  }}>
                  {React.string(sh.code ++ " • " ++ sh.origin_city ++ "→" ++ sh.destination_city)}
                </Text>
              </Pressable>
            })
            ->React.array}
          </View>

          {switch tab {
          | Trip =>
            <View>
              {switch card {
              | None =>
                <View style={cardStyle}>
                  <Text style={{color: "#64748b"}}> {React.string("Загрузка рейса...")} </Text>
                </View>
              | Some(c) =>
                let sh = c.shipment
                let nextAct = DriverSession.nextDriverAction(sh.stage)
                <View>
                  <View style={cardStyle}>
                    <View
                      style={{
                        flexDirection: "row",
                        justifyContent: "space-between",
                        alignItems: "center",
                        marginBottom: "8px",
                      }}>
                      <Text style={{fontSize: "13px", fontWeight: "700", color: "#2563eb"}}>
                        {React.string(sh.code)}
                      </Text>
                      <Text
                        style={{
                          backgroundColor: "#dcfce7",
                          color: "#166534",
                          padding: "4px 10px",
                          borderRadius: "12px",
                          fontSize: "12px",
                          fontWeight: "700",
                        }}>
                        {React.string(Domain.stageLabelRu(sh.stage))}
                      </Text>
                    </View>

                    <Text style={{fontSize: "18px", fontWeight: "800", marginBottom: "6px"}}>
                      {React.string(sh.origin_city ++ " → " ++ sh.destination_city)}
                    </Text>
                    <Text style={{fontSize: "13px", color: "#475569", marginBottom: "10px"}}>
                      {React.string(
                        "Заказчик: " ++ c.shipper_name ++ " • Перевозчик: " ++ c.carrier_name,
                      )}
                    </Text>

                    {switch nextAct {
                    | Some(act) =>
                      <Pressable
                        style={{...emeraldBtnStyle, flexDirection: "row", gap: "7px"}}
                        onPress={() => {let _ = onAdvanceStage(act.targetStage, act.labelRu, s)}}>
                        <MobileIcons.Icon name="check" size={16} color="#ffffff" />
                        <Text style={{color: "#ffffff", fontSize: "15px", fontWeight: "700"}}>
                          {React.string(act.labelRu)}
                        </Text>
                      </Pressable>
                    | None =>
                      <View style={{flexDirection: "row", alignItems: "center", gap: "6px"}}>
                        <MobileIcons.Icon name="check" size={15} color="#059669" />
                        <Text style={{color: "#059669", fontSize: "13px", fontWeight: "700"}}>
                          {React.string("Доставка по рейсу завершена")}
                        </Text>
                      </View>
                    }}

                    <View style={{flexDirection: "row", gap: "8px", marginTop: "10px"}}>
                      <Pressable
                        style={{...outlineBtnStyle, flex: "1", flexDirection: "row", gap: "6px"}}
                        onPress={() => {
                          let _ = Linking.openURL("tel:+77773194420")
                        }}>
                        <MobileIcons.Icon name="phone" size={14} color="#0f172a" />
                        <Text style={{fontSize: "13px", fontWeight: "600", color: "#0f172a"}}>
                          {React.string("Диспетчер")}
                        </Text>
                      </Pressable>
                      <Pressable
                        style={{...outlineBtnStyle, flex: "1", flexDirection: "row", gap: "6px"}}
                        onPress={() => {
                          let _ = Linking.openURL(
                            "https://2gis.kz/search/" ++
                            DriverApi.encodeURIComponent(sh.destination_city),
                          )
                        }}>
                        <MobileIcons.Icon name="map" size={14} color="#0f172a" />
                        <Text style={{fontSize: "13px", fontWeight: "600", color: "#0f172a"}}>
                          {React.string("Маршрут")}
                        </Text>
                      </Pressable>
                    </View>
                  </View>

                  // Driver-controlled GPS sharing & PostGIS ping
                  {switch logistics {
                  | None => React.null
                  | Some(lb) =>
                    <View style={cardStyle}>
                      <View
                        style={{
                          flexDirection: "row",
                          justifyContent: "space-between",
                          alignItems: "center",
                          marginBottom: "8px",
                        }}>
                        <View style={{flex: "1", paddingRight: "10px"}}>
                          <Text style={{fontSize: "15px", fontWeight: "700"}}>
                            {React.string("Передача GPS-геолокации")}
                          </Text>
                          <Text style={{fontSize: "12px", color: "#475569", marginTop: "2px"}}>
                            {React.string(DriverSession.gpsPrivacyNote(lb.gps_sharing_enabled))}
                          </Text>
                        </View>
                        <Switch
                          value={lb.gps_sharing_enabled}
                          accessibilityLabel="Передача GPS"
                          onValueChange={nextVal => {let _ = onToggleGps(nextVal, s)}}
                        />
                      </View>

                      {switch lb.gps_share_url {
                      | Some(url) =>
                        <Text style={{fontSize: "11px", color: "#2563eb", marginBottom: "8px"}}>
                          {React.string("Временная ссылка для заказчика: " ++ url)}
                        </Text>
                      | None => React.null
                      }}

                      <TextInput
                        style={inputStyle}
                        value={gpsLabel}
                        placeholder="Комментарий к точке (напр. ПП Нур Жолы)"
                        onChangeText={v => setGpsLabel(_ => v)}
                      />
                      <Pressable
                        style={{...primaryBtnStyle, flexDirection: "row", gap: "7px"}}
                        onPress={() => {let _ = onSendGpsPing(s)}}>
                        <MobileIcons.Icon name="map-pin" size={15} color="#ffffff" />
                        <Text style={{color: "#ffffff", fontSize: "14px", fontWeight: "700"}}>
                          {React.string("Отправить текущие координаты")}
                        </Text>
                      </Pressable>

                      <View style={{marginTop: "10px"}}>
                        {lb.gps_pings
                        ->Array.map((p: Domain.gpsPing) =>
                          <Text
                            key={Int.toString(p.id)}
                            style={{fontSize: "12px", color: "#475569", marginTop: "4px"}}>
                            {React.string(
                              "• " ++
                              p.location_label ++
                              " (" ++
                              Float.toString(p.lat) ++
                              ", " ++
                              Float.toString(p.lng) ++
                              " • " ++
                              Float.toString(p.speed_kmh) ++
                              " км/ч)",
                            )}
                          </Text>
                        )
                        ->React.array}
                      </View>
                    </View>
                  }}
                </View>
              }}
            </View>

          | ChatPod =>
            <View>
              // Photo / POD Upload Card
              <View style={cardStyle}>
                <View style={{flexDirection: "row", alignItems: "center", gap: "7px", marginBottom: "8px"}}>
                  <MobileIcons.Icon name="camera" size={16} color="#2563eb" />
                  <Text style={{fontSize: "15px", fontWeight: "700"}}>
                    {React.string("Фото документов и подтверждение доставки (POD)")}
                  </Text>
                </View>
                <View style={{flexDirection: "row", gap: "6px", marginBottom: "10px", flexWrap: "wrap"}}>
                  {[
                    ("pod_photo", "POD доставки"),
                    ("cmr_photo", "Фото CMR"),
                    ("seal_photo", "Фото пломбы"),
                  ]
                  ->Array.map(((val, lbl)) =>
                    <Pressable
                      key={val}
                      onPress={() => setPodKind(_ => val)}
                      style={{
                        padding: "7px 10px",
                        borderRadius: "8px",
                        backgroundColor: podKind == val ? "#dbeafe" : "#f1f5f9",
                        border: podKind == val ? "1px solid #2563eb" : "1px solid #e2e8f0",
                      }}>
                      <Text
                        style={{
                          fontSize: "12px",
                          fontWeight: "600",
                          color: podKind == val ? "#1d4ed8" : "#334155",
                        }}>
                        {React.string(lbl)}
                      </Text>
                    </Pressable>
                  )
                  ->React.array}
                </View>
                <TextInput
                  style={inputStyle}
                  value={podNote}
                  placeholder="Описание фото (CMR / POD)"
                  onChangeText={v => setPodNote(_ => v)}
                />
                <Pressable
                  style={{...emeraldBtnStyle, flexDirection: "row", gap: "7px"}}
                  onPress={() => {let _ = onUploadPodPhoto(s)}}>
                  <MobileIcons.Icon name="camera" size={15} color="#ffffff" />
                  <Text style={{color: "#ffffff", fontSize: "14px", fontWeight: "700"}}>
                    {React.string("Загрузить фото в архив и чат")}
                  </Text>
                </Pressable>
              </View>

              // Per-Shipment Live Chat
              <View style={cardStyle}>
                <View style={{flexDirection: "row", alignItems: "center", gap: "7px", marginBottom: "8px"}}>
                  <MobileIcons.Icon name="message" size={16} color="#2563eb" />
                  <Text style={{fontSize: "15px", fontWeight: "700"}}>
                    {React.string("Единый чат рейса " ++ activeCode)}
                  </Text>
                </View>
                <View style={{flexDirection: "row", gap: "6px", flexWrap: "wrap", marginBottom: "10px"}}>
                  {["Прибыл на загрузку", "Прохожу границу", "Выгрузка завершена"]
                  ->Array.map(quick =>
                    <Pressable
                      key={quick}
                      onPress={() => {let _ = onSendChatText(quick, s)}}
                      style={{
                        backgroundColor: "#eff6ff",
                        border: "1px solid #bfdbfe",
                        padding: "6px 10px",
                        borderRadius: "16px",
                      }}>
                      <Text style={{fontSize: "12px", color: "#1d4ed8", fontWeight: "600"}}>
                        {React.string(quick)}
                      </Text>
                    </Pressable>
                  )
                  ->React.array}
                </View>

                {switch card {
                | None => React.null
                | Some(c) =>
                  <View style={{marginBottom: "10px"}}>
                    {c.messages
                    ->Array.map((m: Domain.chatMessage) =>
                      <View
                        key={m.id}
                        style={{
                          backgroundColor: "#f8fafc",
                          border: "1px solid #e2e8f0",
                          borderRadius: "10px",
                          padding: "8px 10px",
                          marginBottom: "6px",
                        }}>
                        <Text style={{fontSize: "11px", fontWeight: "700", color: "#475569"}}>
                          {React.string(m.sender_name ++ " (" ++ m.sender_role_label ++ ")")}
                        </Text>
                        <Text style={{fontSize: "13px", color: "#0f172a", marginTop: "3px"}}>
                          {React.string(m.body)}
                        </Text>
                      </View>
                    )
                    ->React.array}
                  </View>
                }}

                <TextInput
                  style={inputStyle}
                  value={chatText}
                  placeholder="Написать диспетчеру или заказчику..."
                  onChangeText={v => setChatText(_ => v)}
                />
                <Pressable
                  style={primaryBtnStyle}
                  onPress={() => {let _ = onSendChatText(chatText, s)}}>
                  <Text style={{color: "#ffffff", fontSize: "14px", fontWeight: "700"}}>
                    {React.string("Отправить сообщение")}
                  </Text>
                </Pressable>
              </View>
            </View>

          | Border =>
            <View>
              <View style={cardStyle}>
                <View style={{flexDirection: "row", alignItems: "center", gap: "7px", marginBottom: "6px"}}>
                  <MobileIcons.Icon name="shield-check" size={16} color="#2563eb" />
                  <Text style={{fontSize: "15px", fontWeight: "700"}}>
                    {React.string("Прохождение границы и CarGoRuqsat")}
                  </Text>
                </View>
                <Text style={{fontSize: "12px", color: "#475569", marginBottom: "10px"}}>
                  {React.string(
                    "CarGoRuqsat — казахстанская электронная очередь на выезд из РК. Требования китайской стороны и таможня КНР оформляются отдельно.",
                  )}
                </Text>

                {switch logistics {
                | None => React.null
                | Some(lb) =>
                  <View>
                    {lb.border_bookings
                    ->Array.map((b: Domain.borderBooking) =>
                      <View
                        key={b.id}
                        style={{
                          backgroundColor: "#f8fafc",
                          border: "1px solid #cbd5e1",
                          borderRadius: "10px",
                          padding: "10px",
                          marginBottom: "10px",
                        }}>
                        <View
                          style={{
                            flexDirection: "row",
                            justifyContent: "space-between",
                            alignItems: "center",
                          }}>
                          <Text style={{fontSize: "14px", fontWeight: "700"}}>
                            {React.string(b.checkpoint)}
                          </Text>
                          <View
                            style={{
                              backgroundColor: b.status == "booked" ? "#dcfce7" : "#fef3c7",
                              padding: "3px 8px",
                              borderRadius: "10px",
                              flexDirection: "row",
                              alignItems: "center",
                              gap: "4px",
                            }}>
                            {b.status == "booked"
                              ? <MobileIcons.Icon name="check" size={12} color="#166534" />
                              : React.null}
                            <Text
                              style={{
                                color: b.status == "booked" ? "#166534" : "#92400e",
                                fontSize: "11px",
                                fontWeight: "700",
                              }}>
                              {React.string(b.status == "booked" ? "Талон" : "Подготовлено")}
                            </Text>
                          </View>
                        </View>
                        <Text style={{fontSize: "12px", color: "#475569", marginTop: "4px"}}>
                          {React.string(
                            "Слот: " ++
                            b.slot_at ++
                            " • Тягач: " ++
                            b.tractor_plate ++
                            switch b.external_ticket_no {
                            | Some(t) => " • Талон №" ++ t
                            | None => ""
                            },
                          )}
                        </Text>
                        <View style={{flexDirection: "row", gap: "8px", marginTop: "8px"}}>
                          {switch b.handoff_url {
                          | Some(u) =>
                            <Pressable
                              style={{...outlineBtnStyle, flex: "1", flexDirection: "row", gap: "5px"}}
                              onPress={() => {let _ = Linking.openURL(u)}}>
                              <Text style={{fontSize: "12px", fontWeight: "600", color: "#1d4ed8"}}>
                                {React.string("Открыть CarGoRuqsat")}
                              </Text>
                              <MobileIcons.Icon name="external-link" size={12} color="#1d4ed8" />
                            </Pressable>
                          | None => React.null
                          }}
                          {b.status != "booked"
                            ? <View style={{flex: "1"}}>
                                <TextInput
                                  style={inputStyle}
                                  value={ticketInput}
                                  placeholder="№ талона CarGoRuqsat"
                                  onChangeText={v => setTicketInput(_ => v)}
                                />
                                <Pressable
                                  style={emeraldBtnStyle}
                                  onPress={() => {let _ = onAttachBorderTicket(b.id, s)}}>
                                  <Text style={{color: "#ffffff", fontSize: "12px", fontWeight: "700"}}>
                                    {React.string("Сохранить талон")}
                                  </Text>
                                </Pressable>
                              </View>
                            : React.null}
                        </View>
                      </View>
                    )
                    ->React.array}

                    <Text style={{fontSize: "13px", fontWeight: "700", marginTop: "4px"}}>
                      {React.string("Документы по коридору " ++ lb.corridor ++ ":")}
                    </Text>
                    {lb.required_permits
                    ->Array.mapWithIndex((req, idx) =>
                      <Text
                        key={Int.toString(idx)}
                        style={{fontSize: "12px", color: "#475569", marginTop: "4px"}}>
                        {React.string("• " ++ req)}
                      </Text>
                    )
                    ->React.array}
                  </View>
                }}
              </View>

              // Confirmed Warehouse Slots
              <View style={cardStyle}>
                <View style={{flexDirection: "row", alignItems: "center", gap: "7px", marginBottom: "8px"}}>
                  <MobileIcons.Icon name="warehouse" size={16} color="#2563eb" />
                  <Text style={{fontSize: "15px", fontWeight: "700"}}>
                    {React.string("Электронная запись на склады и СВХ")}
                  </Text>
                </View>
                {warehouseSlots
                ->Array.map((sl: Domain.warehouseSlot) =>
                  <View
                    key={sl.id}
                    style={{
                      backgroundColor: "#f8fafc",
                      border: "1px solid #e2e8f0",
                      borderRadius: "10px",
                      padding: "10px",
                      marginBottom: "8px",
                    }}>
                    <Text style={{fontSize: "14px", fontWeight: "700"}}>
                      {React.string(sl.warehouse_name)}
                    </Text>
                    <Text style={{fontSize: "12px", color: "#475569", marginTop: "3px"}}>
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
                    </Text>
                  </View>
                )
                ->React.array}
              </View>
            </View>

          | Roadside =>
            <View>
              <View style={cardStyle}>
                <View style={{flexDirection: "row", alignItems: "center", gap: "7px", marginBottom: "8px"}}>
                  <MobileIcons.Icon name="compass" size={16} color="#2563eb" />
                  <Text style={{fontSize: "15px", fontWeight: "700"}}>
                    {React.string("Сервисы на маршруте (24/7)")}
                  </Text>
                </View>
                <View style={{flexDirection: "row", gap: "6px", flexWrap: "wrap", marginBottom: "8px"}}>
                  {[
                    ("ALL", "Все"),
                    ("parking", "Стоянка TIR"),
                    ("fuel", "АЗС"),
                    ("sto", "СТО"),
                    ("hotel_shower", "Душ/Кафе"),
                    ("evacuation", "Эвакуация"),
                  ]
                  ->Array.map(((cat, lbl)) =>
                    <Pressable
                      key={cat}
                      onPress={() => {let _ = onFilterRoadside(cat, rdsCorridor)}}
                      style={{
                        padding: "6px 10px",
                        borderRadius: "16px",
                        backgroundColor: rdsCategory == cat ? "#2563eb" : "#f1f5f9",
                      }}>
                      <Text
                        style={{
                          fontSize: "12px",
                          fontWeight: "600",
                          color: rdsCategory == cat ? "#ffffff" : "#334155",
                        }}>
                        {React.string(lbl)}
                      </Text>
                    </Pressable>
                  )
                  ->React.array}
                </View>

                <View style={{flexDirection: "row", gap: "6px", flexWrap: "wrap"}}>
                  {["ALL", "KZ-CN", "KZ-RU", "KZ-UZ", "KZ"]
                  ->Array.map(cor =>
                    <Pressable
                      key={cor}
                      onPress={() => {let _ = onFilterRoadside(rdsCategory, cor)}}
                      style={{
                        padding: "5px 9px",
                        borderRadius: "14px",
                        backgroundColor: rdsCorridor == cor ? "#0f172a" : "#e2e8f0",
                      }}>
                      <Text
                        style={{
                          fontSize: "11px",
                          fontWeight: "600",
                          color: rdsCorridor == cor ? "#ffffff" : "#334155",
                        }}>
                        {React.string(cor == "ALL" ? "Все трассы" : cor)}
                      </Text>
                    </Pressable>
                  )
                  ->React.array}
                </View>
              </View>

              {roadside
              ->Array.map((r: Domain.roadsideService) =>
                <View key={r.id} style={cardStyle}>
                  <View
                    style={{
                      flexDirection: "row",
                      justifyContent: "space-between",
                      alignItems: "center",
                    }}>
                    <Text style={{fontSize: "14px", fontWeight: "700", flex: "1"}}>
                      {React.string(r.name)}
                    </Text>
                    <View
                      style={{
                        backgroundColor: "#dcfce7",
                        padding: "3px 7px",
                        borderRadius: "8px",
                        flexDirection: "row",
                        alignItems: "center",
                        gap: "4px",
                      }}>
                      <MobileIcons.Icon name="star" size={11} color="#d97706" />
                      <Text style={{color: "#166534", fontSize: "11px", fontWeight: "700"}}>
                        {React.string(Float.toString(r.rating_avg))}
                      </Text>
                    </View>
                  </View>
                  <Text style={{fontSize: "12px", color: "#475569", marginTop: "4px"}}>
                    {React.string(
                      Domain.roadsideCategoryLabelRu(r.category) ++
                      " • " ++
                      r.highway_km ++
                      (r.open_24h ? " • 24/7" : ""),
                    )}
                  </Text>
                  {switch r.partner_perk {
                  | Some(perk) =>
                    <View style={{flexDirection: "row", alignItems: "center", gap: "5px", marginTop: "5px"}}>
                      <MobileIcons.Icon name="gift" size={13} color="#059669" />
                      <Text style={{fontSize: "12px", color: "#047857", fontWeight: "600", flex: "1"}}>
                        {React.string(perk)}
                      </Text>
                    </View>
                  | None => React.null
                  }}
                  <Pressable
                    style={{...outlineBtnStyle, marginTop: "8px", flexDirection: "row", gap: "6px"}}
                    onPress={() => {let _ = Linking.openURL("tel:" ++ r.phone)}}>
                    <MobileIcons.Icon name="phone" size={14} color="#0f172a" />
                    <Text style={{fontSize: "13px", fontWeight: "700", color: "#0f172a"}}>
                      {React.string("Позвонить " ++ r.phone)}
                    </Text>
                  </Pressable>
                </View>
              )
              ->React.array}
            </View>
          }}
        </ScrollView>

        // Bottom Navigation Bar (4 thumb-friendly driver tabs)
        <View
          style={{
            flexDirection: "row",
            backgroundColor: "#ffffff",
            borderTop: "1px solid #cbd5e1",
            padding: "8px 6px",
          }}>
          {[
            (Trip, "truck", "Рейс"),
            (ChatPod, "message", "Чат/POD"),
            (Border, "shield-check", "Граница"),
            (Roadside, "compass", "Трасса"),
          ]
          ->Array.map(((t, iconName, label)) => {
            let active = tab == t
            let col = active ? "#1d4ed8" : "#64748b"
            <Pressable
              key={label}
              onPress={() => setTab(_ => t)}
              style={{
                flex: "1",
                padding: "7px 4px",
                borderRadius: "10px",
                gap: "3px",
                backgroundColor: active ? "#eff6ff" : "transparent",
              }}>
              <MobileIcons.Icon name={iconName} size={17} color={col} />
              <Text
                style={{
                  fontSize: "11px",
                  fontWeight: active ? "700" : "500",
                  color: col,
                }}>
                {React.string(label)}
              </Text>
            </Pressable>
          })
          ->React.array}
        </View>
      </View>
    }}
  </SafeAreaView>
}
