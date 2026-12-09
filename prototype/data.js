// Realistic domain dataset for «Груз.ком» clickable prototype

export const ROLES = {
  shipper: {
    id: 'shipper',
    label: 'Заказчик',
    badge: 'Прямой грузовладелец',
    company: 'ТОО «КазСтройМеталл»',
    bin: '180440019284',
    contact: 'Асхат Сулейменов',
    phone: '+7 (701) 542-88-10',
    email: 'logistics@kazstroymetall.kz',
    city: 'Алматы',
    verificationStatus: 'verified',
    rating: 4.9,
    completedTrips: 48
  },
  carrier: {
    id: 'carrier',
    label: 'Перевозчик',
    badge: 'Транспортная компания',
    company: 'ТОО «АлматыТрансЛогистик»',
    bin: '150940008312',
    contact: 'Даурен Искаков',
    phone: '+7 (777) 319-44-20',
    email: 'dispatch@almatytrans.kz',
    city: 'Алматы',
    verificationStatus: 'verified',
    rating: 4.8,
    completedTrips: 124
  },
  driver: {
    id: 'driver',
    label: 'Водитель (моб.)',
    badge: 'Водитель-международник',
    company: 'ТОО «АлматыТрансЛогистик»',
    name: 'Серик Нурланов',
    iin: '860714301928',
    phone: '+7 (705) 812-33-09',
    categories: 'B, C, CE, ADR',
    truck: 'Volvo FH 500 • 02 745 KZ 02',
    trailer: 'Schmitz Cargobull (Тент 92 м³) • 02 881 AA',
    verificationStatus: 'verified',
    rating: 4.95
  }
};

export const VERIFICATION_STATUSES = {
  unverified: { label: 'Не проверен', tone: 'neutral' },
  uploaded: { label: 'Документы загружены', tone: 'info' },
  reviewing: { label: 'Проверяется', tone: 'info' },
  verified: { label: 'Проверен', tone: 'success' },
  update_required: { label: 'Требуется обновление', tone: 'warning' },
  suspended: { label: 'Проверка приостановлена', tone: 'warning' },
  rejected: { label: 'Отклонён', tone: 'danger' }
};

export const SHIPMENT_STAGES = [
  { key: 'created', label: 'Заявка создана' },
  { key: 'carrier_found', label: 'Перевозчик найден' },
  { key: 'agreed', label: 'Перевозка согласована' },
  { key: 'docs_in_progress', label: 'Документы оформляются' },
  { key: 'truck_assigned', label: 'Машина назначена' },
  { key: 'arrived_loading', label: 'Прибыла на загрузку' },
  { key: 'loaded', label: 'Загрузка завершена' },
  { key: 'departed', label: 'Машина выехала' },
  { key: 'border_crossing', label: 'Проходит границу' },
  { key: 'in_transit', label: 'В пути' },
  { key: 'arrived_unloading', label: 'Прибыла на выгрузку' },
  { key: 'delivered', label: 'Доставка подтверждена' },
  { key: 'docs_closed', label: 'Документы закрыты' },
  { key: 'paid', label: 'Расчёт завершён' }
];

export const INITIAL_CARGOS = [
  {
    id: 'CRG-901',
    routeFrom: 'Алматы',
    addressFrom: 'ул. Бекмаханова, 96, Промзона',
    routeTo: 'Новосибирск',
    addressTo: 'ул. Толмачёвская, 19, Логистический парк',
    corridor: 'KZ-RU',
    dateLoad: '2026-12-12',
    dateDeliver: '2026-12-15',
    cargoName: 'Строительные материалы (профлист, паллеты)',
    weight: 20,
    volume: 86,
    pallets: 32,
    bodyType: 'Тент',
    tempMode: null,
    price: 720000,
    aiEstimate: '680 000 – 750 000 ₸',
    paymentModel: 'SAFE',
    commission: 15000,
    insuranceRequested: true,
    shipperName: 'ТОО «КазСтройМеталл»',
    shipperRole: 'Прямой грузовладелец',
    shipperBin: '180440019284',
    shipperStatus: 'verified',
    shipperRating: 4.9,
    isBackhaul: false,
    matchScore: 98,
    bidsCount: 3,
    status: 'open',
    notes: 'Боковая или задняя погрузка, наличие ремней (12 шт). Склад работает с 08:00 до 18:00.',
    bids: [
      {
        id: 'BID-1',
        carrier: 'ТОО «АлматыТрансЛогистик»',
        role: 'Транспортная компания',
        verified: true,
        rating: 4.8,
        trips: 124,
        price: 710000,
        truck: 'Volvo FH 500 • Тент 92 м³',
        driver: 'Серик Нурланов',
        eta: '3 дня',
        comment: 'Машина свободна в Алматы 12 декабря с утра, все ремни и дозволы в наличии.'
      },
      {
        id: 'BID-2',
        carrier: 'ИП «Байтурсын Авто»',
        role: 'Собственник ТС',
        verified: true,
        rating: 4.7,
        trips: 39,
        price: 695000,
        truck: 'DAF XF 105 • Тент 88 м³',
        driver: 'Ерлан Касымов',
        eta: '3–4 дня',
        comment: 'Готов встать на погрузку 12.12 в 09:00. Работаю через SAFE.'
      },
      {
        id: 'BID-3',
        carrier: 'ТОО «СтепьЭкспресс Карго»',
        role: 'Экспедитор',
        verified: true,
        rating: 4.6,
        trips: 86,
        price: 735000,
        truck: 'MAN TGX • Тент 92 м³',
        driver: 'Алексей Морозов',
        eta: '3 дня',
        comment: 'Оформим СНТ и страховку под ключ, GPS-ссылка включена.'
      }
    ]
  },
  {
    id: 'CRG-902',
    routeFrom: 'Москва',
    addressFrom: 'Индустриальный парк «Южные Врата»',
    routeTo: 'Астана',
    addressTo: 'Шоссе Алаш, 34/1, Склад №4',
    corridor: 'RU-KZ',
    dateLoad: '2026-12-11',
    dateDeliver: '2026-12-16',
    cargoName: 'Промышленное оборудование (упаковка в ящиках)',
    weight: 18.5,
    volume: 74,
    pallets: 24,
    bodyType: 'Тент',
    tempMode: null,
    price: 1180000,
    aiEstimate: '1 100 000 – 1 250 000 ₸',
    paymentModel: 'SAFE',
    commission: 25000,
    insuranceRequested: true,
    shipperName: 'АО «ТехноИмпорт Астана»',
    shipperRole: 'Прямой грузовладелец',
    shipperBin: '120840004511',
    shipperStatus: 'verified',
    shipperRating: 4.85,
    isBackhaul: true,
    matchScore: 95,
    bidsCount: 2,
    status: 'open',
    notes: 'Идеальная обратная загрузка для машин, разгрузившихся в ЦФО РФ. Верхняя погрузка краном.',
    bids: []
  },
  {
    id: 'CRG-903',
    routeFrom: 'Алматы',
    addressFrom: 'ТЛЦ «Даму», п. Байсерке',
    routeTo: 'Урумчи (через Хоргос)',
    addressTo: 'Urumqi Bonded Logistics Park, Gate B',
    corridor: 'KZ-CN',
    dateLoad: '2026-12-13',
    dateDeliver: '2026-12-17',
    cargoName: 'Подсолнечное масло рафинированное (экспорт)',
    weight: 21,
    volume: 82,
    pallets: 30,
    bodyType: 'Рефрижератор',
    tempMode: '+5°C ... +15°C',
    price: 960000,
    aiEstimate: '920 000 – 1 020 000 ₸',
    paymentModel: 'SAFE',
    commission: 20000,
    insuranceRequested: true,
    shipperName: 'ТОО «АгроЭкспорт Юг»',
    shipperRole: 'Прямой грузовладелец',
    shipperBin: '190240022108',
    shipperStatus: 'verified',
    shipperRating: 4.92,
    isBackhaul: false,
    matchScore: 91,
    bidsCount: 4,
    status: 'open',
    notes: 'Требуется бронь CarGoRuqsat на ПП «Нур Жолы» и китайский дозвол категории C.',
    bids: []
  },
  {
    id: 'CRG-904',
    routeFrom: 'Шымкент',
    addressFrom: 'Индустриальная зона «Онтустик»',
    routeTo: 'Астана',
    addressTo: 'ул. Складская, 12',
    corridor: 'KZ',
    dateLoad: '2026-12-10',
    dateDeliver: '2026-12-12',
    cargoName: 'Пищевые продукты (напитки на паллетах)',
    weight: 19,
    volume: 80,
    pallets: 33,
    bodyType: 'Изотерм',
    tempMode: '+2°C ... +10°C',
    price: 490000,
    aiEstimate: '460 000 – 510 000 ₸',
    paymentModel: 'FREE',
    commission: 0,
    insuranceRequested: false,
    shipperName: 'ТОО «ЮгДистрибуция»',
    shipperRole: 'Торговая компания',
    shipperBin: '160540011903',
    shipperStatus: 'verified',
    shipperRating: 4.7,
    isBackhaul: true,
    matchScore: 89,
    bidsCount: 1,
    status: 'open',
    notes: 'Внутренний рейс по РК. Запись на склад выгрузки через электронный слот.',
    bids: []
  },
  {
    id: 'CRG-905',
    routeFrom: 'Алматы',
    addressFrom: 'Индустриальная зона Алатау',
    routeTo: 'Ташкент',
    addressTo: 'Сергелийский р-н, ТЛЦ «Orient Logistics»',
    corridor: 'KZ-UZ',
    dateLoad: '2026-12-14',
    dateDeliver: '2026-12-16',
    cargoName: 'Кабельная продукция на барабанах',
    weight: 16,
    volume: 65,
    pallets: 14,
    bodyType: 'Тент',
    tempMode: null,
    price: 440000,
    aiEstimate: '420 000 – 470 000 ₸',
    paymentModel: 'SAFE',
    commission: 10000,
    insuranceRequested: true,
    shipperName: 'ТОО «КазЭнергоКабель»',
    shipperRole: 'Прямой грузовладелец',
    shipperBin: '091140003214',
    shipperStatus: 'verified',
    shipperRating: 4.95,
    isBackhaul: false,
    matchScore: 93,
    bidsCount: 2,
    status: 'open',
    notes: 'ПП «Жибек Жолы» / «Капланбек». Требуется CMR и экспортная декларация.',
    bids: []
  }
];

export const INITIAL_TRUCKS = [
  {
    id: 'TRK-301',
    vehicle: 'Volvo FH 500 + Schmitz Cargobull',
    plate: '02 745 KZ 02',
    trailerPlate: '02 881 AA',
    bodyType: 'Тент',
    capacityTons: 22,
    volumeM3: 92,
    location: 'Алматы',
    desiredDirection: 'Россия (Новосибирск, Екатеринбург) / Китай',
    freeDate: '2026-12-11',
    backhaulReady: true,
    carrier: 'ТОО «АлматыТрансЛогистик»',
    carrierRole: 'Транспортная компания',
    verified: true,
    rating: 4.8,
    completedTrips: 124,
    driver: 'Серик Нурланов',
    gpsEnabled: true,
    intlPermits: ['РФ', 'КНР (кат. C)', 'Узбекистан'],
    matchScore: 98,
    status: 'free'
  },
  {
    id: 'TRK-302',
    vehicle: 'Mercedes-Benz Actros 1845 + Krone Cool',
    plate: '01 412 AB 01',
    trailerPlate: '01 902 BB',
    bodyType: 'Рефрижератор',
    capacityTons: 20,
    volumeM3: 86,
    location: 'Алматы',
    desiredDirection: 'Казахстан (Астана, Шымкент) / Китай (Хоргос)',
    freeDate: '2026-12-12',
    backhaulReady: true,
    carrier: 'ТОО «ХолодЛиния КЗ»',
    carrierRole: 'Собственник ТС',
    verified: true,
    rating: 4.9,
    completedTrips: 73,
    driver: 'Марат Жумабеков',
    gpsEnabled: true,
    intlPermits: ['РФ', 'КНР (кат. C)', 'Кыргызстан'],
    matchScore: 94,
    status: 'free'
  },
  {
    id: 'TRK-303',
    vehicle: 'DAF XF 480 + Wielton',
    plate: '17 209 CD 17',
    trailerPlate: '17 314 DD',
    bodyType: 'Тент',
    capacityTons: 21,
    volumeM3: 90,
    location: 'Шымкент',
    desiredDirection: 'Астана / Караганда / Ташкент',
    freeDate: '2026-12-10',
    backhaulReady: true,
    carrier: 'ИП «Оңтүстік Транс»',
    carrierRole: 'Собственник ТС',
    verified: true,
    rating: 4.75,
    completedTrips: 41,
    driver: 'Бакытжан Омаров',
    gpsEnabled: true,
    intlPermits: ['Узбекистан', 'Кыргызстан'],
    matchScore: 90,
    status: 'free'
  },
  {
    id: 'TRK-304',
    vehicle: 'Scania R450 + Kögel Mega',
    plate: '02 118 KZ 02',
    trailerPlate: '02 554 EE',
    bodyType: 'Тент',
    capacityTons: 20,
    volumeM3: 100,
    location: 'Москва (обратка в РК)',
    desiredDirection: 'Астана / Алматы / Караганда',
    freeDate: '2026-12-11',
    backhaulReady: true,
    carrier: 'ТОО «Евразия Фрахт»',
    carrierRole: 'Экспедитор',
    verified: true,
    rating: 4.82,
    completedTrips: 210,
    driver: 'Дмитрий Волков',
    gpsEnabled: true,
    intlPermits: ['РФ', 'ЕАЭС', 'ЕС (CEMТ)'],
    matchScore: 96,
    status: 'free'
  }
];

export const INITIAL_FLEET = [
  {
    id: 'FLT-1',
    model: 'Volvo FH 500',
    plate: '02 745 KZ 02',
    trailer: 'Schmitz Cargobull (Тент 92 м³) • 02 881 AA',
    bodyType: 'Тент',
    capacity: '22 т / 92 м³',
    driver: 'Серик Нурланов',
    status: 'in_transit',
    statusLabel: 'В пути',
    currentLocation: 'Трасса Алматы — Хоргос (210 км)',
    docsStatus: 'verified',
    docExpiry: 'Страховка ОГПО до 18.08.2027',
    calendar: ['В пути', 'Граница', 'Выгрузка', 'Свободен', 'Свободен', 'Назначен', 'В пути']
  },
  {
    id: 'FLT-2',
    model: 'MAN TGX 18.480',
    plate: '02 319 AD 02',
    trailer: 'Krone Profi Liner (Тент 90 м³) • 02 440 AC',
    bodyType: 'Тент',
    capacity: '20 т / 90 м³',
    driver: 'Руслан Ахметов',
    status: 'free',
    statusLabel: 'Свободен',
    currentLocation: 'Алматы, база Илийский тракт',
    docsStatus: 'verified',
    docExpiry: 'Техосмотр до 04.06.2027',
    calendar: ['Свободен', 'Свободен', 'Назначен', 'В пути', 'В пути', 'Выгрузка', 'Свободен']
  },
  {
    id: 'FLT-3',
    model: 'Mercedes-Benz Actros 1845',
    plate: '02 904 EK 02',
    trailer: 'Schmitz Cool (Реф 86 м³) • 02 712 EK',
    bodyType: 'Рефрижератор',
    capacity: '20 т / 86 м³',
    driver: 'Тимур Садыков',
    status: 'loading',
    statusLabel: 'Ожидает загрузку',
    currentLocation: 'ТЛЦ «Даму», Алматы',
    docsStatus: 'update_required',
    docExpiry: 'Международный допуск истекает через 9 дней!',
    calendar: ['Загрузка', 'В пути', 'В пути', 'Выгрузка', 'Свободен', 'Свободен', 'Свободен']
  },
  {
    id: 'FLT-4',
    model: 'DAF XF 105.460',
    plate: '02 601 MM 02',
    trailer: 'Wielton (Бортовой 84 м³) • 02 103 MM',
    bodyType: 'Бортовой',
    capacity: '21 т / 84 м³',
    driver: 'Не назначен',
    status: 'repair',
    statusLabel: 'На ремонте',
    currentLocation: 'СТО «ТракСервис», Алматы',
    docsStatus: 'verified',
    docExpiry: 'Все документы актуальны',
    calendar: ['Ремонт', 'Ремонт', 'Ремонт', 'Свободен', 'Свободен', 'Свободен', 'Свободен']
  }
];

export const INITIAL_DRIVERS = [
  {
    id: 'DRV-1',
    name: 'Серик Нурланов',
    iin: '860714301928',
    phone: '+7 (705) 812-33-09',
    categories: 'B, C, CE, ADR',
    licenseNo: 'KZ 04918273',
    licenseExpiry: '2029-05-14',
    passportExpiry: '2031-11-20',
    assignedTruck: 'Volvo FH 500 (02 745 KZ 02)',
    status: 'verified',
    intlReady: true,
    rating: 4.95
  },
  {
    id: 'DRV-2',
    name: 'Руслан Ахметов',
    iin: '900321350412',
    phone: '+7 (701) 445-19-82',
    categories: 'B, C, CE',
    licenseNo: 'KZ 05129041',
    licenseExpiry: '2028-09-01',
    passportExpiry: '2030-03-11',
    assignedTruck: 'MAN TGX 18.480 (02 319 AD 02)',
    status: 'verified',
    intlReady: true,
    rating: 4.82
  },
  {
    id: 'DRV-3',
    name: 'Тимур Садыков',
    iin: '881105302187',
    phone: '+7 (777) 610-22-40',
    categories: 'B, C, CE',
    licenseNo: 'KZ 03884120',
    licenseExpiry: '2026-12-22',
    passportExpiry: '2028-07-19',
    assignedTruck: 'Mercedes Actros (02 904 EK 02)',
    status: 'update_required',
    intlReady: false,
    warning: 'Срок действия ВУ истекает через 13 дней — требуется обновление',
    rating: 4.74
  }
];

export const INITIAL_SHIPMENTS = [
  {
    id: 'GRZ-2026-0842',
    stageIndex: 8, // Проходит границу
    corridor: 'KZ-CN',
    routeFrom: 'Алматы',
    addressFrom: 'ул. Бекмаханова, 96, ТОО «КазСтройМеталл»',
    routeTo: 'Урумчи (через ПП Нур Жолы)',
    addressTo: 'Urumqi Bonded Logistics Park, Склад C-14',
    distanceKm: 1040,
    progressPct: 62,
    dateLoad: '2026-12-08',
    dateEta: '2026-12-10 18:00',
    cargo: {
      name: 'Металлоконструкции и крепёж (экспорт)',
      weight: '20.4 т',
      volume: '84 м³',
      places: '28 паллет',
      bodyType: 'Тент 92 м³',
      temp: 'Не требуется'
    },
    shipper: {
      name: 'ТОО «КазСтройМеталл»',
      role: 'Прямой грузовладелец',
      bin: '180440019284',
      contact: 'Асхат Сулейменов',
      phone: '+7 (701) 542-88-10',
      verified: true
    },
    carrier: {
      name: 'ТОО «АлматыТрансЛогистик»',
      role: 'Транспортная компания',
      bin: '150940008312',
      contact: 'Даурен Искаков',
      phone: '+7 (777) 319-44-20',
      verified: true
    },
    driver: {
      name: 'Серик Нурланов',
      phone: '+7 (705) 812-33-09',
      license: 'KZ 04918273 (CE, ADR)',
      gpsActive: true,
      lastGps: 'ПП «Нур Жолы» (44.1422° N, 80.3881° E) • 3 мин назад'
    },
    vehicle: {
      tractor: 'Volvo FH 500 • 02 745 KZ 02',
      trailer: 'Schmitz Cargobull • 02 881 AA'
    },
    finance: {
      model: 'SAFE',
      total: 880000,
      commission: 18000,
      carrierPayout: 862000,
      escrowStatus: 'Средства зарезервированы (АО «Банк-партнёр»)',
      prepayment: '0 ₸ (100% после подтверждения доставки и CMR)'
    },
    border: {
      system: 'CarGoRuqsat (выезд из РК)',
      checkpoint: 'ПП «Нур Жолы» — Хоргос',
      ticketNo: 'CRQ-2026-774192',
      slotTime: '09.12.2026 • 11:30',
      status: 'Очередь подтверждена',
      broker: 'ТОО «SilkWay Customs Broker»'
    },
    insurance: {
      provider: 'АО СК «Евразия»',
      policyNo: 'POL-CARGO-88241',
      coverage: '24 500 000 ₸ (Все риски)',
      status: 'Полис активен и оплачен'
    },
    warehouseSlot: {
      warehouse: 'Urumqi Bonded Logistics Park',
      slot: '10.12.2026 • 15:00 – 17:00 (Ворота №4)',
      status: 'Подтверждён'
    },
    documents: [
      { id: 'DOC-1', category: 'Договорные', name: 'Договор-заявка №0842-КЗ', format: 'PDF + ЭЦП', signed: true, aiCheck: 'ok', date: '07.12.2026', retention: 'до 07.12.2031 (5 лет)' },
      { id: 'DOC-2', category: 'Транспортные', name: 'Международная накладная CMR №440918', format: 'Скан + OCR', signed: true, aiCheck: 'ok', date: '08.12.2026', retention: 'до 08.12.2031 (5 лет)' },
      { id: 'DOC-3', category: 'Пограничные', name: 'Талон CarGoRuqsat #CRQ-2026-774192', format: 'PDF + QR', signed: true, aiCheck: 'ok', date: '08.12.2026', retention: 'до 08.12.2031 (5 лет)' },
      { id: 'DOC-4', category: 'Таможенные', name: 'Экспортная декларация ДТ №50209/081226', format: 'XML + ЭЦП', signed: true, aiCheck: 'ok', date: '08.12.2026', retention: 'до 08.12.2031 (5 лет)' },
      { id: 'DOC-5', category: 'Страховые', name: 'Страховой полис POL-CARGO-88241', format: 'PDF', signed: true, aiCheck: 'ok', date: '07.12.2026', retention: 'до 07.12.2031 (5 лет)' },
      { id: 'DOC-6', category: 'Налоговые', name: 'Акт выполненных работ (АВР) и ЭСФ', format: 'Черновик', signed: false, aiCheck: 'pending', date: 'Ожидает доставки', retention: '5 лет после закрытия' }
    ],
    chat: [
      { sender: 'Асхат Сулейменов', role: 'Заказчик', time: '08.12 09:15', text: 'Машина встала на рампу №2, начинаем погрузку 28 паллет.' },
      { sender: 'Серик Нурланов', role: 'Водитель', time: '08.12 11:40', text: 'Загрузка завершена, груз закреплён ремнями, пломба №KZ-99182 установлена. Прикрепил фото и CMR.' },
      { sender: 'ТОО «SilkWay Customs Broker»', role: 'Таможенный брокер', time: '08.12 15:20', text: 'Экспортная ДТ выпущена, загружена в карточку перевозки. Талон CarGoRuqsat подтверждён на завтра 11:30.' },
      { sender: 'Серик Нурланов', role: 'Водитель', time: '09.12 09:50', text: 'Прибыл в зону ожидания ПП «Нур Жолы», встал в электронную очередь по талону. Всё по графику.' }
    ],
    auditLog: [
      { time: '09.12.2026 09:52', actor: 'Система GPS', event: 'Вход в геозону ПП «Нур Жолы» — статус обновлён: «Проходит границу»' },
      { time: '08.12.2026 15:22', actor: 'ТОО «SilkWay Customs Broker»', event: 'Загружена экспортная ДТ №50209/081226 (AI-сверка реквизитов: расхождений нет)' },
      { time: '08.12.2026 11:42', actor: 'Серик Нурланов (Водитель)', event: 'Подтверждена загрузка, прикреплена CMR и 4 фото груза' },
      { time: '07.12.2026 17:10', actor: 'Платёжный партнёр SAFE', event: 'Зарезервирована сумма 880 000 ₸ по безопасной сделке' },
      { time: '07.12.2026 16:05', actor: 'Обе стороны', event: 'Договор-заявка №0842-КЗ подписан ЭЦП с двух сторон' }
    ]
  },
  {
    id: 'GRZ-2026-0839',
    stageIndex: 3, // Документы оформляются
    corridor: 'KZ-RU',
    routeFrom: 'Алматы',
    addressFrom: 'ул. Бекмаханова, 96, Промзона',
    routeTo: 'Екатеринбург',
    addressTo: 'ЕКАД, 5-й км, Склад «УралСнаб»',
    distanceKm: 2380,
    progressPct: 18,
    dateLoad: '2026-12-11',
    dateEta: '2026-12-15 14:00',
    cargo: {
      name: 'Арматура и стальной профиль',
      weight: '20.0 т',
      volume: '76 м³',
      places: '18 связок',
      bodyType: 'Тент 90 м³',
      temp: 'Не требуется'
    },
    shipper: {
      name: 'ТОО «КазСтройМеталл»',
      role: 'Прямой грузовладелец',
      bin: '180440019284',
      contact: 'Асхат Сулейменов',
      phone: '+7 (701) 542-88-10',
      verified: true
    },
    carrier: {
      name: 'ТОО «АлматыТрансЛогистик»',
      role: 'Транспортная компания',
      bin: '150940008312',
      contact: 'Даурен Искаков',
      phone: '+7 (777) 319-44-20',
      verified: true
    },
    driver: {
      name: 'Руслан Ахметов',
      phone: '+7 (701) 445-19-82',
      license: 'KZ 05129041 (CE)',
      gpsActive: false,
      lastGps: 'Ожидает старта рейса (Алматы)'
    },
    vehicle: {
      tractor: 'MAN TGX 18.480 • 02 319 AD 02',
      trailer: 'Krone Profi Liner • 02 440 AC'
    },
    finance: {
      model: 'SAFE',
      total: 940000,
      commission: 19000,
      carrierPayout: 921000,
      escrowStatus: 'Ожидает подписания договора ЭЦП',
      prepayment: '20% после загрузки (по соглашению сторон)'
    },
    border: {
      system: 'ЕАЭС (внутренняя граница)',
      checkpoint: 'ПП «Жайсан» / «Сагарчин»',
      ticketNo: 'Не требуется (СНТ обязательна)',
      slotTime: 'Расчётно 13.12.2026',
      status: 'Проверка СНТ',
      broker: 'Не требуется (ЕАЭС)'
    },
    insurance: {
      provider: 'АО СК «Халык»',
      policyNo: 'Заявка #INS-4410',
      coverage: '18 000 000 ₸',
      status: 'Ожидает оплаты (полис ещё не активен)'
    },
    warehouseSlot: {
      warehouse: 'Склад «УралСнаб»',
      slot: 'Не забронирован',
      status: 'Доступна электронная запись'
    },
    documents: [
      { id: 'DOC-11', category: 'Договорные', name: 'Договор-заявка №0839-РФ', format: 'PDF (требует ЭЦП)', signed: false, aiCheck: 'ok', date: '09.12.2026', retention: '5 лет после подписания' },
      { id: 'DOC-12', category: 'Налоговые', name: 'СНТ №KZ-991042811', format: 'Черновик', signed: false, aiCheck: 'warning', date: '09.12.2026', retention: '5 лет' }
    ],
    chat: [
      { sender: 'Даурен Искаков', role: 'Перевозчик', time: '09.12 08:40', text: 'Назначили MAN TGX (02 319 AD 02) и водителя Руслана Ахметова. Ждём подписания договора ЭЦП.' },
      { sender: 'Асхат Сулейменов', role: 'Заказчик', time: '09.12 09:05', text: 'Отлично, сейчас подпишем договор и внесём резерв SAFE.' }
    ],
    auditLog: [
      { time: '09.12.2026 08:38', actor: 'ТОО «АлматыТрансЛогистик»', event: 'Назначены водитель и транспорт из проверенного профиля' },
      { time: '09.12.2026 08:10', actor: 'Система', event: 'Автоматически сформирован Договор-заявка №0839-РФ' }
    ]
  },
  {
    id: 'GRZ-2026-0815',
    stageIndex: 13, // Расчёт завершён
    corridor: 'KZ',
    routeFrom: 'Караганда',
    addressFrom: 'ул. Складская, 4',
    routeTo: 'Алматы',
    addressTo: 'ул. Бекмаханова, 96',
    distanceKm: 1015,
    progressPct: 100,
    dateLoad: '2026-12-01',
    dateEta: '2026-12-03 16:20',
    cargo: {
      name: 'Листовой прокат 4 мм',
      weight: '19.5 т',
      volume: '48 м³',
      places: '12 пачек',
      bodyType: 'Тент',
      temp: 'Не требуется'
    },
    shipper: {
      name: 'ТОО «КазСтройМеталл»',
      role: 'Прямой грузовладелец',
      bin: '180440019284',
      contact: 'Асхат Сулейменов',
      phone: '+7 (701) 542-88-10',
      verified: true
    },
    carrier: {
      name: 'ТОО «АлматыТрансЛогистик»',
      role: 'Транспортная компания',
      bin: '150940008312',
      contact: 'Даурен Искаков',
      phone: '+7 (777) 319-44-20',
      verified: true
    },
    driver: {
      name: 'Серик Нурланов',
      phone: '+7 (705) 812-33-09',
      license: 'KZ 04918273',
      gpsActive: false,
      lastGps: 'Рейс завершён в Алматы'
    },
    vehicle: {
      tractor: 'Volvo FH 500 • 02 745 KZ 02',
      trailer: 'Schmitz Cargobull • 02 881 AA'
    },
    finance: {
      model: 'SAFE',
      total: 500000,
      commission: 10000,
      carrierPayout: 490000,
      escrowStatus: 'Выплачено перевозчику 04.12.2026',
      prepayment: 'Без предоплаты'
    },
    border: {
      system: 'Внутренний рейс по РК',
      checkpoint: 'Не требуется',
      ticketNo: '—',
      slotTime: '—',
      status: 'Не требуется',
      broker: 'Не требуется'
    },
    insurance: {
      provider: 'АО СК «Евразия»',
      policyNo: 'POL-KZ-77102',
      coverage: '12 000 000 ₸',
      status: 'Завершён без страховых случаев'
    },
    warehouseSlot: {
      warehouse: 'Склад «КазСтройМеталл»',
      slot: '03.12.2026 • 16:00 (Выполнен)',
      status: 'Завершён'
    },
    documents: [
      { id: 'DOC-21', category: 'Договорные', name: 'Договор-заявка №0815-РК', format: 'PDF + ЭЦП', signed: true, aiCheck: 'ok', date: '01.12.2026', retention: 'до 01.12.2031 (5 лет)' },
      { id: 'DOC-22', category: 'Транспортные', name: 'ТТН №88210 с отметкой о доставке', format: 'Скан + OCR', signed: true, aiCheck: 'ok', date: '03.12.2026', retention: 'до 03.12.2031 (5 лет)' },
      { id: 'DOC-23', category: 'Налоговые', name: 'ЭСФ №KZ-77182901 и АВР', format: 'XML + ЭЦП', signed: true, aiCheck: 'ok', date: '04.12.2026', retention: 'до 04.12.2031 (5 лет)' }
    ],
    chat: [
      { sender: 'Асхат Сулейменов', role: 'Заказчик', time: '03.12 16:40', text: 'Груз принят в полном объёме, спасибо за пунктуальность! Выплата по SAFE подтверждена.' }
    ],
    auditLog: [
      { time: '04.12.2026 10:15', actor: 'Платёжный партнёр SAFE', event: 'Переведено 490 000 ₸ перевозчику (комиссия платформы 10 000 ₸)' },
      { time: '03.12.2026 16:35', actor: 'ТОО «КазСтройМеталл»', event: 'Подтверждена доставка и выставлена оценка 5.0 ★' }
    ]
  }
];

export const CUSTOMS_BROKERS = [
  {
    id: 'BRK-1',
    name: 'ТОО «SilkWay Customs Broker»',
    bin: '140640009120',
    geography: 'Хоргос (Нур Жолы), Достык, Алматы',
    directions: ['Казахстан ↔ Китай', 'Транзит через РК'],
    specialization: 'Экспорт/импорт КНР, ДТ, ТД, фитосанитарный контроль',
    experience: '11 лет',
    license: 'Реестр таможенных представителей КГД МФ РК №0148',
    priceFrom: 'от 45 000 ₸ / декларация',
    rating: 4.9,
    reviews: 84,
    verified: true
  },
  {
    id: 'BRK-2',
    name: 'ТОО «Евразия Декларант»',
    bin: '170340014890',
    geography: 'Алматы, Астана, Шымкент, Жибек Жолы',
    directions: ['Казахстан ↔ Узбекистан', 'Казахстан ↔ Европа', 'ЕАЭС'],
    specialization: 'Промышленное оборудование, ADR, негабарит, сертификация',
    experience: '8 лет',
    license: 'Реестр таможенных представителей КГД МФ РК №0293',
    priceFrom: 'от 38 000 ₸ / декларация',
    rating: 4.8,
    reviews: 52,
    verified: true
  },
  {
    id: 'BRK-3',
    name: 'ТОО «АктауПорт Брокер»',
    bin: '160940007721',
    geography: 'Актау, Курык, Атырау, Западный Казахстан',
    directions: ['Казахстан ↔ Европа (ТМТМ)', 'Азербайджан / Грузия'],
    specialization: 'Мультимодальные и паромные перевозки, нефтегаз',
    experience: '9 лет',
    license: 'Реестр таможенных представителей КГД МФ РК №0215',
    priceFrom: 'от 55 000 ₸ / декларация',
    rating: 4.85,
    reviews: 37,
    verified: true
  }
];

export const ROADSIDE_SERVICES = [
  { id: 'SRV-1', type: 'Стоянка TIR', name: 'TIR-Паркинг «Хоргос Восток»', distance: '4 км от ПП Нур Жолы', details: 'Охрана 24/7, видеонаблюдение, душ, Wi-Fi • 2 500 ₸/сутки', phone: '+7 (702) 411-90-12' },
  { id: 'SRV-2', type: 'АЗС', name: 'АЗС Qazaq Oil (Дизель Евро-5)', distance: '12 км • трасса А-2', details: 'ДТ зимнее • оплата топливными картами и Kaspi', phone: '+7 (727) 330-01-01' },
  { id: 'SRV-3', type: 'СТО / Шиномонтаж', name: 'Грузовой сервис «Магистраль Truck»', distance: '18 км • Жаркент', details: 'Компьютерная диагностика Volvo/MAN/DAF, шиномонтаж 22.5"', phone: '+7 (701) 889-12-34' },
  { id: 'SRV-4', type: 'Кафе / Отдых', name: 'Кемпинг «Жібек Жолы»', distance: '6 км от ПП Нур Жолы', details: 'Горячее питание 24/7, душевые, гостиница от 6 000 ₸', phone: '+7 (775) 204-55-18' },
  { id: 'SRV-5', type: 'Эвакуатор', name: 'Грузовая эвакуация 24/7 «Тягач-Помощь»', distance: 'Выезд по Алматинской и Жетысуской обл.', details: 'Буксировка фур до 40 т, выездной электрик', phone: '+7 (707) 911-00-44' }
];

export const NOTIFICATIONS = [
  { id: 'N1', unread: true, time: '5 мин назад', title: 'Новое предложение по грузу CRG-901', desc: 'ИП «Байтурсын Авто» предложил 695 000 ₸ (Алматы → Новосибирск)' },
  { id: 'N2', unread: true, time: '22 мин назад', title: 'CarGoRuqsat: очередь подтверждена', desc: 'Рейс GRZ-2026-0842 • ПП «Нур Жолы», слот 09.12 в 11:30' },
  { id: 'N3', unread: true, time: '1 час назад', title: 'Истекает срок действия документа', desc: 'Водитель Тимур Садыков: ВУ действительно ещё 13 дней' },
  { id: 'N4', unread: false, time: 'Вчера', title: 'Договор-заявка №0842-КЗ подписан ЭЦП', desc: 'Электронный оригинал сохранён в 5-летнем архиве' }
];
