import {
  ROLES,
  VERIFICATION_STATUSES,
  SHIPMENT_STAGES,
  INITIAL_CARGOS,
  INITIAL_TRUCKS,
  INITIAL_FLEET,
  INITIAL_DRIVERS,
  INITIAL_SHIPMENTS,
  CUSTOMS_BROKERS,
  ROADSIDE_SERVICES,
  NOTIFICATIONS
} from './data.js';

// Deep clone initial data for mutable session state
const state = {
  role: 'shipper',
  view: 'dashboard',
  selectedShipmentId: 'GRZ-2026-0842',
  shipmentTab: 'overview',
  driverTab: 'trip',
  servicesTab: 'brokers',
  docFilterCat: 'Все',
  docSearch: '',
  cargoFilters: { search: '', corridor: 'ALL', body: 'ALL', safeOnly: false, backhaulOnly: false },
  truckFilters: { search: '', body: 'ALL', backhaulOnly: false },
  roadsideFilter: 'Все',
  cargos: structuredClone(INITIAL_CARGOS),
  trucks: structuredClone(INITIAL_TRUCKS),
  fleet: structuredClone(INITIAL_FLEET),
  drivers: structuredClone(INITIAL_DRIVERS),
  shipments: structuredClone(INITIAL_SHIPMENTS),
  notifications: structuredClone(NOTIFICATIONS),
  draftCargo: {
    routeFrom: '',
    addressFrom: '',
    routeTo: '',
    addressTo: '',
    dateLoad: '2026-12-15',
    cargoName: '',
    weight: 20,
    volume: 86,
    pallets: 30,
    bodyType: 'Тент',
    tempMode: '',
    price: 500000,
    paymentModel: 'SAFE',
    insuranceRequested: true,
    notes: ''
  },
  aiMessages: [
    {
      from: 'bot',
      html: 'Здравствуйте! Я <strong>AI-диспетчер «Груз.ком»</strong>. Отправьте описание груза обычным текстом, спросите ориентировочную ставку или список документов для международной перевозки.'
    }
  ]
};

// Format currency KZT
function fmtKzt(num) {
  return Number(num || 0).toLocaleString('ru-RU') + ' ₸';
}

function calcSafeCommission(price) {
  const p = Number(price) || 0;
  if (p <= 0) return 0;
  const raw = Math.round((p * 0.02) / 1000) * 1000;
  return Math.max(5000, Math.min(100000, raw));
}

function showToast(msg) {
  const stack = document.getElementById('toastStack');
  const el = document.createElement('div');
  el.className = 'toast';
  el.textContent = msg;
  stack.appendChild(el);
  setTimeout(() => el.remove(), 3800);
}

function openModal(html) {
  const backdrop = document.getElementById('modalBackdrop');
  const box = document.getElementById('modalBox');
  box.innerHTML = html;
  backdrop.classList.remove('hidden');
  box.querySelectorAll('[data-close-modal]').forEach(btn => {
    btn.addEventListener('click', closeModal);
  });
}

function closeModal() {
  document.getElementById('modalBackdrop').classList.add('hidden');
}

// Parse free-text cargo description (Section 5.1)
function parseCargoText(text) {
  const lower = text.toLowerCase();
  const cities = ['Алматы', 'Астана', 'Шымкент', 'Караганда', 'Актау', 'Новосибирск', 'Москва', 'Екатеринбург', 'Урумчи', 'Хоргос', 'Ташкент', 'Бишкек'];
  const foundCities = [];
  cities.forEach(c => {
    const idx = lower.indexOf(c.toLowerCase());
    if (idx !== -1) foundCities.push({ city: c, idx });
  });
  foundCities.sort((a, b) => a.idx - b.idx);

  const routeFrom = foundCities[0]?.city || 'Алматы';
  const routeTo = foundCities[1]?.city || 'Новосибирск';

  const weightMatch = text.match(/(\d+(?:[.,]\d+)?)\s*(?:т|тонн)/i);
  const weight = weightMatch ? parseFloat(weightMatch[1].replace(',', '.')) : 20;

  let bodyType = 'Тент';
  if (lower.includes('реф')) bodyType = 'Рефрижератор';
  else if (lower.includes('изотерм')) bodyType = 'Изотерм';
  else if (lower.includes('борт') || lower.includes('открыт')) bodyType = 'Бортовой';
  else if (lower.includes('трал') || lower.includes('негабарит')) bodyType = 'Трал';

  let cargoName = 'Строительные материалы';
  if (lower.includes('оборуд')) cargoName = 'Промышленное оборудование';
  else if (lower.includes('продукт') || lower.includes('масл') || lower.includes('пищ')) cargoName = 'Пищевые продукты';
  else if (lower.includes('металл') || lower.includes('арматур')) cargoName = 'Металлопрокат';
  else if (lower.includes('кабел')) cargoName = 'Кабельная продукция';

  const isIntl = ['Новосибирск', 'Москва', 'Екатеринбург', 'Урумчи', 'Ташкент', 'Бишкек'].includes(routeTo);
  const basePrice = routeTo === 'Москва' ? 1180000 : routeTo === 'Урумчи' ? 920000 : routeTo === 'Новосибирск' ? 710000 : isIntl ? 540000 : 460000;
  const price = bodyType === 'Рефрижератор' ? basePrice + 120000 : basePrice;

  return {
    routeFrom,
    routeTo,
    weight,
    volume: weight >= 18 ? 86 : 60,
    pallets: weight >= 18 ? 32 : 20,
    bodyType,
    cargoName,
    dateLoad: '2026-12-10',
    price,
    aiMin: price - 40000,
    aiMax: price + 50000
  };
}

// Navigation configs (matching Section 19.1 and 19.2)
function getNavConfig() {
  if (state.role === 'shipper') {
    return [
      { id: 'post-cargo', label: 'Разместить груз', icon: '＋', cta: true },
      { section: 'Основное' },
      { id: 'dashboard', label: 'Главная', icon: '⊞' },
      { id: 'find-truck', label: 'Найти машину', icon: '🚚', count: state.trucks.length },
      { id: 'shipments', label: 'Мои перевозки', icon: '📦', count: state.shipments.length },
      { id: 'documents', label: 'Мои документы', icon: '🗂' },
      { section: 'Сервисы и доверие' },
      { id: 'services', label: 'Страхование и Таможня', icon: '🛡' },
      { id: 'verification', label: 'Проверка и Профиль', icon: '✓' }
    ];
  }
  return [
    { id: 'find-cargo', label: 'Найти груз', icon: '🔍', cta: true, count: state.cargos.length },
    { section: 'Работа и автопарк' },
    { id: 'dashboard', label: 'Главная', icon: '⊞' },
    { id: 'post-truck', label: 'Разместить машину', icon: '＋' },
    { id: 'fleet', label: 'Мои автомобили', icon: '🚛', count: state.fleet.length },
    { id: 'drivers', label: 'Мои водители', icon: '👤', count: state.drivers.length },
    { id: 'shipments', label: 'Мои перевозки', icon: '📦', count: state.shipments.length },
    { section: 'Граница и расчёты' },
    { id: 'cargoruqsat', label: 'CarGoRuqsat / Граница', icon: '🛂' },
    { id: 'documents', label: 'Документы (5 лет)', icon: '🗂' },
    { id: 'payments', label: 'Оплата и SAFE', icon: '₸' }
  ];
}

const VIEW_TITLES = {
  dashboard: ['Главная панель', 'От заявки до доставки — всё в одном месте'],
  'post-cargo': ['Разместить груз', 'Быстрая форма или AI-создание из текста / голоса'],
  'find-truck': ['Найти машину', 'Проверенный свободный транспорт и автоподбор'],
  'find-cargo': ['Биржа грузов', 'Прямые грузовладельцы, торги и обратные загрузки'],
  'post-truck': ['Разместить свободную машину', 'Без повторного ввода — выбор из вашего автопарка'],
  shipments: ['Мои перевозки', 'Активные рейсы, торги и завершённые доставки'],
  'shipment-detail': ['Единая карточка перевозки', 'Одна перевозка — вся информация, документы и чат'],
  documents: ['5-летний электронный архив', 'Договоры, CMR, ТТН, ЭСФ, СНТ, таможня и CarGoRuqsat'],
  services: ['Страхование, Таможня и Разрешения', 'Проверенные брокеры, дозволы и страховые полисы'],
  verification: ['Проверка компании и документы', 'Система доверия и контроль сроков действия'],
  fleet: ['Мои автомобили и Календарь', 'Управление автопарком и реальная доступность по датам'],
  drivers: ['Мои водители', 'Верификация, категории и контроль сроков документов'],
  cargoruqsat: ['CarGoRuqsat и прохождение границы', 'Автозаполнение из профиля и контроль талонов на выезд из РК'],
  payments: ['Безопасные расчёты (SAFE / FREE)', 'Резервирование средств, комиссии и история выплат']
};

// Render Shell + Current View
function renderApp() {
  const shell = document.getElementById('appShell');
  const isDriver = state.role === 'driver';
  shell.classList.toggle('driver-mode', isDriver);

  // Role buttons active state
  document.querySelectorAll('.role-btn').forEach(btn => {
    btn.classList.toggle('active', btn.dataset.role === state.role);
  });

  if (isDriver) {
    renderDriverMobileView();
    return;
  }

  renderSidebar();
  renderTopbar();

  const ws = document.getElementById('workspace');
  switch (state.view) {
    case 'dashboard': ws.innerHTML = state.role === 'shipper' ? viewShipperDashboard() : viewCarrierDashboard(); break;
    case 'post-cargo': ws.innerHTML = viewPostCargo(); break;
    case 'find-truck': ws.innerHTML = viewFindTruck(); break;
    case 'find-cargo': ws.innerHTML = viewFindCargo(); break;
    case 'post-truck': ws.innerHTML = viewPostTruck(); break;
    case 'shipments': ws.innerHTML = viewShipments(); break;
    case 'shipment-detail': ws.innerHTML = viewShipmentDetail(); break;
    case 'documents': ws.innerHTML = viewDocumentsArchive(); break;
    case 'services': ws.innerHTML = viewServices(); break;
    case 'verification': ws.innerHTML = viewVerification(); break;
    case 'fleet': ws.innerHTML = viewFleet(); break;
    case 'drivers': ws.innerHTML = viewDrivers(); break;
    case 'cargoruqsat': ws.innerHTML = viewCarGoRuqsat(); break;
    case 'payments': ws.innerHTML = viewPayments(); break;
    default: ws.innerHTML = viewShipperDashboard();
  }

  bindViewHandlers();
}

function renderSidebar() {
  const nav = document.getElementById('sideNav');
  const items = getNavConfig();
  nav.innerHTML = items.map(item => {
    if (item.section) return `<div class="nav-section-label">${item.section}</div>`;
    const isActive = state.view === item.id || (state.view === 'shipment-detail' && item.id === 'shipments');
    return `
      <button class="nav-item ${item.cta ? 'cta-nav' : ''} ${isActive && !item.cta ? 'active' : ''}" data-nav="${item.id}">
        <span class="nav-item-left">
          <span>${item.icon}</span>
          <span>${item.label}</span>
        </span>
        ${item.count !== undefined ? `<span class="nav-count">${item.count}</span>` : ''}
      </button>
    `;
  }).join('');

  nav.querySelectorAll('[data-nav]').forEach(btn => {
    btn.addEventListener('click', () => {
      state.view = btn.dataset.nav;
      document.getElementById('sidebar').classList.remove('open');
      renderApp();
    });
  });

  const profile = ROLES[state.role];
  document.getElementById('sidebarProfile').innerHTML = `
    <div class="profile-card-mini">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;">
        <span class="badge badge-success" title="Прохождение проверки платформы «Груз.ком» (не является госаккредитацией)">✓ Проверен</span>
        <span class="num" style="font-size:11.5px;font-weight:700;color:#d97706;">★ ${profile.rating}</span>
      </div>
      <div class="company-title" style="margin-top:7px;">${profile.company}</div>
      <div class="company-meta">${profile.badge} • БИН ${profile.bin}</div>
    </div>
  `;
}

function renderTopbar() {
  const [title, sub] = VIEW_TITLES[state.view] || ['Груз.ком', ''];
  document.getElementById('pageTitle').textContent = title;
  document.getElementById('pageSubtitle').textContent = sub;

  const profile = ROLES[state.role];
  const initials = profile.contact.split(' ').map(w => w[0]).join('');
  document.getElementById('companyChip').innerHTML = `
    <div class="company-avatar">${initials}</div>
    <div>
      <div style="font-weight:700;line-height:1.2;">${profile.contact}</div>
      <div style="font-size:10.5px;color:#64748b;">${profile.badge}</div>
    </div>
  `;

  const unread = state.notifications.filter(n => n.unread).length;
  const badge = document.getElementById('notifBadge');
  badge.textContent = unread;
  badge.classList.toggle('hidden', unread === 0);

  document.getElementById('notifDropdown').innerHTML = `
    <div class="notif-head">
      <span>Уведомления (${state.notifications.length})</span>
      <button class="btn btn-ghost btn-sm" id="markAllReadBtn">Прочитать все</button>
    </div>
    ${state.notifications.map(n => `
      <div class="notif-item ${n.unread ? 'unread' : ''}">
        <div class="notif-title">${n.title}</div>
        <div class="notif-desc">${n.desc}</div>
        <div class="notif-time">${n.time}</div>
      </div>
    `).join('')}
  `;
  const markBtn = document.getElementById('markAllReadBtn');
  if (markBtn) {
    markBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      state.notifications.forEach(n => n.unread = false);
      renderTopbar();
    });
  }
}

// =========================================================================
// SHIPPER VIEWS
// =========================================================================

function viewShipperDashboard() {
  const activeShipments = state.shipments.filter(s => s.stageIndex < 13);
  const myOpenCargos = state.cargos.filter(c => c.shipperBin === ROLES.shipper.bin || c.id === 'CRG-901');

  return `
    <div class="ai-hero-bar">
      <div class="ai-hero-top">
        <div>
          <div class="ai-hero-title">✦ Создать заявку за 10 секунд через AI-диспетчера</div>
          <div class="ai-hero-sub">Напишите обычным текстом или продиктуйте — система сама заполнит маршрут, вес, кузов и оценит стоимость</div>
        </div>
        <button class="btn btn-sm" style="background:rgba(255,255,255,0.16);color:#fff;" id="voiceDemoBtn">🎤 Продиктовать (демо)</button>
      </div>
      <div class="ai-parse-row">
        <input class="ai-parse-input" id="heroAiInput" value="Алматы — Новосибирск, 20 тонн, тент, строительные материалы, загрузка 10 декабря" />
        <button class="btn btn-emerald" id="heroAiParseBtn">Распознать и создать заявку →</button>
      </div>
    </div>

    <div class="quick-tiles">
      <button class="quick-tile" data-goto="post-cargo">
        <div class="quick-tile-icon" style="background:#eff6ff;color:#2563eb;">＋</div>
        <div class="quick-tile-title">Разместить груз</div>
        <div class="quick-tile-desc">Короткая форма, SAFE и страховка в 1 клик</div>
      </button>
      <button class="quick-tile" data-goto="find-truck">
        <div class="quick-tile-icon" style="background:#ecfdf5;color:#059669;">🚚</div>
        <div class="quick-tile-title">Найти машину</div>
        <div class="quick-tile-desc">${state.trucks.length} проверенных авто с автоподбором</div>
      </button>
      <button class="quick-tile" data-goto="documents">
        <div class="quick-tile-icon" style="background:#eef2ff;color:#4f46e5;">🗂</div>
        <div class="quick-tile-title">Мои документы</div>
        <div class="quick-tile-desc">5-летний архив договоров, CMR, ЭСФ, СНТ</div>
      </button>
      <button class="quick-tile" data-goto="services">
        <div class="quick-tile-icon" style="background:#fffbeb;color:#d97706;">🛡</div>
        <div class="quick-tile-title">Страхование и Таможня</div>
        <div class="quick-tile-desc">Проверенные брокеры, дозволы и полисы</div>
      </button>
    </div>

    <div class="grid grid-4" style="margin-bottom:18px;">
      <div class="kpi-card">
        <div class="kpi-label">Активные рейсы</div>
        <div class="kpi-value num">${activeShipments.length}</div>
        <div class="kpi-foot">1 проходит границу (Нур Жолы)</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Открытые заявки на бирже</div>
        <div class="kpi-value num">${myOpenCargos.length}</div>
        <div class="kpi-foot">Получено ${myOpenCargos.reduce((a, b) => a + (b.bids?.length || 0), 0)} предложения от перевозчиков</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Зарезервировано в SAFE</div>
        <div class="kpi-value num">880 000 ₸</div>
        <div class="kpi-foot">Выплата после подтверждения CMR</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Документов в 5-летнем архиве</div>
        <div class="kpi-value num">114</div>
        <div class="kpi-foot">100% подписаны ЭЦП / проверены</div>
      </div>
    </div>

    <div class="grid grid-2">
      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Активные перевозки</div>
            <div class="card-sub">Нажмите на рейс, чтобы открыть Единую карточку</div>
          </div>
          <button class="btn btn-ghost btn-sm" data-goto="shipments">Все рейсы →</button>
        </div>
        <div class="listing-stack">
          ${state.shipments.map(s => `
            <div class="card" style="padding:13px;cursor:pointer;border-color:#e2e8f0;" data-open-shipment="${s.id}">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;">
                <span class="route-headline" style="font-size:14px;">${s.routeFrom} <span class="route-arrow">→</span> ${s.routeTo}</span>
                <span class="badge ${s.stageIndex === 13 ? 'badge-success' : 'badge-primary'}">${SHIPMENT_STAGES[s.stageIndex].label}</span>
              </div>
              <div class="listing-meta">
                <span class="num">${s.id}</span>
                <span>${s.cargo.name} (${s.cargo.weight})</span>
                <span>${s.carrier.name}</span>
              </div>
              <div style="display:flex;justify-content:space-between;align-items:center;margin-top:9px;">
                <span class="badge badge-success">🛡 ${s.finance.model} • ${fmtKzt(s.finance.total)}</span>
                <span style="font-size:12px;color:#2563eb;font-weight:600;">Открыть карточку →</span>
              </div>
            </div>
          `).join('')}
        </div>
      </div>

      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Торги: поступили предложения (${myOpenCargos[0]?.bids?.length || 0})</div>
            <div class="card-sub">Груз ${myOpenCargos[0]?.id}: ${myOpenCargos[0]?.routeFrom} → ${myOpenCargos[0]?.routeTo} (${myOpenCargos[0]?.weight} т)</div>
          </div>
          <span class="badge badge-indigo">Ориентир AI: ${myOpenCargos[0]?.aiEstimate || ''}</span>
        </div>
        <div class="listing-stack">
          ${(myOpenCargos[0]?.bids || []).map(bid => `
            <div class="card" style="padding:13px;">
              <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px;">
                <div>
                  <div style="font-weight:700;font-size:13.5px;">${bid.carrier}</div>
                  <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:4px;">
                    <span class="badge badge-neutral">${bid.role}</span>
                    <span class="badge badge-success">✓ Проверен</span>
                    <span class="badge badge-warning">★ ${bid.rating} (${bid.trips} рейсов)</span>
                  </div>
                </div>
                <div style="text-align:right;">
                  <div class="num" style="font-size:17px;font-weight:800;">${fmtKzt(bid.price)}</div>
                  <div style="font-size:11px;color:#64748b;">Срок: ${bid.eta}</div>
                </div>
              </div>
              <div style="font-size:12px;color:#475569;margin-top:8px;">🚛 ${bid.truck} • Водитель: ${bid.driver}</div>
              <div style="font-size:12px;color:#64748b;margin-top:4px;">«${bid.comment}»</div>
              <div style="display:flex;justify-content:flex-end;gap:8px;margin-top:10px;">
                <button class="btn btn-primary btn-sm" data-accept-bid="${bid.id}" data-cargo-id="${myOpenCargos[0].id}">Выбрать перевозчика и создать рейс</button>
              </div>
            </div>
          `).join('')}
        </div>
      </div>
    </div>
  `;
}

function viewPostCargo() {
  const d = state.draftCargo;
  const comm = d.paymentModel === 'SAFE' ? calcSafeCommission(d.price) : 0;
  const carrierGets = Math.max(0, (Number(d.price) || 0) - comm);

  return `
    <div class="card" style="margin-bottom:16px;background:linear-gradient(135deg,#eef2ff,#eff6ff);border-color:#c7d2fe;">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;margin-bottom:10px;">
        <div>
          <div style="font-weight:750;color:#312e81;">✦ Быстрое заполнение через AI (текст, Telegram, WhatsApp или голос)</div>
          <div style="font-size:12px;color:#4338ca;">Вставьте сообщение от менеджера или нажмите «Пример», чтобы заполнить все поля ниже автоматически</div>
        </div>
        <button class="btn btn-outline btn-sm" id="fillSampleTextBtn">Вставить пример</button>
      </div>
      <div style="display:flex;gap:8px;flex-wrap:wrap;">
        <input class="input" style="flex:1;min-width:240px;" id="postCargoAiText" placeholder="Например: Алматы — Урумчи, 20 тонн, рефрижератор, продукты, загрузка 15 декабря" />
        <button class="btn btn-indigo" id="postCargoAiParseBtn">✦ Заполнить форму</button>
      </div>
    </div>

    <form id="postCargoForm" class="grid grid-2" style="align-items:start;">
      <div class="card">
        <div class="card-header">
          <div class="card-title">1. Маршрут и параметры груза</div>
          <span class="badge badge-neutral">Минимум полей</span>
        </div>
        <div class="form-grid">
          <div class="form-group">
            <label class="form-label">Город загрузки *</label>
            <input class="input" name="routeFrom" required value="${d.routeFrom || 'Алматы'}" placeholder="Алматы" />
          </div>
          <div class="form-group">
            <label class="form-label">Город выгрузки *</label>
            <input class="input" name="routeTo" required value="${d.routeTo || 'Новосибирск'}" placeholder="Новосибирск" />
          </div>
          <div class="form-group">
            <label class="form-label">Адрес загрузки</label>
            <input class="input" name="addressFrom" value="${d.addressFrom || 'ул. Бекмаханова, 96, Промзона'}" />
          </div>
          <div class="form-group">
            <label class="form-label">Адрес выгрузки</label>
            <input class="input" name="addressTo" value="${d.addressTo || 'Логистический терминал, рампа №3'}" />
          </div>
          <div class="form-group">
            <label class="form-label">Дата загрузки *</label>
            <input class="input" type="date" name="dateLoad" required value="${d.dateLoad || '2026-12-15'}" />
          </div>
          <div class="form-group">
            <label class="form-label">Тип кузова *</label>
            <select class="select" name="bodyType">
              ${['Тент', 'Рефрижератор', 'Изотерм', 'Бортовой', 'Трал'].map(b => `<option ${d.bodyType === b ? 'selected' : ''}>${b}</option>`).join('')}
            </select>
          </div>
          <div class="form-group full">
            <label class="form-label">Наименование груза *</label>
            <input class="input" name="cargoName" required value="${d.cargoName || 'Строительные материалы (паллеты)'}" />
          </div>
          <div class="form-group">
            <label class="form-label">Вес (тонн)</label>
            <input class="input num" type="number" step="0.5" name="weight" value="${d.weight}" />
          </div>
          <div class="form-group">
            <label class="form-label">Объём (м³) / Мест (паллет)</label>
            <div style="display:flex;gap:8px;">
              <input class="input num" style="width:50%;" type="number" name="volume" value="${d.volume}" placeholder="м³" />
              <input class="input num" style="width:50%;" type="number" name="pallets" value="${d.pallets}" placeholder="мест" />
            </div>
          </div>
          <div class="form-group full">
            <label class="form-label">Температурный режим и доп. требования</label>
            <textarea class="textarea" name="notes" placeholder="Способ погрузки, ремни, пропуска, слот склада...">${d.notes || 'Задняя/боковая погрузка, 12 ремней. Наличие GPS желательно.'}</textarea>
          </div>
        </div>
      </div>

      <div style="display:flex;flex-direction:column;gap:16px;">
        <div class="card">
          <div class="card-header">
            <div class="card-title">2. Стоимость и модель расчёта</div>
            <span class="badge badge-indigo">✦ AI-ориентир: ${fmtKzt((d.price || 500000) - 35000)} – ${fmtKzt((d.price || 500000) + 45000)}</span>
          </div>
          <div class="form-group" style="margin-bottom:14px;">
            <label class="form-label">Предлагаемая стоимость перевозки (₸)</label>
            <input class="input num" type="number" step="10000" id="cargoPriceInput" name="price" value="${d.price || 500000}" style="font-size:16px;font-weight:700;" />
            <span style="font-size:11.5px;color:#64748b;">Ориентировочная цена AI не является коммерческим предложением — перевозчики смогут присылать свои ставки.</span>
          </div>

          <div class="toggle-cards" style="margin-bottom:12px;">
            <div class="toggle-card ${d.paymentModel === 'SAFE' ? 'selected' : ''}" data-pay-model="SAFE">
              <div style="display:flex;justify-content:space-between;align-items:center;">
                <strong>🛡 Модель SAFE</strong>
                <span class="badge badge-success">Рекомендуем</span>
              </div>
              <div style="font-size:11.5px;color:#475569;margin-top:4px;">Резервирование через банк-партнёр, выплата после доставки и CMR.</div>
            </div>
            <div class="toggle-card ${d.paymentModel === 'FREE' ? 'selected-blue' : ''}" data-pay-model="FREE">
              <strong>🤝 Модель FREE</strong>
              <div style="font-size:11.5px;color:#475569;margin-top:4px;">Прямой расчёт сторон. Архив, ЭДО, рейтинг и GPS остаются доступными.</div>
            </div>
          </div>

          <div class="safe-box" id="safeCalcBox" style="${d.paymentModel === 'FREE' ? 'background:#f8fafc;border-color:#e2e8f0;' : ''}">
            <div class="kv-list">
              <div class="kv-row"><span class="kv-key">Стоимость перевозки</span><span class="kv-val num" id="calcTotal">${fmtKzt(d.price || 500000)}</span></div>
              <div class="kv-row"><span class="kv-key">Комиссия платформы «Груз.ком»</span><span class="kv-val num" id="calcComm">${fmtKzt(comm)}</span></div>
              <div class="kv-row"><span class="kv-key">К выплате перевозчику</span><span class="kv-val num" style="color:#047857;" id="calcPayout">${fmtKzt(carrierGets)}</span></div>
            </div>
          </div>
        </div>

        <div class="card">
          <div class="card-title" style="margin-bottom:10px;">3. Дополнительные опции</div>
          <label style="display:flex;gap:10px;align-items:flex-start;cursor:pointer;">
            <input type="checkbox" name="insuranceRequested" ${d.insuranceRequested ? 'checked' : ''} style="margin-top:3px;" />
            <div>
              <div style="font-weight:700;font-size:13.5px;">Застраховать груз (от 0.12% от стоимости груза)</div>
              <div style="font-size:11.5px;color:#64748b;margin-top:2px;">
                Важно: отметка означает отправку заявки в страховую компанию. Полис вступает в силу только после согласования страховщиком, оплаты и выпуска полиса.
              </div>
            </div>
          </label>
          <div style="margin-top:16px;display:flex;gap:10px;">
            <button type="submit" class="btn btn-primary btn-lg" style="flex:1;">Опубликовать груз на бирже</button>
            <button type="button" class="btn btn-outline btn-lg" data-goto="dashboard">Отмена</button>
          </div>
        </div>
      </div>
    </form>
  `;
}

function viewFindTruck() {
  const f = state.truckFilters;
  const filtered = state.trucks.filter(t => {
    const q = f.search.toLowerCase();
    const matchText = !q || t.location.toLowerCase().includes(q) || t.desiredDirection.toLowerCase().includes(q) || t.vehicle.toLowerCase().includes(q);
    const matchBody = f.body === 'ALL' || t.bodyType === f.body;
    const matchBack = !f.backhaulOnly || t.backhaulReady;
    return matchText && matchBody && matchBack;
  });

  return `
    <div class="filter-bar">
      <input class="input" style="flex:1;min-width:220px;" id="truckSearchInput" value="${f.search}" placeholder="Поиск по городу, направлению или марке авто..." />
      <select class="select" id="truckBodyFilter">
        <option value="ALL">Любой кузов</option>
        ${['Тент', 'Рефрижератор', 'Изотерм', 'Бортовой'].map(b => `<option value="${b}" ${f.body === b ? 'selected' : ''}>${b}</option>`).join('')}
      </select>
      <label style="display:inline-flex;align-items:center;gap:6px;font-size:12.5px;font-weight:600;cursor:pointer;">
        <input type="checkbox" id="truckBackhaulFilter" ${f.backhaulOnly ? 'checked' : ''} /> Готовы к обратной загрузке
      </label>
    </div>

    <div class="listing-stack">
      ${filtered.map(t => `
        <div class="listing-card">
          <div>
            <div class="route-headline">
              <span>📍 ${t.location}</span>
              <span class="route-arrow">→</span>
              <span>${t.desiredDirection}</span>
            </div>
            <div class="listing-meta">
              <span><strong>${t.vehicle}</strong> (${t.plate})</span>
              <span>Кузов: ${t.bodyType} • ${t.capacityTons} т / ${t.volumeM3} м³</span>
              <span>Свободна с: <strong class="num">${t.freeDate}</strong></span>
            </div>
            <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:8px;">
              <span class="badge badge-indigo">✦ Совпадение ${t.matchScore}%</span>
              ${t.gpsEnabled ? '<span class="badge badge-primary">📡 GPS подключён</span>' : ''}
              ${t.backhaulReady ? '<span class="badge badge-success">↩ Обратная загрузка</span>' : ''}
              ${t.intlPermits.map(p => `<span class="badge badge-neutral">Допуск: ${p}</span>`).join('')}
            </div>
          </div>

          <div>
            <div style="font-weight:700;font-size:13.5px;">${t.carrier}</div>
            <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:5px;">
              <span class="badge badge-neutral">${t.carrierRole}</span>
              <span class="badge badge-success" title="Прошёл проверку платформы «Груз.ком»">✓ Проверен</span>
              <span class="badge badge-warning">★ ${t.rating} (${t.completedTrips} рейсов)</span>
            </div>
            <div style="font-size:12px;color:#64748b;margin-top:6px;">Водитель: ${t.driver}</div>
          </div>

          <div class="price-col">
            <button class="btn btn-primary" data-offer-truck="${t.id}">Предложить груз</button>
            <span class="price-sub">Без повторного ввода данных</span>
          </div>
        </div>
      `).join('') || '<div class="card">Подходящих машин не найдено. Измените параметры фильтра.</div>'}
    </div>
  `;
}

// =========================================================================
// CARRIER VIEWS
// =========================================================================

function viewCarrierDashboard() {
  const backhaulCount = state.cargos.filter(c => c.isBackhaul).length;
  return `
    <div class="alert alert-warning">
      <div>
        <strong>Автоматический контроль сроков документов:</strong>
        у водителя <strong>Тимура Садыкова</strong> истекает срок действия ВУ через 13 дней, а у тягача <strong>Mercedes Actros (02 904 EK 02)</strong> заканчивается международный допуск через 9 дней.
      </div>
      <button class="btn btn-outline btn-sm" data-goto="drivers">Обновить →</button>
    </div>

    <div class="quick-tiles">
      <button class="quick-tile" data-goto="find-cargo">
        <div class="quick-tile-icon" style="background:#eff6ff;color:#2563eb;">🔍</div>
        <div class="quick-tile-title">Найти груз</div>
        <div class="quick-tile-desc">${state.cargos.length} актуальных заявок (${backhaulCount} обратки)</div>
      </button>
      <button class="quick-tile" data-goto="post-truck">
        <div class="quick-tile-icon" style="background:#ecfdf5;color:#059669;">🚛</div>
        <div class="quick-tile-title">Разместить машину</div>
        <div class="quick-tile-desc">Выбор авто из вашего автопарка за 10 сек</div>
      </button>
      <button class="quick-tile" data-goto="cargoruqsat">
        <div class="quick-tile-icon" style="background:#eef2ff;color:#4f46e5;">🛂</div>
        <div class="quick-tile-title">CarGoRuqsat / Граница</div>
        <div class="quick-tile-desc">Автоподстановка профиля и талоны очереди</div>
      </button>
      <button class="quick-tile" data-goto="fleet">
        <div class="quick-tile-icon" style="background:#fffbeb;color:#d97706;">📅</div>
        <div class="quick-tile-title">Календарь автопарка</div>
        <div class="quick-tile-desc">${state.fleet.length} авто • загрузка и доступность</div>
      </button>
    </div>

    <div class="grid grid-4" style="margin-bottom:18px;">
      <div class="kpi-card">
        <div class="kpi-label">Автомобилей на линии</div>
        <div class="kpi-value num">2 / 4</div>
        <div class="kpi-foot">1 свободен • 1 на ремонте</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">В резерве SAFE (к получению)</div>
        <div class="kpi-value num">862 000 ₸</div>
        <div class="kpi-foot">Рейс GRZ-2026-0842 (Алматы → Урумчи)</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Выплачено за декабрь</div>
        <div class="kpi-value num">1 940 000 ₸</div>
        <div class="kpi-foot">Без задержек по SAFE</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Обратные загрузки по маршруту</div>
        <div class="kpi-value num">${backhaulCount}</div>
        <div class="kpi-foot">Снижение порожнего пробега</div>
      </div>
    </div>

    <div class="grid grid-2">
      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Автоподбор грузов под ваши свободные авто</div>
            <div class="card-sub">Сопоставлено по маршруту, кузову и датам</div>
          </div>
          <button class="btn btn-ghost btn-sm" data-goto="find-cargo">Вся биржа →</button>
        </div>
        <div class="listing-stack">
          ${state.cargos.slice(0, 3).map(c => `
            <div class="card" style="padding:13px;">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;">
                <span class="route-headline" style="font-size:14px;">${c.routeFrom} <span class="route-arrow">→</span> ${c.routeTo}</span>
                <span class="num" style="font-weight:800;font-size:15px;">${fmtKzt(c.price)}</span>
              </div>
              <div class="listing-meta">
                <span>${c.cargoName}</span>
                <span>${c.weight} т • ${c.bodyType} • ${c.dateLoad}</span>
              </div>
              <div style="display:flex;justify-content:space-between;align-items:center;margin-top:9px;gap:8px;flex-wrap:wrap;">
                <div style="display:flex;gap:6px;">
                  <span class="badge badge-indigo">✦ Совпадение ${c.matchScore}%</span>
                  ${c.isBackhaul ? '<span class="badge badge-success">↩ Обратка</span>' : ''}
                  <span class="badge ${c.paymentModel === 'SAFE' ? 'badge-success' : 'badge-neutral'}">${c.paymentModel}</span>
                </div>
                <button class="btn btn-primary btn-sm" data-bid-cargo="${c.id}">Предложить ставку</button>
              </div>
            </div>
          `).join('')}
        </div>
      </div>

      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Активные рейсы компании</div>
            <div class="card-sub">Управляйте статусами, документами и чатом</div>
          </div>
          <button class="btn btn-ghost btn-sm" data-goto="shipments">Все рейсы →</button>
        </div>
        <div class="listing-stack">
          ${state.shipments.map(s => `
            <div class="card" style="padding:13px;cursor:pointer;" data-open-shipment="${s.id}">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;">
                <span class="route-headline" style="font-size:14px;">${s.routeFrom} <span class="route-arrow">→</span> ${s.routeTo}</span>
                <span class="badge ${s.stageIndex === 13 ? 'badge-success' : 'badge-primary'}">${SHIPMENT_STAGES[s.stageIndex].label}</span>
              </div>
              <div class="listing-meta">
                <span>🚛 ${s.vehicle.tractor}</span>
                <span>👤 ${s.driver.name}</span>
              </div>
              <div style="display:flex;justify-content:space-between;align-items:center;margin-top:8px;">
                <span style="font-size:12px;color:#047857;font-weight:700;">К выплате: ${fmtKzt(s.finance.carrierPayout)}</span>
                <span style="font-size:12px;color:#2563eb;font-weight:600;">Открыть карточку →</span>
              </div>
            </div>
          `).join('')}
        </div>
      </div>
    </div>
  `;
}

function viewFindCargo() {
  const f = state.cargoFilters;
  const filtered = state.cargos.filter(c => {
    const q = f.search.toLowerCase();
    const matchQ = !q || c.routeFrom.toLowerCase().includes(q) || c.routeTo.toLowerCase().includes(q) || c.cargoName.toLowerCase().includes(q);
    const matchCorr = f.corridor === 'ALL' || c.corridor === f.corridor;
    const matchBody = f.body === 'ALL' || c.bodyType === f.body;
    const matchSafe = !f.safeOnly || c.paymentModel === 'SAFE';
    const matchBack = !f.backhaulOnly || c.isBackhaul;
    return matchQ && matchCorr && matchBody && matchSafe && matchBack;
  });

  return `
    <div class="filter-bar">
      <input class="input" style="flex:1;min-width:210px;" id="cargoSearchInput" value="${f.search}" placeholder="Город загрузки, выгрузки или груз..." />
      <select class="select" id="cargoCorridorFilter">
        <option value="ALL">Все направления</option>
        <option value="KZ" ${f.corridor === 'KZ' ? 'selected' : ''}>По Казахстану</option>
        <option value="KZ-RU" ${f.corridor === 'KZ-RU' ? 'selected' : ''}>Казахстан → Россия</option>
        <option value="RU-KZ" ${f.corridor === 'RU-KZ' ? 'selected' : ''}>Россия → Казахстан</option>
        <option value="KZ-CN" ${f.corridor === 'KZ-CN' ? 'selected' : ''}>Казахстан → Китай</option>
        <option value="KZ-UZ" ${f.corridor === 'KZ-UZ' ? 'selected' : ''}>Казахстан → Узбекистан</option>
      </select>
      <select class="select" id="cargoBodyFilter">
        <option value="ALL">Любой кузов</option>
        ${['Тент', 'Рефрижератор', 'Изотерм', 'Бортовой'].map(b => `<option value="${b}" ${f.body === b ? 'selected' : ''}>${b}</option>`).join('')}
      </select>
      <label style="display:inline-flex;align-items:center;gap:6px;font-size:12.5px;font-weight:600;cursor:pointer;">
        <input type="checkbox" id="cargoSafeFilter" ${f.safeOnly ? 'checked' : ''} /> Только SAFE
      </label>
      <label style="display:inline-flex;align-items:center;gap:6px;font-size:12.5px;font-weight:600;cursor:pointer;color:#047857;">
        <input type="checkbox" id="cargoBackhaulFilter" ${f.backhaulOnly ? 'checked' : ''} /> ↩ Обратные загрузки
      </label>
    </div>

    <div class="listing-stack">
      ${filtered.map(c => `
        <div class="listing-card">
          <div>
            <div class="route-headline">
              <span>${c.routeFrom}</span>
              <span class="route-arrow">→</span>
              <span>${c.routeTo}</span>
              <span class="badge badge-neutral">${c.corridor}</span>
              ${c.isBackhaul ? '<span class="badge badge-success">↩ Обратная загрузка</span>' : ''}
            </div>
            <div class="listing-meta">
              <span><strong>${c.cargoName}</strong></span>
              <span>${c.weight} т • ${c.volume} м³ • ${c.bodyType} ${c.tempMode ? `(${c.tempMode})` : ''}</span>
              <span>Загрузка: <strong class="num">${c.dateLoad}</strong></span>
            </div>
            <div style="font-size:12px;color:#475569;margin-top:6px;">${c.notes}</div>
            <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:8px;">
              <span class="badge badge-indigo">✦ Совпадение ${c.matchScore}%</span>
              <span class="badge ${c.paymentModel === 'SAFE' ? 'badge-success' : 'badge-neutral'}">${c.paymentModel === 'SAFE' ? '🛡 Безопасная сделка SAFE' : '🤝 Прямой расчёт FREE'}</span>
              ${c.insuranceRequested ? '<span class="badge badge-primary">Страхование груза</span>' : ''}
            </div>
          </div>

          <div>
            <div style="font-weight:700;font-size:13.5px;">${c.shipperName}</div>
            <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:5px;">
              <span class="badge badge-neutral">${c.shipperRole}</span>
              <span class="badge badge-success">✓ Проверен</span>
              <span class="badge badge-warning">★ ${c.shipperRating}</span>
            </div>
            <div style="font-size:11.5px;color:#64748b;margin-top:6px;">БИН ${c.shipperBin} • Ставок в торгах: <strong>${c.bids?.length || c.bidsCount}</strong></div>
          </div>

          <div class="price-col">
            <div class="price-big num">${fmtKzt(c.price)}</div>
            <div class="price-sub">AI-ориентир: ${c.aiEstimate}</div>
            <button class="btn btn-primary" data-bid-cargo="${c.id}">Предложить ставку</button>
          </div>
        </div>
      `).join('') || '<div class="card">По выбранным фильтрам грузов нет.</div>'}
    </div>
  `;
}

function viewPostTruck() {
  return `
    <div class="card" style="max-width:760px;">
      <div class="card-header">
        <div>
          <div class="card-title">Разместить свободный автомобиль</div>
          <div class="card-sub">Все данные тягача, прицепа и водителя подставляются из проверенного профиля</div>
        </div>
        <span class="badge badge-success">Автоподстановка</span>
      </div>
      <form id="postTruckForm" class="form-grid">
        <div class="form-group full">
          <label class="form-label">Выберите автомобиль из автопарка *</label>
          <select class="select" name="fleetId">
            ${state.fleet.map(v => `<option value="${v.id}">${v.model} (${v.plate}) — ${v.bodyType} ${v.capacity} • Водитель: ${v.driver}</option>`).join('')}
          </select>
        </div>
        <div class="form-group">
          <label class="form-label">Город нахождения *</label>
          <input class="input" name="location" required value="Алматы" />
        </div>
        <div class="form-group">
          <label class="form-label">Желаемое направление *</label>
          <input class="input" name="desiredDirection" required value="Астана / Новосибирск / Китай" />
        </div>
        <div class="form-group">
          <label class="form-label">Дата освобождения *</label>
          <input class="input" type="date" name="freeDate" required value="2026-12-11" />
        </div>
        <div class="form-group" style="justify-content:center;">
          <label style="display:flex;align-items:center;gap:8px;font-weight:600;cursor:pointer;margin-top:16px;">
            <input type="checkbox" name="backhaulReady" checked /> Рассматриваю обратные загрузки по маршруту
          </label>
        </div>
        <div class="form-group full" style="margin-top:8px;">
          <button type="submit" class="btn btn-emerald btn-lg">Опубликовать свободный транспорт</button>
        </div>
      </form>
    </div>
  `;
}

function viewFleet() {
  const days = ['09 дек', '10 дек', '11 дек', '12 дек', '13 дек', '14 дек', '15 дек'];
  const calClass = (val) => {
    if (val === 'Свободен') return 'cal-free';
    if (val === 'В пути' || val === 'Назначен') return 'cal-transit';
    if (val === 'Граница') return 'cal-border';
    if (val === 'Ремонт') return 'cal-repair';
    return 'cal-load';
  };

  return `
    <div class="card" style="margin-bottom:16px;">
      <div class="card-header">
        <div>
          <div class="card-title">Календарь доступности автопарка</div>
          <div class="card-sub">Заказчики видят реальную доступность каждой машины по датам (Раздел 13)</div>
        </div>
        <button class="btn btn-primary btn-sm" data-goto="post-truck">+ Разместить свободную машину</button>
      </div>
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Автомобиль / Прицеп</th>
              ${days.map(d => `<th style="text-align:center;">${d}</th>`).join('')}
            </tr>
          </thead>
          <tbody>
            ${state.fleet.map(v => `
              <tr>
                <td>
                  <div style="font-weight:700;">${v.model} <span class="num" style="color:#64748b;font-weight:500;">${v.plate}</span></div>
                  <div style="font-size:11.5px;color:#64748b;">${v.bodyType} • ${v.capacity} • ${v.driver}</div>
                </td>
                ${v.calendar.map(c => `<td><span class="cal-chip ${calClass(c)}">${c}</span></td>`).join('')}
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>
    </div>

    <div class="grid grid-2">
      ${state.fleet.map(v => `
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px;">
            <div>
              <div style="font-weight:750;font-size:15px;">${v.model} <span class="badge badge-neutral num">${v.plate}</span></div>
              <div style="font-size:12.5px;color:#64748b;margin-top:3px;">${v.trailer}</div>
            </div>
            <select class="select" style="font-size:12px;padding:5px 8px;" data-fleet-status="${v.id}">
              ${['Свободен', 'Назначен на рейс', 'В пути', 'Ожидает загрузку', 'Ожидает выгрузку', 'На ремонте', 'Временно недоступен'].map(st => `<option ${v.statusLabel === st ? 'selected' : ''}>${st}</option>`).join('')}
            </select>
          </div>
          <div class="kv-list" style="margin-top:12px;">
            <div class="kv-row"><span class="kv-key">Водитель</span><span class="kv-val">${v.driver}</span></div>
            <div class="kv-row"><span class="kv-key">Локация</span><span class="kv-val">${v.currentLocation}</span></div>
            <div class="kv-row">
              <span class="kv-key">Документы ТС</span>
              <span class="kv-val">
                <span class="badge ${v.docsStatus === 'verified' ? 'badge-success' : 'badge-warning'}">${v.docExpiry}</span>
              </span>
            </div>
          </div>
        </div>
      `).join('')}
    </div>
  `;
}

function viewDrivers() {
  return `
    <div class="grid grid-3">
      ${state.drivers.map(d => {
        const st = VERIFICATION_STATUSES[d.status];
        return `
          <div class="card">
            <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:8px;">
              <div>
                <div style="font-weight:750;font-size:15px;">${d.name}</div>
                <div style="font-size:12px;color:#64748b;" class="num">ИИН ${d.iin} • ${d.phone}</div>
              </div>
              <span class="badge badge-${st.tone}">${st.label}</span>
            </div>
            ${d.warning ? `<div class="alert alert-warning" style="margin:10px 0 0;padding:8px 10px;font-size:11.5px;">⚠ ${d.warning}</div>` : ''}
            <div class="kv-list" style="margin-top:12px;">
              <div class="kv-row"><span class="kv-key">ВУ / Категории</span><span class="kv-val num">${d.licenseNo} (${d.categories})</span></div>
              <div class="kv-row"><span class="kv-key">Срок действия ВУ</span><span class="kv-val num">${d.licenseExpiry}</span></div>
              <div class="kv-row"><span class="kv-key">Загранпаспорт</span><span class="kv-val num">${d.passportExpiry}</span></div>
              <div class="kv-row"><span class="kv-key">Закреплённое авто</span><span class="kv-val">${d.assignedTruck}</span></div>
              <div class="kv-row"><span class="kv-key">Рейтинг</span><span class="kv-val num" style="color:#d97706;">★ ${d.rating}</span></div>
            </div>
            <div style="margin-top:12px;display:flex;gap:8px;">
              ${d.status === 'update_required'
                ? `<button class="btn btn-primary btn-sm" style="flex:1;" data-renew-driver="${d.id}">Загрузить новое ВУ (демо)</button>`
                : `<button class="btn btn-outline btn-sm" style="flex:1;" data-goto="cargoruqsat">Выбрать для CarGoRuqsat</button>`}
            </div>
          </div>
        `;
      }).join('')}
    </div>
  `;
}

function viewCarGoRuqsat() {
  return `
    <div class="alert alert-info">
      <div>
        <strong>Важное уточнение (Раздел 7 ТЗ):</strong> <strong>CarGoRuqsat</strong> — это казахстанская система электронной очереди на выезд из РК. Она не заменяет требования китайской стороны и таможенное оформление КНР. «Груз.ком» <strong>не хранит пароли и закрытые ключи ЭЦП</strong> пользователей и работает через официальный API либо переход с предварительно подготовленными данными.
      </div>
    </div>

    <div class="grid grid-2" style="align-items:start;">
      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Предварительное формирование заявки CarGoRuqsat</div>
            <div class="card-sub">Без ручного ввода — все проверенные реквизиты подтягиваются из профиля</div>
          </div>
          <span class="badge badge-indigo">Единый профиль</span>
        </div>

        <form id="crqForm" class="form-grid">
          <div class="form-group full">
            <label class="form-label">Привязать к перевозке</label>
            <select class="select" name="shipmentId">
              ${state.shipments.map(s => `<option value="${s.id}">${s.id} — ${s.routeFrom} → ${s.routeTo}</option>`).join('')}
            </select>
          </div>
          <div class="form-group full">
            <label class="form-label">Водитель из профиля</label>
            <select class="select" name="driverId" id="crqDriverSel">
              ${state.drivers.map(d => `<option value="${d.id}">${d.name} (ВУ до ${d.licenseExpiry}) ${d.status === 'update_required' ? '⚠ Требуется обновление' : '✓'}</option>`).join('')}
            </select>
          </div>
          <div class="form-group full">
            <label class="form-label">Тягач и полуприцеп</label>
            <select class="select" name="fleetId" id="crqFleetSel">
              ${state.fleet.map(v => `<option value="${v.id}">${v.model} (${v.plate}) + ${v.trailer}</option>`).join('')}
            </select>
          </div>
          <div class="form-group">
            <label class="form-label">Пункт пропуска (выход из РК)</label>
            <select class="select" name="checkpoint">
              <option>ПП «Нур Жолы» — Хоргос</option>
              <option>ПП «Достык» — Алашанькоу</option>
              <option>ПП «Бахты» — Покиту</option>
              <option>ПП «Майкапчагай» — Зимунай</option>
            </select>
          </div>
          <div class="form-group">
            <label class="form-label">Желаемая дата и слот</label>
            <input class="input" type="datetime-local" name="slot" value="2026-12-11T10:30" />
          </div>
          <div class="form-group full" id="crqValidationBox"></div>
          <div class="form-group full">
            <button type="submit" class="btn btn-primary btn-lg" id="crqSubmitBtn">Сформировать пакет и прикрепить талон к рейсу</button>
          </div>
        </form>
      </div>

      <div class="card">
        <div class="card-header">
          <div class="card-title">Активные талоны электронной очереди</div>
          <span class="badge badge-success">Автопривязка к карточке</span>
        </div>
        ${state.shipments.filter(s => s.border.ticketNo && s.border.ticketNo !== '—').map(s => `
          <div class="card" style="padding:14px;margin-bottom:10px;background:#f8fafc;">
            <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;">
              <strong>${s.border.checkpoint}</strong>
              <span class="badge badge-success">${s.border.status}</span>
            </div>
            <div class="kv-list" style="margin-top:10px;">
              <div class="kv-row"><span class="kv-key">Номер талона</span><span class="kv-val num">${s.border.ticketNo}</span></div>
              <div class="kv-row"><span class="kv-key">Слот прохождения</span><span class="kv-val num">${s.border.slotTime}</span></div>
              <div class="kv-row"><span class="kv-key">Рейс / Транспорт</span><span class="kv-val">${s.id} • ${s.vehicle.tractor}</span></div>
              <div class="kv-row"><span class="kv-key">Водитель</span><span class="kv-val">${s.driver.name}</span></div>
            </div>
            <button class="btn btn-outline btn-sm" style="margin-top:10px;" data-open-shipment="${s.id}">Открыть в карточке перевозки →</button>
          </div>
        `).join('')}
      </div>
    </div>
  `;
}

function viewPayments() {
  return `
    <div class="grid grid-3" style="margin-bottom:16px;">
      <div class="kpi-card">
        <div class="kpi-label">Зарезервировано в SAFE</div>
        <div class="kpi-value num" style="color:#047857;">862 000 ₸</div>
        <div class="kpi-foot">Ожидает подтверждения доставки по GRZ-2026-0842</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Ожидает резервирования</div>
        <div class="kpi-value num">921 000 ₸</div>
        <div class="kpi-foot">Рейс GRZ-2026-0839 (после подписания ЭЦП)</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Успешно выплачено (декабрь)</div>
        <div class="kpi-value num">1 940 000 ₸</div>
        <div class="kpi-foot">100% в срок, 0 споров</div>
      </div>
    </div>

    <div class="card">
      <div class="card-header">
        <div>
          <div class="card-title">Реестр расчётов по перевозкам</div>
          <div class="card-sub">Прозрачные комиссии платформы и защита сделок через банк-партнёр (Раздел 12)</div>
        </div>
      </div>
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Рейс / Маршрут</th>
              <th>Заказчик</th>
              <th>Модель</th>
              <th>Сумма</th>
              <th>Комиссия</th>
              <th>К выплате</th>
              <th>Статус расчёта</th>
            </tr>
          </thead>
          <tbody>
            ${state.shipments.map(s => `
              <tr style="cursor:pointer;" data-open-shipment="${s.id}">
                <td><strong>${s.id}</strong><div style="font-size:12px;color:#64748b;">${s.routeFrom} → ${s.routeTo}</div></td>
                <td>${s.shipper.name}</td>
                <td><span class="badge badge-success">🛡 ${s.finance.model}</span></td>
                <td class="num">${fmtKzt(s.finance.total)}</td>
                <td class="num">${fmtKzt(s.finance.commission)}</td>
                <td class="num" style="font-weight:700;color:#047857;">${fmtKzt(s.finance.carrierPayout)}</td>
                <td><span class="badge ${s.stageIndex === 13 ? 'badge-success' : 'badge-primary'}">${s.finance.escrowStatus}</span></td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>
    </div>
  `;
}

// =========================================================================
// SHARED VIEWS: SHIPMENTS, UNIFIED CARD (SEC 20), ARCHIVE (SEC 6), SERVICES
// =========================================================================

function viewShipments() {
  return `
    <div class="listing-stack">
      ${state.shipments.map(s => `
        <div class="listing-card" style="cursor:pointer;" data-open-shipment="${s.id}">
          <div>
            <div class="route-headline">
              <span class="badge badge-neutral num">${s.id}</span>
              <span>${s.routeFrom}</span>
              <span class="route-arrow">→</span>
              <span>${s.routeTo}</span>
            </div>
            <div class="listing-meta">
              <span>${s.cargo.name} (${s.cargo.weight}, ${s.cargo.bodyType})</span>
              <span>Загрузка: ${s.dateLoad} • ETA: ${s.dateEta}</span>
            </div>
            <div style="margin-top:9px;display:flex;gap:6px;flex-wrap:wrap;">
              <span class="badge ${s.stageIndex === 13 ? 'badge-success' : 'badge-primary'}">${SHIPMENT_STAGES[s.stageIndex].label}</span>
              <span class="badge badge-success">🛡 ${s.finance.model}</span>
              ${s.driver.gpsActive ? '<span class="badge badge-indigo">📡 GPS онлайн</span>' : ''}
              <span class="badge badge-neutral">📄 Документов: ${s.documents.length}</span>
            </div>
          </div>

          <div>
            <div style="font-size:12.5px;"><strong>Заказчик:</strong> ${s.shipper.name}</div>
            <div style="font-size:12.5px;margin-top:3px;"><strong>Перевозчик:</strong> ${s.carrier.name}</div>
            <div style="font-size:12px;color:#64748b;margin-top:3px;">Водитель: ${s.driver.name} • ${s.vehicle.tractor}</div>
          </div>

          <div class="price-col">
            <div class="price-big num">${fmtKzt(s.finance.total)}</div>
            <div class="price-sub">${s.finance.escrowStatus}</div>
            <button class="btn btn-primary btn-sm">Единая карточка →</button>
          </div>
        </div>
      `).join('')}
    </div>
  `;
}

function viewShipmentDetail() {
  const s = state.shipments.find(x => x.id === state.selectedShipmentId) || state.shipments[0];
  const currentStage = SHIPMENT_STAGES[s.stageIndex];
  const nextStage = SHIPMENT_STAGES[s.stageIndex + 1];

  return `
    <div style="margin-bottom:12px;display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:10px;">
      <button class="btn btn-outline btn-sm" data-goto="shipments">← Назад к списку перевозок</button>
      <div style="display:flex;gap:8px;flex-wrap:wrap;">
        ${nextStage ? `<button class="btn btn-emerald btn-sm" id="advanceStageBtn">Перевести статус → «${nextStage.label}»</button>` : '<span class="badge badge-success">✓ Перевозка полностью завершена</span>'}
        <button class="btn btn-outline btn-sm" id="downloadZipBtn">⬇ Скачать весь пакет документов (.zip)</button>
      </div>
    </div>

    <div class="shipment-header-card">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:14px;flex-wrap:wrap;">
        <div>
          <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;">
            <span class="badge badge-neutral num" style="font-size:12px;">${s.id}</span>
            <span class="badge badge-primary">${currentStage.label}</span>
            <span class="badge badge-success">🛡 ${s.finance.model}</span>
            <span class="badge badge-neutral">${s.corridor}</span>
          </div>
          <h2 style="font-size:20px;font-weight:800;margin-top:8px;">
            ${s.routeFrom} <span style="color:#2563eb;">→</span> ${s.routeTo}
          </h2>
          <div style="font-size:12.5px;color:#64748b;margin-top:3px;">
            ${s.cargo.name} • ${s.cargo.weight} • ${s.cargo.volume} • ${s.cargo.places} • ${s.distanceKm} км
          </div>
        </div>
        <div style="text-align:right;">
          <div class="num" style="font-size:22px;font-weight:800;">${fmtKzt(s.finance.total)}</div>
          <div style="font-size:12px;color:#047857;font-weight:600;">${s.finance.escrowStatus}</div>
        </div>
      </div>

      <!-- 14-Stage Interactive Stepper (Section 10) -->
      <div style="margin-top:12px;font-size:11px;color:#64748b;">Статусы перевозки (нажмите на любой этап для демонстрации перехода):</div>
      <div class="stepper-wrap">
        ${SHIPMENT_STAGES.map((st, idx) => `
          <button class="step-pill ${idx < s.stageIndex ? 'done' : idx === s.stageIndex ? 'current' : ''}" data-set-stage="${idx}">
            ${idx < s.stageIndex ? '✓ ' : ''}${st.label}
          </button>
        `).join('')}
      </div>
    </div>

    <div class="tabs">
      <button class="tab-btn ${state.shipmentTab === 'overview' ? 'active' : ''}" data-stab="overview">Обзор, Маршрут и GPS</button>
      <button class="tab-btn ${state.shipmentTab === 'docs' ? 'active' : ''}" data-stab="docs">Документы и ЭЦП (${s.documents.length})</button>
      <button class="tab-btn ${state.shipmentTab === 'chat' ? 'active' : ''}" data-stab="chat">Чат рейса (${s.chat.length})</button>
      <button class="tab-btn ${state.shipmentTab === 'finance' ? 'active' : ''}" data-stab="finance">Расчёты SAFE и Претензии</button>
      <button class="tab-btn ${state.shipmentTab === 'audit' ? 'active' : ''}" data-stab="audit">История действий (${s.auditLog.length})</button>
    </div>

    ${renderShipmentTabContent(s)}
  `;
}

function renderShipmentTabContent(s) {
  if (state.shipmentTab === 'overview') {
    const truckX = 40 + (s.progressPct / 100) * 520;
    return `
      <div class="grid grid-2" style="margin-bottom:16px;">
        <div class="card">
          <div class="card-header">
            <div class="card-title">GPS-отслеживание и маршрут</div>
            <span class="badge ${s.driver.gpsActive ? 'badge-success' : 'badge-neutral'}">${s.driver.gpsActive ? '● Передача активна' : '○ GPS выключен водителем'}</span>
          </div>
          <div class="route-map-box">
            <svg viewBox="0 0 600 130" style="width:100%;height:auto;display:block;">
              <line x1="40" y1="65" x2="560" y2="65" stroke="#cbd5e1" stroke-width="6" stroke-linecap="round"/>
              <line x1="40" y1="65" x2="${truckX}" y2="65" stroke="#2563eb" stroke-width="6" stroke-linecap="round"/>
              <circle cx="40" cy="65" r="9" fill="#0f172a"/>
              <circle cx="350" cy="65" r="7" fill="#4f46e5"/>
              <circle cx="560" cy="65" r="9" fill="#059669"/>
              <g transform="translate(${truckX - 16}, 32)">
                <rect width="32" height="22" rx="6" fill="#2563eb"/>
                <text x="16" y="15" text-anchor="middle" fill="#fff" font-size="12">🚛</text>
              </g>
              <text x="40" y="96" font-size="11.5" font-weight="700" fill="#0f172a">${s.routeFrom}</text>
              <text x="350" y="96" text-anchor="middle" font-size="11" font-weight="600" fill="#4f46e5">${s.border.checkpoint !== 'Не требуется' ? 'Граница' : 'Транзит'}</text>
              <text x="560" y="96" text-anchor="end" font-size="11.5" font-weight="700" fill="#047857">${s.routeTo.split(' ')[0]}</text>
            </svg>
            <div style="display:flex;justify-content:space-between;align-items:center;font-size:12px;margin-top:6px;flex-wrap:wrap;gap:6px;">
              <span>📍 <strong>Последняя точка:</strong> ${s.driver.lastGps}</span>
              <span class="num" style="font-weight:700;color:#2563eb;">Пройдено ${s.progressPct}%</span>
            </div>
          </div>
          <div class="kv-list" style="margin-top:12px;">
            <div class="kv-row"><span class="kv-key">Адрес загрузки</span><span class="kv-val">${s.addressFrom}</span></div>
            <div class="kv-row"><span class="kv-key">Адрес выгрузки</span><span class="kv-val">${s.addressTo}</span></div>
            <div class="kv-row"><span class="kv-key">Запись на склад (слот)</span><span class="kv-val">${s.warehouseSlot.slot} <button class="btn btn-ghost btn-sm" id="bookSlotBtn" style="padding:2px 6px;">Изменить</button></span></div>
          </div>
        </div>

        <div class="card">
          <div class="card-header">
            <div class="card-title">Участники и транспорт</div>
            <span class="badge badge-success">Все проверены</span>
          </div>
          <div class="kv-list">
            <div class="kv-row"><span class="kv-key">Заказчик (${s.shipper.role})</span><span class="kv-val">${s.shipper.name} • БИН ${s.shipper.bin}</span></div>
            <div class="kv-row"><span class="kv-key">Перевозчик (${s.carrier.role})</span><span class="kv-val">${s.carrier.name} • БИН ${s.carrier.bin}</span></div>
            <div class="kv-row"><span class="kv-key">Водитель</span><span class="kv-val">${s.driver.name} (${s.driver.phone})</span></div>
            <div class="kv-row"><span class="kv-key">Тягач</span><span class="kv-val">${s.vehicle.tractor}</span></div>
            <div class="kv-row"><span class="kv-key">Прицеп / Полуприцеп</span><span class="kv-val">${s.vehicle.trailer}</span></div>
            <div class="kv-row"><span class="kv-key">Граница / CarGoRuqsat</span><span class="kv-val">${s.border.checkpoint} • ${s.border.ticketNo}</span></div>
            <div class="kv-row"><span class="kv-key">Таможенный брокер</span><span class="kv-val">${s.border.broker}</span></div>
            <div class="kv-row"><span class="kv-key">Страхование груза</span><span class="kv-val">${s.insurance.provider} (${s.insurance.policyNo}) — ${s.insurance.status}</span></div>
          </div>
        </div>
      </div>
    `;
  }

  if (state.shipmentTab === 'docs') {
    return `
      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Комплект документов по перевозке (хранение ≥ 5 лет)</div>
            <div class="card-sub">Защита от незаметной подмены, OCR-индексация и AI-сверка реквизитов</div>
          </div>
          <button class="btn btn-outline btn-sm" id="uploadDocDemoBtn">+ Загрузить скан / фото CMR</button>
        </div>
        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Категория</th>
                <th>Документ</th>
                <th>Формат</th>
                <th>AI-проверка</th>
                <th>Подпись / Статус</th>
                <th>Хранение</th>
                <th>Действие</th>
              </tr>
            </thead>
            <tbody>
              ${s.documents.map(doc => `
                <tr>
                  <td><span class="badge badge-neutral">${doc.category}</span></td>
                  <td><strong>${doc.name}</strong><div style="font-size:11.5px;color:#64748b;">${doc.date}</div></td>
                  <td>${doc.format}</td>
                  <td>
                    ${doc.aiCheck === 'ok'
                      ? '<span class="badge badge-success">✦ Реквизиты совпали</span>'
                      : doc.aiCheck === 'warning'
                        ? '<span class="badge badge-warning">✦ Проверьте вес в СНТ</span>'
                        : '<span class="badge badge-neutral">Ожидает файла</span>'}
                  </td>
                  <td>${doc.signed ? '<span class="badge badge-success">✓ Подписан ЭЦП</span>' : '<span class="badge badge-warning">Требует подписи</span>'}</td>
                  <td class="num" style="font-size:12px;color:#64748b;">${doc.retention}</td>
                  <td>
                    ${!doc.signed
                      ? `<button class="btn btn-primary btn-sm" data-sign-doc="${doc.id}">Подписать ЭЦП</button>`
                      : `<button class="btn btn-outline btn-sm" data-dl-doc="${doc.name}">Скачать</button>`}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>
    `;
  }

  if (state.shipmentTab === 'chat') {
    return `
      <div class="card">
        <div class="card-header">
          <div>
            <div class="card-title">Единый чат по перевозке ${s.id}</div>
            <div class="card-sub">Участники: Заказчик, Перевозчик, Водитель, Брокер, Поддержка • Переписка сохраняется в архиве</div>
          </div>
          <div style="display:flex;gap:6px;">
            <button class="btn btn-outline btn-sm" id="chatAttachCmrBtn">📎 Фото CMR</button>
            <button class="btn btn-outline btn-sm" id="chatAttachGpsBtn">📍 Точка GPS</button>
          </div>
        </div>
        <div class="chat-box" id="shipmentChatBox">
          ${s.chat.map(m => {
            const isMine = (state.role === 'shipper' && m.role === 'Заказчик') || (state.role === 'carrier' && m.role === 'Перевозчик');
            return `
              <div class="chat-msg ${isMine ? 'mine' : ''}">
                <div class="chat-meta">
                  <span><span class="chat-sender">${m.sender}</span> • <span class="chat-role">${m.role}</span></span>
                  <span class="chat-time">${m.time}</span>
                </div>
                <div>${m.text}</div>
              </div>
            `;
          }).join('')}
        </div>
        <form class="chat-input-row" id="shipmentChatForm">
          <input class="input" style="flex:1;" id="shipmentChatInput" placeholder="Напишите сообщение участникам рейса..." required />
          <button type="submit" class="btn btn-primary">Отправить</button>
        </form>
      </div>
    `;
  }

  if (state.shipmentTab === 'finance') {
    return `
      <div class="grid grid-2">
        <div class="card">
          <div class="card-header">
            <div class="card-title">Безопасная сделка (${s.finance.model})</div>
            <span class="badge badge-success">${s.finance.escrowStatus}</span>
          </div>
          <div class="safe-box" style="margin-bottom:14px;">
            <div class="kv-list">
              <div class="kv-row"><span class="kv-key">Согласованная стоимость</span><span class="kv-val num">${fmtKzt(s.finance.total)}</span></div>
              <div class="kv-row"><span class="kv-key">Комиссия платформы «Груз.ком»</span><span class="kv-val num">${fmtKzt(s.finance.commission)}</span></div>
              <div class="kv-row"><span class="kv-key">Сумма перевозчику</span><span class="kv-val num" style="color:#047857;font-size:15px;">${fmtKzt(s.finance.carrierPayout)}</span></div>
              <div class="kv-row"><span class="kv-key">Условия предоплаты</span><span class="kv-val">${s.finance.prepayment}</span></div>
            </div>
          </div>
          <div style="display:flex;gap:8px;flex-wrap:wrap;">
            ${s.stageIndex < 13
              ? `<button class="btn btn-emerald" id="confirmPayoutBtn">Подтвердить доставку и провести выплату</button>`
              : `<span class="badge badge-success">✓ Расчёт полностью завершён</span>`}
            <button class="btn btn-outline" id="openDisputeBtn">Открыть претензию / спор</button>
          </div>
        </div>

        <div class="card">
          <div class="card-title" style="margin-bottom:10px;">Правовая защита и условия SAFE</div>
          <div style="font-size:13px;color:#475569;display:flex;flex-direction:column;gap:8px;">
            <p>• Денежные средства резервируются через подключённого лицензированного платёжного партнёра / банк (не на обычном расчётном счёте платформы).</p>
            <p>• Выплата перевозчику производится после подтверждения доставки и загрузки комплекта закрывающих документов (CMR/ТТН).</p>
            <p>• При возникновении претензии по срокам или сохранности груза средства замораживаются до завершения регламентного рассмотрения спора, а удаление документов из архива блокируется.</p>
          </div>
        </div>
      </div>
    `;
  }

  return `
    <div class="card">
      <div class="card-header">
        <div class="card-title">Неизменяемый журнал действий (Audit Log)</div>
        <span class="badge badge-neutral">Юридическая фиксация событий</span>
      </div>
      <div class="table-wrap">
        <table>
          <thead><tr><th>Дата и время</th><th>Инициатор</th><th>Событие</th></tr></thead>
          <tbody>
            ${s.auditLog.map(ev => `
              <tr>
                <td class="num" style="white-space:nowrap;color:#64748b;">${ev.time}</td>
                <td><strong>${ev.actor}</strong></td>
                <td>${ev.event}</td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>
    </div>
  `;
}

function viewDocumentsArchive() {
  const allDocs = state.shipments.flatMap(s =>
    s.documents.map(doc => ({
      ...doc,
      shipmentId: s.id,
      route: `${s.routeFrom} → ${s.routeTo}`,
      shipper: s.shipper.name,
      bin: s.shipper.bin,
      carrier: s.carrier.name
    }))
  );

  const cats = ['Все', 'Договорные', 'Транспортные', 'Налоговые', 'Таможенные', 'Пограничные', 'Страховые'];
  const q = state.docSearch.toLowerCase();
  const filtered = allDocs.filter(d => {
    const matchCat = state.docFilterCat === 'Все' || d.category === state.docFilterCat;
    const matchQ = !q || d.name.toLowerCase().includes(q) || d.shipmentId.toLowerCase().includes(q) || d.bin.includes(q) || d.route.toLowerCase().includes(q) || d.shipper.toLowerCase().includes(q);
    return matchCat && matchQ;
  });

  return `
    <div class="alert alert-info">
      <div>
        <strong>5-летний защищённый электронный архив:</strong> все электронные оригиналы с ЭЦП, сканы с OCR-индексацией и журнал доступа хранятся не менее 5 лет с блокировкой удаления при проверках и спорах.
      </div>
    </div>

    <div class="filter-bar">
      <input class="input" style="flex:1;min-width:240px;" id="docSearchInput" value="${state.docSearch}" placeholder="Поиск по БИН, названию компании, № договора, № CMR, № рейса или маршруту..." />
      <div style="display:flex;gap:5px;flex-wrap:wrap;">
        ${cats.map(c => `<button class="btn btn-sm ${state.docFilterCat === c ? 'btn-primary' : 'btn-outline'}" data-doc-cat="${c}">${c}</button>`).join('')}
      </div>
    </div>

    <div class="card">
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Документ</th>
              <th>Категория</th>
              <th>Рейс и маршрут</th>
              <th>Контрагент / БИН</th>
              <th>ЭЦП / Статус</th>
              <th>Хранение</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            ${filtered.map(d => `
              <tr>
                <td><strong>${d.name}</strong><div style="font-size:11.5px;color:#64748b;">${d.format} • ${d.date}</div></td>
                <td><span class="badge badge-neutral">${d.category}</span></td>
                <td><button class="btn btn-ghost btn-sm" style="padding:2px 6px;" data-open-shipment="${d.shipmentId}">${d.shipmentId}</button><div style="font-size:11.5px;color:#64748b;">${d.route}</div></td>
                <td>${d.shipper}<div class="num" style="font-size:11.5px;color:#64748b;">БИН ${d.bin}</div></td>
                <td>${d.signed ? '<span class="badge badge-success">✓ ЭЦП проверена</span>' : '<span class="badge badge-warning">Черновик</span>'}</td>
                <td class="num" style="font-size:12px;color:#64748b;">${d.retention}</td>
                <td><button class="btn btn-outline btn-sm" data-dl-doc="${d.name}">⬇ Скачать</button></td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>
    </div>
  `;
}

function viewServices() {
  return `
    <div class="tabs">
      <button class="tab-btn ${state.servicesTab === 'brokers' ? 'active' : ''}" data-srv-tab="brokers">Каталог таможенных брокеров</button>
      <button class="tab-btn ${state.servicesTab === 'permits' ? 'active' : ''}" data-srv-tab="permits">Разрешения и Дозволы</button>
      <button class="tab-btn ${state.servicesTab === 'insurance' ? 'active' : ''}" data-srv-tab="insurance">Страхование грузов</button>
    </div>

    ${state.servicesTab === 'brokers' ? `
      <div class="grid grid-3">
        ${CUSTOMS_BROKERS.map(b => `
          <div class="card">
            <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:8px;">
              <div style="font-weight:750;font-size:15px;">${b.name}</div>
              <span class="badge badge-success">✓ Проверен</span>
            </div>
            <div style="font-size:11.5px;color:#64748b;margin-top:3px;" class="num">БИН ${b.bin} • ★ ${b.rating} (${b.reviews} отзывов)</div>
            <div class="kv-list" style="margin-top:12px;">
              <div class="kv-row"><span class="kv-key">География</span><span class="kv-val">${b.geography}</span></div>
              <div class="kv-row"><span class="kv-key">Опыт</span><span class="kv-val">${b.experience}</span></div>
              <div class="kv-row"><span class="kv-key">Стоимость</span><span class="kv-val num">${b.priceFrom}</span></div>
            </div>
            <div style="font-size:12px;color:#475569;margin-top:10px;">${b.specialization}</div>
            <div style="font-size:11px;color:#64748b;margin-top:6px;">${b.license}</div>
            <button class="btn btn-primary btn-sm" style="width:100%;margin-top:12px;" data-request-broker="${b.name}">Отправить запрос из рейса</button>
          </div>
        `).join('')}
      </div>
    ` : state.servicesTab === 'permits' ? `
      <div class="card">
        <div class="card-title" style="margin-bottom:10px;">Проверка необходимых разрешений и дозволов по маршруту</div>
        <div class="grid grid-2">
          <div class="card" style="background:#f8fafc;">
            <strong>Казахстан ↔ Китай (Хоргос / Достык)</strong>
            <ul style="margin:8px 0 0 18px;font-size:12.5px;color:#334155;display:flex;flex-direction:column;gap:5px;">
              <li>Бронь электронной очереди <strong>CarGoRuqsat</strong> (выезд из РК)</li>
              <li>Китайский иностранный бланк разрешения (<strong>дозвол категории C</strong>)</li>
              <li>Экспортная/транзитная ДТ, CMR, инвойс, упаковочный лист</li>
              <li>Отдельное соблюдение таможенных и визовых правил КНР</li>
            </ul>
          </div>
          <div class="card" style="background:#f8fafc;">
            <strong>Казахстан ↔ Россия (ЕАЭС)</strong>
            <ul style="margin:8px 0 0 18px;font-size:12.5px;color:#334155;display:flex;flex-direction:column;gap:5px;">
              <li>Сопроводительная накладная на товары (<strong>СНТ</strong>)</li>
              <li>Международная накладная <strong>CMR</strong> и договор-заявка</li>
              <li>Для опасных грузов — свидетельство ДОПОГ (ADR)</li>
              <li>Для негабарита — спецразрешение на тяжеловесный/крупногабаритный проезд</li>
            </ul>
          </div>
        </div>
      </div>
    ` : `
      <div class="card" style="max-width:680px;">
        <div class="card-title">Предварительный расчёт страхования груза</div>
        <div class="card-sub" style="margin-bottom:14px;">Заявка передаётся страховым партнёрам напрямую из «Груз.ком»</div>
        <div class="form-grid">
          <div class="form-group">
            <label class="form-label">Объявленная стоимость груза (₸)</label>
            <input class="input num" type="number" id="insValueInput" value="20000000" step="1000000" />
          </div>
          <div class="form-group">
            <label class="form-label">Покрытие</label>
            <select class="select" id="insTypeSelect">
              <option value="0.0015">С ответственностью за все риски (0.15%)</option>
              <option value="0.0010">Частная авария и ДТП (0.10%)</option>
            </select>
          </div>
        </div>
        <div class="safe-box" style="margin-top:14px;">
          <div class="kv-row"><span class="kv-key">Ориентировочная премия</span><span class="kv-val num" id="insPremiumOut" style="font-size:16px;color:#047857;">30 000 ₸</span></div>
        </div>
        <div class="alert alert-warning" style="margin-top:12px;margin-bottom:12px;">
          Отправка заявки не означает автоматического начала страхования. Полис начинает действовать только после согласования страховщиком, оплаты и выпуска документа.
        </div>
        <button class="btn btn-primary" id="submitInsDemoBtn">Отправить заявку страховщику</button>
      </div>
    `}
  `;
}

function viewVerification() {
  const p = ROLES[state.role];
  return `
    <div class="alert alert-info">
      <div>
        <strong>Правовой статус проверки (Раздел 3.4):</strong> отметка «Проверен» означает прохождение внутренней проверки регистрационных и транспортных документов на платформе «Груз.ком» и <strong>не является государственной аккредитацией или гарантией исполнения обязательств</strong>.
      </div>
    </div>

    <div class="grid grid-2">
      <div class="card">
        <div class="card-header">
          <div class="card-title">Реквизиты и верификация компании</div>
          <span class="badge badge-success">✓ Проверен</span>
        </div>
        <div class="kv-list">
          <div class="kv-row"><span class="kv-key">Наименование</span><span class="kv-val">${p.company}</span></div>
          <div class="kv-row"><span class="kv-key">БИН</span><span class="kv-val num">${p.bin}</span></div>
          <div class="kv-row"><span class="kv-key">Роль на платформе</span><span class="kv-val">${p.badge}</span></div>
          <div class="kv-row"><span class="kv-key">Уполномоченный представитель</span><span class="kv-val">${p.contact}</span></div>
          <div class="kv-row"><span class="kv-key">Телефон / Email</span><span class="kv-val">${p.phone} • ${p.email}</span></div>
          <div class="kv-row"><span class="kv-key">Банковские реквизиты (ИИК)</span><span class="kv-val num">KZ84 6017 1310 0004 9128 (Halyk Bank)</span></div>
        </div>
      </div>

      <div class="card">
        <div class="card-header">
          <div class="card-title">Статусы проверки документов</div>
          <span class="badge badge-neutral">Автоконтроль сроков</span>
        </div>
        <div class="kv-list">
          <div class="kv-row"><span class="kv-key">Справка о госрегистрации юрлица</span><span class="badge badge-success">Проверен</span></div>
          <div class="kv-row"><span class="kv-key">Приказ / Доверенность представителя</span><span class="badge badge-success">Проверен (до 31.12.2027)</span></div>
          <div class="kv-row"><span class="kv-key">Подтверждение телефона и email</span><span class="badge badge-success">Подтверждено</span></div>
          <div class="kv-row"><span class="kv-key">Согласие на обработку ПДн (Закон РК)</span><span class="badge badge-success">Подписано ЭЦП</span></div>
        </div>
      </div>
    </div>
  `;
}

// =========================================================================
// DRIVER MOBILE VIEW (Sections 2.3, 10, 15, 19.3)
// =========================================================================

function renderDriverMobileView() {
  const ws = document.getElementById('workspace');
  const s = state.shipments[0]; // Active trip GRZ-2026-0842
  const stage = SHIPMENT_STAGES[s.stageIndex];
  const nextStage = SHIPMENT_STAGES[s.stageIndex + 1];
  const drv = ROLES.driver;

  const serviceTypes = ['Все', 'Стоянка TIR', 'АЗС', 'СТО / Шиномонтаж', 'Кафе / Отдых', 'Эвакуатор'];
  const filteredSrv = ROADSIDE_SERVICES.filter(r => state.roadsideFilter === 'Все' || r.type === state.roadsideFilter);

  ws.innerHTML = `
    <div class="driver-showcase">
      <div class="phone-frame">
        <div class="phone-screen">
          <div class="phone-status">
            <span>10:15</span>
            <span>ГРУЗ.КОМ Водитель</span>
            <span>5G • 88%</span>
          </div>
          <div class="phone-header">
            <div>
              <div style="font-weight:750;font-size:15px;">${drv.name}</div>
              <div style="font-size:11px;color:#94a3b8;">${drv.truck}</div>
            </div>
            <span class="badge ${s.driver.gpsActive ? 'badge-success' : 'badge-warning'}" style="font-size:10.5px;">
              ${s.driver.gpsActive ? '📡 GPS ВКЛ' : 'GPS ВЫКЛ'}
            </span>
          </div>

          <div class="phone-body">
            ${state.driverTab === 'trip' ? `
              <div class="card" style="padding:14px;">
                <div style="display:flex;justify-content:space-between;align-items:center;">
                  <span class="badge badge-neutral num">${s.id}</span>
                  <span class="badge badge-primary">${stage.label}</span>
                </div>
                <div style="font-size:16px;font-weight:800;margin-top:8px;">
                  ${s.routeFrom} → ${s.routeTo}
                </div>
                <div style="font-size:12px;color:#64748b;margin-top:4px;">${s.cargo.name} • ${s.cargo.weight}</div>
                <div style="margin-top:10px;padding-top:10px;border-top:1px dashed #e2e8f0;font-size:12px;display:flex;flex-direction:column;gap:5px;">
                  <div><strong>Погрузка:</strong> ${s.addressFrom}</div>
                  <div><strong>Выгрузка:</strong> ${s.addressTo}</div>
                  <div><strong>Слот выгрузки:</strong> ${s.warehouseSlot.slot}</div>
                </div>
                ${nextStage ? `
                  <button class="btn btn-emerald btn-lg" style="width:100%;margin-top:12px;" id="drvNextStageBtn">
                    Отметить: «${nextStage.label}»
                  </button>
                ` : `<div class="badge badge-success" style="width:100%;justify-content:center;padding:8px;margin-top:12px;">✓ Доставка подтверждена</div>`}
              </div>

              <div class="card" style="padding:13px;">
                <div style="display:flex;justify-content:space-between;align-items:center;">
                  <div>
                    <div style="font-weight:700;font-size:13px;">Передача геолокации</div>
                    <div style="font-size:11px;color:#64748b;">Вы сами управляете передачей GPS</div>
                  </div>
                  <button class="btn btn-sm ${s.driver.gpsActive ? 'btn-emerald' : 'btn-outline'}" id="drvGpsToggleBtn">
                    ${s.driver.gpsActive ? 'ВКЛ (выкл)' : 'ВЫКЛ (вкл)'}
                  </button>
                </div>
              </div>

              <div class="grid grid-2" style="gap:8px;">
                <button class="btn btn-primary" id="drvUploadPhotoBtn">📷 Фото CMR / пломбы</button>
                <button class="btn btn-outline" id="drvCallDispBtn">📞 Диспетчер</button>
              </div>
            ` : state.driverTab === 'border' ? `
              <div class="card" style="padding:14px;">
                <span class="badge badge-indigo">CarGoRuqsat • Выезд из РК</span>
                <div style="font-weight:800;font-size:16px;margin-top:8px;">${s.border.checkpoint}</div>
                <div class="kv-list" style="margin-top:10px;">
                  <div class="kv-row"><span class="kv-key">Талон</span><span class="kv-val num">${s.border.ticketNo}</span></div>
                  <div class="kv-row"><span class="kv-key">Время слота</span><span class="kv-val num">${s.border.slotTime}</span></div>
                  <div class="kv-row"><span class="kv-key">Статус</span><span class="kv-val" style="color:#047857;">${s.border.status}</span></div>
                  <div class="kv-row"><span class="kv-key">Брокер</span><span class="kv-val">${s.border.broker}</span></div>
                </div>
                <div style="margin-top:12px;padding:12px;background:#f8fafc;border:1px dashed #cbd5e1;border-radius:10px;text-align:center;">
                  <div style="font-size:28px;letter-spacing:3px;font-weight:900;">▦ QR ▦</div>
                  <div class="num" style="font-size:11px;color:#64748b;margin-top:3px;">${s.border.ticketNo} • Предъявите на КПП</div>
                </div>
              </div>
            ` : state.driverTab === 'chat' ? `
              <div style="display:flex;flex-direction:column;gap:8px;">
                ${s.chat.map(m => `
                  <div class="chat-msg ${m.role === 'Водитель' ? 'mine' : ''}" style="max-width:92%;font-size:12.5px;">
                    <div class="chat-meta"><span><strong>${m.sender}</strong> (${m.role})</span><span>${m.time}</span></div>
                    <div>${m.text}</div>
                  </div>
                `).join('')}
              </div>
              <form id="drvChatForm" style="display:flex;gap:6px;margin-top:auto;">
                <input class="input" style="flex:1;font-size:12.5px;" id="drvChatInput" placeholder="Сообщение диспетчеру..." required />
                <button class="btn btn-primary btn-sm" type="submit">➤</button>
              </form>
            ` : `
              <div style="display:flex;gap:5px;flex-wrap:wrap;">
                ${serviceTypes.map(st => `<button class="btn btn-sm ${state.roadsideFilter === st ? 'btn-primary' : 'btn-outline'}" style="font-size:11px;padding:4px 8px;" data-road-filter="${st}">${st}</button>`).join('')}
              </div>
              ${filteredSrv.map(r => `
                <div class="card" style="padding:11px;">
                  <div style="display:flex;justify-content:space-between;align-items:center;">
                    <span class="badge badge-neutral">${r.type}</span>
                    <span style="font-size:11px;color:#2563eb;font-weight:600;">${r.distance}</span>
                  </div>
                  <div style="font-weight:700;font-size:13px;margin-top:5px;">${r.name}</div>
                  <div style="font-size:11.5px;color:#64748b;margin-top:2px;">${r.details}</div>
                  <button class="btn btn-outline btn-sm" style="width:100%;margin-top:8px;" data-call-srv="${r.name} (${r.phone})">📞 Позвонить: ${r.phone}</button>
                </div>
              `).join('')}
            `}
          </div>

          <div class="phone-nav">
            <button class="phone-tab ${state.driverTab === 'trip' ? 'active' : ''}" data-dtab="trip"><span>🚛</span>Рейс</button>
            <button class="phone-tab ${state.driverTab === 'border' ? 'active' : ''}" data-dtab="border"><span>🛂</span>Граница</button>
            <button class="phone-tab ${state.driverTab === 'chat' ? 'active' : ''}" data-dtab="chat"><span>💬</span>Чат</button>
            <button class="phone-tab ${state.driverTab === 'services' ? 'active' : ''}" data-dtab="services"><span>⛽</span>Сервисы</button>
          </div>
        </div>
      </div>

      <div class="driver-side-notes">
        <div class="card">
          <div class="card-title">Мобильный режим водителя (Разделы 2.3, 15, 19.3)</div>
          <div class="card-sub" style="margin-top:4px;">Упрощённый интерфейс без корпоративных таблиц — синхронизирован в реальном времени с Единой карточкой рейса <strong>${s.id}</strong>.</div>
          <ul style="margin:14px 0 0 18px;font-size:13px;color:#334155;display:flex;flex-direction:column;gap:8px;">
            <li>Нажмите <strong>«Отметить статус»</strong> в телефоне — статус обновится и у заказчика, и у перевозчика!</li>
            <li>Переключатель <strong>GPS</strong> даёт водителю полный контроль над передачей геолокации.</li>
            <li>Во вкладке <strong>«Граница»</strong> отображается готовый QR-талон CarGoRuqsat.</li>
            <li>Во вкладке <strong>«Сервисы»</strong> — каталог TIR-стоянок, АЗС, СТО, кафе и эвакуации по маршруту.</li>
          </ul>
          <button class="btn btn-primary" style="margin-top:16px;" id="jumpCardFromDriverBtn">Посмотреть изменения в карточке заказчика →</button>
        </div>
      </div>
    </div>
  `;

  // Bind driver phone interactions
  ws.querySelectorAll('[data-dtab]').forEach(btn => {
    btn.addEventListener('click', () => {
      state.driverTab = btn.dataset.dtab;
      renderDriverMobileView();
    });
  });

  const nextBtn = document.getElementById('drvNextStageBtn');
  if (nextBtn) {
    nextBtn.addEventListener('click', () => {
      s.stageIndex = Math.min(SHIPMENT_STAGES.length - 1, s.stageIndex + 1);
      s.progressPct = Math.min(100, Math.round((s.stageIndex / 13) * 100));
      s.auditLog.unshift({
        time: 'Сейчас',
        actor: `${drv.name} (Водитель, моб.)`,
        event: `Обновлён статус рейса: «${SHIPMENT_STAGES[s.stageIndex].label}»`
      });
      showToast(`Статус обновлён: «${SHIPMENT_STAGES[s.stageIndex].label}»`);
      renderDriverMobileView();
    });
  }

  const gpsBtn = document.getElementById('drvGpsToggleBtn');
  if (gpsBtn) {
    gpsBtn.addEventListener('click', () => {
      s.driver.gpsActive = !s.driver.gpsActive;
      s.driver.lastGps = s.driver.gpsActive ? 'ПП «Нур Жолы» • только что' : 'Передача приостановлена водителем';
      showToast(s.driver.gpsActive ? 'Передача геолокации включена' : 'Передача геолокации приостановлена');
      renderDriverMobileView();
    });
  }

  const photoBtn = document.getElementById('drvUploadPhotoBtn');
  if (photoBtn) {
    photoBtn.addEventListener('click', () => {
      s.documents.push({
        id: 'DOC-' + Date.now(),
        category: 'Транспортные',
        name: 'Фото CMR и пломбы (загружено водителем)',
        format: 'JPG + OCR',
        signed: true,
        aiCheck: 'ok',
        date: 'Сегодня',
        retention: '5 лет'
      });
      s.chat.push({ sender: drv.name, role: 'Водитель', time: 'Сейчас', text: '📎 Загрузил фото CMR и пломбы в карточку перевозки.' });
      showToast('Фото CMR загружено в Единую карточку рейса');
      renderDriverMobileView();
    });
  }

  const callDisp = document.getElementById('drvCallDispBtn');
  if (callDisp) {
    callDisp.addEventListener('click', () => showToast('Вызов диспетчера: +7 (777) 319-44-20'));
  }

  const drvChatForm = document.getElementById('drvChatForm');
  if (drvChatForm) {
    drvChatForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const val = document.getElementById('drvChatInput').value.trim();
      if (!val) return;
      s.chat.push({ sender: drv.name, role: 'Водитель', time: 'Сейчас', text: val });
      renderDriverMobileView();
    });
  }

  ws.querySelectorAll('[data-road-filter]').forEach(btn => {
    btn.addEventListener('click', () => {
      state.roadsideFilter = btn.dataset.roadFilter;
      renderDriverMobileView();
    });
  });

  ws.querySelectorAll('[data-call-srv]').forEach(btn => {
    btn.addEventListener('click', () => showToast(`Звонок: ${btn.dataset.callSrv}`));
  });

  const jumpBtn = document.getElementById('jumpCardFromDriverBtn');
  if (jumpBtn) {
    jumpBtn.addEventListener('click', () => {
      state.role = 'shipper';
      state.selectedShipmentId = s.id;
      state.view = 'shipment-detail';
      renderApp();
    });
  }
}

// =========================================================================
// BIND INTERACTIVE HANDLERS FOR CURRENT WORKSPACE
// =========================================================================

function bindViewHandlers() {
  const ws = document.getElementById('workspace');

  // Simple navigation links inside cards
  ws.querySelectorAll('[data-goto]').forEach(el => {
    el.addEventListener('click', () => {
      state.view = el.dataset.goto;
      renderApp();
    });
  });

  // Open Unified Shipment Card
  ws.querySelectorAll('[data-open-shipment]').forEach(el => {
    el.addEventListener('click', () => {
      state.selectedShipmentId = el.dataset.openShipment;
      state.view = 'shipment-detail';
      state.shipmentTab = 'overview';
      renderApp();
    });
  });

  // Shipper Hero AI Quick-Create
  const heroParseBtn = document.getElementById('heroAiParseBtn');
  if (heroParseBtn) {
    heroParseBtn.addEventListener('click', () => {
      const txt = document.getElementById('heroAiInput').value.trim();
      const parsed = parseCargoText(txt);
      state.draftCargo = { ...state.draftCargo, ...parsed };
      state.view = 'post-cargo';
      renderApp();
      showToast(`✦ AI распознал заявку: ${parsed.routeFrom} → ${parsed.routeTo}, ${parsed.weight} т (${parsed.bodyType})`);
    });
  }

  const voiceBtn = document.getElementById('voiceDemoBtn');
  if (voiceBtn) {
    voiceBtn.addEventListener('click', () => {
      const inp = document.getElementById('heroAiInput');
      inp.value = 'Алматы — Урумчи, 20 тонн, рефрижератор, пищевые продукты, загрузка 15 декабря';
      showToast('🎤 Голосовой ввод распознан в текст');
    });
  }

  // Accept Bid on Shipper Dashboard -> creates real active shipment!
  ws.querySelectorAll('[data-accept-bid]').forEach(btn => {
    btn.addEventListener('click', () => {
      const cargo = state.cargos.find(c => c.id === btn.dataset.cargoId);
      const bid = cargo?.bids.find(b => b.id === btn.dataset.acceptBid);
      if (!cargo || !bid) return;
      const newId = 'GRZ-2026-08' + Math.floor(50 + Math.random() * 49);
      const comm = cargo.paymentModel === 'SAFE' ? calcSafeCommission(bid.price) : 0;
      state.shipments.unshift({
        id: newId,
        stageIndex: 3,
        corridor: cargo.corridor,
        routeFrom: cargo.routeFrom,
        addressFrom: cargo.addressFrom,
        routeTo: cargo.routeTo,
        addressTo: cargo.addressTo,
        distanceKm: 1650,
        progressPct: 15,
        dateLoad: cargo.dateLoad,
        dateEta: cargo.dateDeliver,
        cargo: { name: cargo.cargoName, weight: `${cargo.weight} т`, volume: `${cargo.volume} м³`, places: `${cargo.pallets} паллет`, bodyType: cargo.bodyType, temp: cargo.tempMode || 'Не требуется' },
        shipper: { name: cargo.shipperName, role: cargo.shipperRole, bin: cargo.shipperBin, contact: ROLES.shipper.contact, phone: ROLES.shipper.phone, verified: true },
        carrier: { name: bid.carrier, role: bid.role, bin: '150940008312', contact: 'Диспетчер', phone: '+7 (777) 319-44-20', verified: true },
        driver: { name: bid.driver, phone: '+7 (705) 812-33-09', license: 'KZ 04918273', gpsActive: false, lastGps: 'Ожидает выезда' },
        vehicle: { tractor: bid.truck, trailer: 'Полуприцеп проверен' },
        finance: { model: cargo.paymentModel, total: bid.price, commission: comm, carrierPayout: bid.price - comm, escrowStatus: 'Ожидает подписания договора ЭЦП', prepayment: 'Без предоплаты' },
        border: { system: 'ЕАЭС / Международный', checkpoint: 'По маршруту', ticketNo: 'Не оформлен', slotTime: '—', status: 'Ожидает', broker: 'Можно выбрать из каталога' },
        insurance: { provider: 'АО СК «Евразия»', policyNo: 'Заявка отправлена', coverage: 'По стоимости груза', status: 'Ожидает подтверждения и оплаты' },
        warehouseSlot: { warehouse: 'Склад выгрузки', slot: 'Не забронирован', status: 'Доступно бронирование' },
        documents: [{ id: 'D-' + Date.now(), category: 'Договорные', name: `Договор-заявка ${newId}`, format: 'PDF (автосформирован)', signed: false, aiCheck: 'ok', date: 'Сегодня', retention: '5 лет' }],
        chat: [{ sender: 'Система «Груз.ком»', role: 'Поддержка', time: 'Сейчас', text: `Предложение ${bid.carrier} (${fmtKzt(bid.price)}) принято. Договор-заявка сформирован автоматически.` }],
        auditLog: [{ time: 'Сейчас', actor: ROLES.shipper.company, event: `Принято предложение от ${bid.carrier} на сумму ${fmtKzt(bid.price)}` }]
      });
      state.selectedShipmentId = newId;
      state.view = 'shipment-detail';
      state.shipmentTab = 'docs';
      renderApp();
      showToast(`Создана Единая карточка ${newId} и автосформирован договор!`);
    });
  });

  // Post Cargo screen handlers
  const fillSampleBtn = document.getElementById('fillSampleTextBtn');
  if (fillSampleBtn) {
    fillSampleBtn.addEventListener('click', () => {
      document.getElementById('postCargoAiText').value = 'Алматы — Урумчи, 20 тонн, рефрижератор, пищевые продукты, загрузка 15 декабря';
    });
  }

  const postAiBtn = document.getElementById('postCargoAiParseBtn');
  if (postAiBtn) {
    postAiBtn.addEventListener('click', () => {
      const txt = document.getElementById('postCargoAiText').value.trim();
      if (!txt) return showToast('Введите текст заявки для распознавания');
      const parsed = parseCargoText(txt);
      state.draftCargo = { ...state.draftCargo, ...parsed };
      renderApp();
      showToast(`✦ Поля заполнены: ${parsed.routeFrom} → ${parsed.routeTo}, ориентир ${fmtKzt(parsed.price)}`);
    });
  }

  ws.querySelectorAll('[data-pay-model]').forEach(card => {
    card.addEventListener('click', () => {
      state.draftCargo.paymentModel = card.dataset.payModel;
      renderApp();
    });
  });

  const priceInput = document.getElementById('cargoPriceInput');
  if (priceInput) {
    priceInput.addEventListener('input', () => {
      const val = Number(priceInput.value) || 0;
      state.draftCargo.price = val;
      const comm = state.draftCargo.paymentModel === 'SAFE' ? calcSafeCommission(val) : 0;
      document.getElementById('calcTotal').textContent = fmtKzt(val);
      document.getElementById('calcComm').textContent = fmtKzt(comm);
      document.getElementById('calcPayout').textContent = fmtKzt(Math.max(0, val - comm));
    });
  }

  const postCargoForm = document.getElementById('postCargoForm');
  if (postCargoForm) {
    postCargoForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const fd = new FormData(postCargoForm);
      const price = Number(fd.get('price')) || 500000;
      const newCargo = {
        id: 'CRG-' + (906 + state.cargos.length),
        routeFrom: fd.get('routeFrom'),
        addressFrom: fd.get('addressFrom'),
        routeTo: fd.get('routeTo'),
        addressTo: fd.get('addressTo'),
        corridor: ['Новосибирск', 'Москва', 'Екатеринбург'].includes(fd.get('routeTo')) ? 'KZ-RU' : fd.get('routeTo').includes('Урумчи') ? 'KZ-CN' : 'KZ',
        dateLoad: fd.get('dateLoad'),
        dateDeliver: fd.get('dateLoad'),
        cargoName: fd.get('cargoName'),
        weight: Number(fd.get('weight')) || 20,
        volume: Number(fd.get('volume')) || 86,
        pallets: Number(fd.get('pallets')) || 30,
        bodyType: fd.get('bodyType'),
        tempMode: fd.get('bodyType') === 'Рефрижератор' ? '+2°C ... +8°C' : null,
        price,
        aiEstimate: `${fmtKzt(price - 30000)} – ${fmtKzt(price + 40000)}`,
        paymentModel: state.draftCargo.paymentModel,
        commission: state.draftCargo.paymentModel === 'SAFE' ? calcSafeCommission(price) : 0,
        insuranceRequested: fd.get('insuranceRequested') === 'on',
        shipperName: ROLES.shipper.company,
        shipperRole: ROLES.shipper.badge,
        shipperBin: ROLES.shipper.bin,
        shipperStatus: 'verified',
        shipperRating: ROLES.shipper.rating,
        isBackhaul: false,
        matchScore: 99,
        bidsCount: 0,
        status: 'open',
        notes: fd.get('notes'),
        bids: []
      };
      state.cargos.unshift(newCargo);
      showToast(`Груз ${newCargo.id} опубликован! Автоподбор уведомил 6 проверенных перевозчиков.`);
      state.view = 'dashboard';
      renderApp();
    });
  }

  // Truck Filters & Offer Cargo Modal
  const truckSearch = document.getElementById('truckSearchInput');
  if (truckSearch) {
    truckSearch.addEventListener('input', () => { state.truckFilters.search = truckSearch.value; renderApp(); document.getElementById('truckSearchInput')?.focus(); });
  }
  const truckBody = document.getElementById('truckBodyFilter');
  if (truckBody) truckBody.addEventListener('change', () => { state.truckFilters.body = truckBody.value; renderApp(); });
  const truckBack = document.getElementById('truckBackhaulFilter');
  if (truckBack) truckBack.addEventListener('change', () => { state.truckFilters.backhaulOnly = truckBack.checked; renderApp(); });

  ws.querySelectorAll('[data-offer-truck]').forEach(btn => {
    btn.addEventListener('click', () => {
      const trk = state.trucks.find(t => t.id === btn.dataset.offerTruck);
      openModal(`
        <div class="modal-head">
          <div class="card-title">Предложить груз перевозчику</div>
          <button class="modal-close" data-close-modal>✕</button>
        </div>
        <div style="font-size:13px;color:#475569;margin-bottom:12px;">
          <strong>${trk.carrier}</strong> • ${trk.vehicle} (${trk.location})
        </div>
        <div class="form-group" style="margin-bottom:12px;">
          <label class="form-label">Выберите опубликованный груз</label>
          <select class="select" id="modalSelectCargo">
            ${state.cargos.map(c => `<option value="${c.id}">${c.id}: ${c.routeFrom} → ${c.routeTo} (${c.weight} т, ${fmtKzt(c.price)})</option>`).join('')}
          </select>
        </div>
        <div class="form-group" style="margin-bottom:16px;">
          <label class="form-label">Комментарий перевозчику</label>
          <textarea class="textarea" placeholder="Уточнения по загрузке или условиям SAFE..."></textarea>
        </div>
        <div style="display:flex;justify-content:flex-end;gap:8px;">
          <button class="btn btn-outline" data-close-modal>Отмена</button>
          <button class="btn btn-primary" id="confirmOfferTruckBtn">Отправить предложение</button>
        </div>
      `);
      document.getElementById('confirmOfferTruckBtn').addEventListener('click', () => {
        closeModal();
        showToast(`Предложение отправлено в ${trk.carrier}. Перевозчик получил уведомление.`);
      });
    });
  });

  // Cargo Filters & Place Bid Modal (Carrier)
  const cargoSearch = document.getElementById('cargoSearchInput');
  if (cargoSearch) cargoSearch.addEventListener('input', () => { state.cargoFilters.search = cargoSearch.value; renderApp(); document.getElementById('cargoSearchInput')?.focus(); });
  const cargoCorr = document.getElementById('cargoCorridorFilter');
  if (cargoCorr) cargoCorr.addEventListener('change', () => { state.cargoFilters.corridor = cargoCorr.value; renderApp(); });
  const cargoBody = document.getElementById('cargoBodyFilter');
  if (cargoBody) cargoBody.addEventListener('change', () => { state.cargoFilters.body = cargoBody.value; renderApp(); });
  const cargoSafe = document.getElementById('cargoSafeFilter');
  if (cargoSafe) cargoSafe.addEventListener('change', () => { state.cargoFilters.safeOnly = cargoSafe.checked; renderApp(); });
  const cargoBack = document.getElementById('cargoBackhaulFilter');
  if (cargoBack) cargoBack.addEventListener('change', () => { state.cargoFilters.backhaulOnly = cargoBack.checked; renderApp(); });

  ws.querySelectorAll('[data-bid-cargo]').forEach(btn => {
    btn.addEventListener('click', () => {
      const c = state.cargos.find(x => x.id === btn.dataset.bidCargo);
      openModal(`
        <div class="modal-head">
          <div class="card-title">Предложить ставку по грузу ${c.id}</div>
          <button class="modal-close" data-close-modal>✕</button>
        </div>
        <div style="font-size:13px;color:#475569;margin-bottom:12px;">
          <strong>${c.routeFrom} → ${c.routeTo}</strong> • ${c.cargoName} (${c.weight} т, ${c.bodyType})
        </div>
        <form id="bidModalForm" class="form-grid">
          <div class="form-group">
            <label class="form-label">Ваша ставка (₸)</label>
            <input class="input num" type="number" name="price" step="5000" value="${c.price - 10000}" required />
          </div>
          <div class="form-group">
            <label class="form-label">Срок доставки</label>
            <input class="input" name="eta" value="3 дня" required />
          </div>
          <div class="form-group full">
            <label class="form-label">Назначить авто из профиля (без повторного ввода)</label>
            <select class="select" name="truck">
              ${state.fleet.map(v => `<option value="${v.model} • ${v.bodyType}">${v.model} (${v.plate}) — ${v.statusLabel}</option>`).join('')}
            </select>
          </div>
          <div class="form-group full">
            <label class="form-label">Водитель</label>
            <select class="select" name="driver">
              ${state.drivers.map(d => `<option value="${d.name}">${d.name} (${d.categories})</option>`).join('')}
            </select>
          </div>
          <div class="form-group full">
            <label class="form-label">Комментарий заказчику</label>
            <textarea class="textarea" name="comment">Готовы подать машину точно в срок. Работаем по SAFE, GPS включён.</textarea>
          </div>
          <div class="form-group full" style="flex-direction:row;justify-content:flex-end;gap:8px;">
            <button type="button" class="btn btn-outline" data-close-modal>Отмена</button>
            <button type="submit" class="btn btn-primary">Отправить предложение</button>
          </div>
        </form>
      `);
      document.getElementById('bidModalForm').addEventListener('submit', (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        c.bids = c.bids || [];
        c.bids.unshift({
          id: 'BID-' + Date.now(),
          carrier: ROLES.carrier.company,
          role: ROLES.carrier.badge,
          verified: true,
          rating: ROLES.carrier.rating,
          trips: ROLES.carrier.completedTrips,
          price: Number(fd.get('price')),
          truck: fd.get('truck'),
          driver: fd.get('driver'),
          eta: fd.get('eta'),
          comment: fd.get('comment')
        });
        closeModal();
        showToast(`Ставка ${fmtKzt(fd.get('price'))} отправлена заказчику ${c.shipperName}!`);
        renderApp();
      });
    });
  });

  // Post Free Truck Form
  const postTruckForm = document.getElementById('postTruckForm');
  if (postTruckForm) {
    postTruckForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const fd = new FormData(postTruckForm);
      const flt = state.fleet.find(v => v.id === fd.get('fleetId')) || state.fleet[0];
      state.trucks.unshift({
        id: 'TRK-' + (305 + state.trucks.length),
        vehicle: `${flt.model} + ${flt.trailer.split('•')[0]}`,
        plate: flt.plate,
        trailerPlate: '02 440 AC',
        bodyType: flt.bodyType,
        capacityTons: 20,
        volumeM3: 90,
        location: fd.get('location'),
        desiredDirection: fd.get('desiredDirection'),
        freeDate: fd.get('freeDate'),
        backhaulReady: fd.get('backhaulReady') === 'on',
        carrier: ROLES.carrier.company,
        carrierRole: ROLES.carrier.badge,
        verified: true,
        rating: ROLES.carrier.rating,
        completedTrips: ROLES.carrier.completedTrips,
        driver: flt.driver,
        gpsEnabled: true,
        intlPermits: ['РФ', 'КНР (кат. C)'],
        matchScore: 97,
        status: 'free'
      });
      showToast('Свободный автомобиль опубликован на бирже транспорта!');
      state.view = 'fleet';
      renderApp();
    });
  }

  // Fleet status change
  ws.querySelectorAll('[data-fleet-status]').forEach(sel => {
    sel.addEventListener('change', () => {
      const v = state.fleet.find(x => x.id === sel.dataset.fleetStatus);
      if (v) {
        v.statusLabel = sel.value;
        v.calendar[0] = sel.value === 'Свободен' ? 'Свободен' : sel.value === 'На ремонте' ? 'Ремонт' : 'В пути';
        showToast(`Статус ${v.model} обновлён: ${sel.value}`);
        renderApp();
      }
    });
  });

  // Renew expiring driver doc
  ws.querySelectorAll('[data-renew-driver]').forEach(btn => {
    btn.addEventListener('click', () => {
      const d = state.drivers.find(x => x.id === btn.dataset.renewDriver);
      if (d) {
        d.status = 'verified';
        d.licenseExpiry = '2031-12-09';
        d.intlReady = true;
        delete d.warning;
        showToast(`Документы водителя ${d.name} обновлены и проверены!`);
        renderApp();
      }
    });
  });

  // CarGoRuqsat dynamic validation & submit
  const crqForm = document.getElementById('crqForm');
  if (crqForm) {
    const checkCrq = () => {
      const d = state.drivers.find(x => x.id === document.getElementById('crqDriverSel').value);
      const f = state.fleet.find(x => x.id === document.getElementById('crqFleetSel').value);
      const box = document.getElementById('crqValidationBox');
      const submitBtn = document.getElementById('crqSubmitBtn');
      if (d?.status === 'update_required' || f?.docsStatus === 'update_required') {
        box.innerHTML = `<div class="alert alert-danger" style="margin:0;">⛔ Автоматический контроль документов: у выбранного водителя или ТС истекают документы. Обновите их в профиле перед бронированием очереди.</div>`;
        submitBtn.disabled = true;
        submitBtn.style.opacity = '0.5';
      } else {
        box.innerHTML = `<div class="alert alert-success" style="margin:0;">✓ Все документы актуальны: компания БИН ${ROLES.carrier.bin}, водитель ${d.name} (${d.licenseNo}), авто ${f.plate}. Данные готовы к передаче.</div>`;
        submitBtn.disabled = false;
        submitBtn.style.opacity = '1';
      }
    };
    document.getElementById('crqDriverSel').addEventListener('change', checkCrq);
    document.getElementById('crqFleetSel').addEventListener('change', checkCrq);
    checkCrq();

    crqForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const fd = new FormData(crqForm);
      const s = state.shipments.find(x => x.id === fd.get('shipmentId'));
      const ticket = 'CRQ-2026-' + Math.floor(100000 + Math.random() * 899999);
      if (s) {
        s.border.checkpoint = fd.get('checkpoint');
        s.border.ticketNo = ticket;
        s.border.slotTime = String(fd.get('slot')).replace('T', ' • ');
        s.border.status = 'Очередь подтверждена';
        s.documents.push({
          id: 'DOC-' + Date.now(),
          category: 'Пограничные',
          name: `Талон CarGoRuqsat #${ticket}`,
          format: 'PDF + QR',
          signed: true,
          aiCheck: 'ok',
          date: 'Сегодня',
          retention: '5 лет'
        });
        s.auditLog.unshift({ time: 'Сейчас', actor: 'Модуль CarGoRuqsat', event: `Прикреплён талон ${ticket} на ${s.border.checkpoint}` });
      }
      showToast(`Талон ${ticket} сформирован и прикреплён к карточке ${s?.id}!`);
      renderApp();
    });
  }

  // Unified Shipment Card handlers
  const s = state.shipments.find(x => x.id === state.selectedShipmentId);
  if (state.view === 'shipment-detail' && s) {
    ws.querySelectorAll('[data-stab]').forEach(btn => {
      btn.addEventListener('click', () => { state.shipmentTab = btn.dataset.stab; renderApp(); });
    });

    ws.querySelectorAll('[data-set-stage]').forEach(btn => {
      btn.addEventListener('click', () => {
        const idx = Number(btn.dataset.setStage);
        s.stageIndex = idx;
        s.progressPct = Math.round((idx / 13) * 100);
        s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: `Статус изменён на «${SHIPMENT_STAGES[idx].label}»` });
        showToast(`Статус рейса: «${SHIPMENT_STAGES[idx].label}»`);
        renderApp();
      });
    });

    const advBtn = document.getElementById('advanceStageBtn');
    if (advBtn) {
      advBtn.addEventListener('click', () => {
        s.stageIndex = Math.min(13, s.stageIndex + 1);
        s.progressPct = Math.round((s.stageIndex / 13) * 100);
        s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: `Переход на этап «${SHIPMENT_STAGES[s.stageIndex].label}»` });
        showToast(`Статус обновлён: «${SHIPMENT_STAGES[s.stageIndex].label}»`);
        renderApp();
      });
    }

    const dlZip = document.getElementById('downloadZipBtn');
    if (dlZip) dlZip.addEventListener('click', () => showToast(`Сформирован архив ${s.id}_documents.zip (${s.documents.length} файлов с ЭЦП)`));

    const bookSlotBtn = document.getElementById('bookSlotBtn');
    if (bookSlotBtn) {
      bookSlotBtn.addEventListener('click', () => {
        openModal(`
          <div class="modal-head">
            <div class="card-title">Электронная запись на склад (Раздел 14)</div>
            <button class="modal-close" data-close-modal>✕</button>
          </div>
          <div class="form-group" style="margin-bottom:14px;">
            <label class="form-label">Выберите свободное окно на складе ${s.warehouseSlot.warehouse}</label>
            <select class="select" id="modalSlotSelect">
              <option>10.12.2026 • 10:00 – 12:00 (Ворота №2)</option>
              <option selected>10.12.2026 • 15:00 – 17:00 (Ворота №4)</option>
              <option>11.12.2026 • 09:00 – 11:00 (Ворота №1)</option>
            </select>
          </div>
          <div style="display:flex;justify-content:flex-end;gap:8px;">
            <button class="btn btn-outline" data-close-modal>Отмена</button>
            <button class="btn btn-primary" id="confirmSlotBtn">Забронировать слот</button>
          </div>
        `);
        document.getElementById('confirmSlotBtn').addEventListener('click', () => {
          s.warehouseSlot.slot = document.getElementById('modalSlotSelect').value;
          s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: `Забронирован складской слот: ${s.warehouseSlot.slot}` });
          closeModal();
          showToast('Слот на складе подтверждён!');
          renderApp();
        });
      });
    }

    ws.querySelectorAll('[data-sign-doc]').forEach(btn => {
      btn.addEventListener('click', () => {
        const doc = s.documents.find(d => d.id === btn.dataset.signDoc);
        if (doc) {
          doc.signed = true;
          doc.format = 'PDF + ЭЦП (НЦЭ РК)';
          doc.aiCheck = 'ok';
          s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: `Документ «${doc.name}» подписан ЭЦП и сохранён в 5-летний архив` });
          showToast(`Документ «${doc.name}» подписан ЭЦП!`);
          renderApp();
        }
      });
    });

    const uploadDocBtn = document.getElementById('uploadDocDemoBtn');
    if (uploadDocBtn) {
      uploadDocBtn.addEventListener('click', () => {
        s.documents.push({
          id: 'DOC-' + Date.now(),
          category: 'Транспортные',
          name: 'Скан CMR с отметкой грузополучателя',
          format: 'PDF + OCR',
          signed: true,
          aiCheck: 'ok',
          date: 'Сегодня',
          retention: '5 лет'
        });
        s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: 'Загружен скан CMR (AI-проверка: данные совпадают с заявкой)' });
        showToast('Документ загружен и проиндексирован OCR');
        renderApp();
      });
    }

    const chatForm = document.getElementById('shipmentChatForm');
    if (chatForm) {
      chatForm.addEventListener('submit', (e) => {
        e.preventDefault();
        const txt = document.getElementById('shipmentChatInput').value.trim();
        if (!txt) return;
        s.chat.push({
          sender: ROLES[state.role].contact,
          role: state.role === 'shipper' ? 'Заказчик' : 'Перевозчик',
          time: 'Сейчас',
          text: txt
        });
        renderApp();
      });
    }

    const attachCmr = document.getElementById('chatAttachCmrBtn');
    if (attachCmr) {
      attachCmr.addEventListener('click', () => {
        s.chat.push({ sender: ROLES[state.role].contact, role: state.role === 'shipper' ? 'Заказчик' : 'Перевозчик', time: 'Сейчас', text: '📎 Прикрепил скан CMR №440918.pdf (сохранено в архиве рейса)' });
        renderApp();
      });
    }
    const attachGps = document.getElementById('chatAttachGpsBtn');
    if (attachGps) {
      attachGps.addEventListener('click', () => {
        s.chat.push({ sender: ROLES[state.role].contact, role: state.role === 'shipper' ? 'Заказчик' : 'Перевозчик', time: 'Сейчас', text: `📍 Поделился ссылкой GPS-мониторинга: ${s.driver.lastGps}` });
        renderApp();
      });
    }

    const payoutBtn = document.getElementById('confirmPayoutBtn');
    if (payoutBtn) {
      payoutBtn.addEventListener('click', () => {
        s.stageIndex = 13;
        s.progressPct = 100;
        s.finance.escrowStatus = `Выплачено перевозчику (${fmtKzt(s.finance.carrierPayout)})`;
        s.auditLog.unshift({ time: 'Сейчас', actor: 'Платёжный партнёр SAFE', event: `Выплата ${fmtKzt(s.finance.carrierPayout)} проведена (комиссия ${fmtKzt(s.finance.commission)})` });
        showToast('Доставка подтверждена! Выплата SAFE переведена перевозчику.');
        renderApp();
      });
    }

    const disputeBtn = document.getElementById('openDisputeBtn');
    if (disputeBtn) {
      disputeBtn.addEventListener('click', () => {
        openModal(`
          <div class="modal-head">
            <div class="card-title">Открыть претензию по рейсу ${s.id}</div>
            <button class="modal-close" data-close-modal>✕</button>
          </div>
          <div class="alert alert-warning">При открытии претензии выплата SAFE приостанавливается, а все документы и переписка блокируются от удаления до завершения спора.</div>
          <div class="form-group" style="margin-bottom:14px;">
            <label class="form-label">Причина претензии</label>
            <select class="select"><option>Нарушение сроков доставки</option><option>Повреждение или недостача груза</option><option>Расхождение в документах</option></select>
          </div>
          <div class="form-group" style="margin-bottom:14px;">
            <label class="form-label">Описание</label>
            <textarea class="textarea" placeholder="Опишите обстоятельства и приложите акт расхождений..."></textarea>
          </div>
          <div style="display:flex;justify-content:flex-end;gap:8px;">
            <button class="btn btn-outline" data-close-modal>Отмена</button>
            <button class="btn btn-dark" id="submitDisputeBtn">Зафиксировать претензию</button>
          </div>
        `);
        document.getElementById('submitDisputeBtn').addEventListener('click', () => {
          s.auditLog.unshift({ time: 'Сейчас', actor: ROLES[state.role].company, event: 'Зарегистрирована претензия — включена блокировка удаления архива' });
          closeModal();
          showToast('Претензия зарегистрирована. Поддержка «Груз.ком» подключена в чат рейса.');
          renderApp();
        });
      });
    }
  }

  // Documents archive handlers
  const docSearch = document.getElementById('docSearchInput');
  if (docSearch) docSearch.addEventListener('input', () => { state.docSearch = docSearch.value; renderApp(); document.getElementById('docSearchInput')?.focus(); });
  ws.querySelectorAll('[data-doc-cat]').forEach(btn => {
    btn.addEventListener('click', () => { state.docFilterCat = btn.dataset.docCat; renderApp(); });
  });
  ws.querySelectorAll('[data-dl-doc]').forEach(btn => {
    btn.addEventListener('click', () => showToast(`Скачивание оригинала: ${btn.dataset.dlDoc}`));
  });

  // Services tabs & calculators
  ws.querySelectorAll('[data-srv-tab]').forEach(btn => {
    btn.addEventListener('click', () => { state.servicesTab = btn.dataset.srvTab; renderApp(); });
  });
  ws.querySelectorAll('[data-request-broker]').forEach(btn => {
    btn.addEventListener('click', () => showToast(`Запрос на таможенное оформление отправлен в ${btn.dataset.requestBroker}`));
  });
  const insVal = document.getElementById('insValueInput');
  const insType = document.getElementById('insTypeSelect');
  if (insVal && insType) {
    const updIns = () => {
      const prem = Math.round((Number(insVal.value) || 0) * Number(insType.value));
      document.getElementById('insPremiumOut').textContent = fmtKzt(prem);
    };
    insVal.addEventListener('input', updIns);
    insType.addEventListener('change', updIns);
  }
  const submitIns = document.getElementById('submitInsDemoBtn');
  if (submitIns) {
    submitIns.addEventListener('click', () => showToast('Заявка на страхование передана страховщику. Ожидайте подтверждения и счёта на оплату.'));
  }
}

// =========================================================================
// AI ASSISTANT DRAWER
// =========================================================================

function renderAiMessages() {
  const box = document.getElementById('aiMessages');
  box.innerHTML = state.aiMessages.map(m => `
    <div class="ai-bubble ${m.from}">${m.html}</div>
  `).join('');
  box.scrollTop = box.scrollHeight;

  box.querySelectorAll('[data-ai-apply-draft]').forEach(btn => {
    btn.addEventListener('click', () => {
      state.role = 'shipper';
      state.view = 'post-cargo';
      toggleAiDrawer(false);
      renderApp();
      showToast('✦ Заявка перенесена в форму публикации');
    });
  });
}

function handleAiPrompt(text) {
  state.aiMessages.push({ from: 'user', html: text });
  const low = text.toLowerCase();
  let reply = '';

  if (low.includes('тонн') || low.includes('тент') || low.includes('реф') || low.includes('новосибирск')) {
    const p = parseCargoText(text);
    state.draftCargo = { ...state.draftCargo, ...p };
    reply = `
      <strong>✦ Распознал параметры заявки:</strong><br/>
      • Маршрут: <strong>${p.routeFrom} → ${p.routeTo}</strong><br/>
      • Груз: ${p.cargoName} (${p.weight} т, ${p.bodyType})<br/>
      • Дата загрузки: ${p.dateLoad}<br/>
      • Ориентировочная стоимость: <strong>${fmtKzt(p.aiMin)} – ${fmtKzt(p.aiMax)}</strong><br/>
      <button class="btn btn-primary btn-sm" style="margin-top:8px;" data-ai-apply-draft>Открыть готовую заявку →</button>
    `;
  } else if (low.includes('стоимост') || low.includes('ставк') || low.includes('рассчитай')) {
    reply = `
      <strong>✦ AI-оценка маршрута Алматы → Урумчи (20 т, рефрижератор):</strong><br/>
      Ориентировочный диапазон: <strong>920 000 – 1 040 000 ₸</strong>.<br/>
      Учтены сезонность декабря, очередь на ПП «Нур Жолы» и наличие обратных грузов из СУАР. <em>Сумма является ориентировочной до подтверждения перевозчиком.</em>
    `;
  } else if (low.includes('китай') || low.includes('хоргос') || low.includes('документ')) {
    reply = `
      <strong>✦ Комплект для перевозки Казахстан → Китай:</strong><br/>
      1. Талон электронной очереди <strong>CarGoRuqsat</strong> (выезд из РК)<br/>
      2. Иностранное разрешение (дозвол КНР категории C)<br/>
      3. CMR, инвойс, упаковочный лист, экспортная ДТ<br/>
      4. Загранпаспорт и виза водителя, свидетельства на тягач и прицеп<br/>
      <em>Рекомендую подключить проверенного брокера из раздела «Таможня».</em>
    `;
  } else if (low.includes('срок')) {
    reply = `
      <strong>✦ Проверка сроков документов автопарка:</strong><br/>
      • ⚠ Водитель Тимур Садыков: ВУ истекает через 13 дней<br/>
      • ⚠ Mercedes Actros (02 904 EK 02): международный допуск истекает через 9 дней<br/>
      • ✓ Остальные 14 документов компании и автопарка действительны.
    `;
  } else {
    reply = 'Понял запрос! Вы можете описать груз в свободной форме (город, тоннаж, тип кузова) — я автоматически заполню заявку и рассчитаю ориентировочную ставку.';
  }

  state.aiMessages.push({ from: 'bot', html: reply });
  renderAiMessages();
}

function toggleAiDrawer(open) {
  document.getElementById('aiDrawer').classList.toggle('hidden', !open);
  document.getElementById('aiDrawerBackdrop').classList.toggle('hidden', !open);
  if (open) renderAiMessages();
}

// =========================================================================
// GLOBAL CONTROLS INIT
// =========================================================================

document.querySelectorAll('.role-btn').forEach(btn => {
  btn.addEventListener('click', () => {
    state.role = btn.dataset.role;
    state.view = 'dashboard';
    renderApp();
    showToast(`Режим переключён: ${ROLES[state.role].label}`);
  });
});

document.getElementById('quickOpenCardBtn').addEventListener('click', () => {
  if (state.role === 'driver') state.role = 'shipper';
  state.selectedShipmentId = 'GRZ-2026-0842';
  state.view = 'shipment-detail';
  state.shipmentTab = 'overview';
  renderApp();
});

document.getElementById('mobileMenuBtn').addEventListener('click', () => {
  document.getElementById('sidebar').classList.toggle('open');
});

document.getElementById('notifBtn').addEventListener('click', (e) => {
  e.stopPropagation();
  document.getElementById('notifDropdown').classList.toggle('hidden');
});

document.addEventListener('click', (e) => {
  const dd = document.getElementById('notifDropdown');
  if (dd && !dd.contains(e.target) && e.target.id !== 'notifBtn') {
    dd.classList.add('hidden');
  }
});

document.getElementById('openAiDrawerBtn').addEventListener('click', () => toggleAiDrawer(true));
document.getElementById('closeAiDrawerBtn').addEventListener('click', () => toggleAiDrawer(false));
document.getElementById('aiDrawerBackdrop').addEventListener('click', () => toggleAiDrawer(false));

document.querySelectorAll('.ai-chip').forEach(chip => {
  chip.addEventListener('click', () => handleAiPrompt(chip.dataset.prompt));
});

document.getElementById('aiForm').addEventListener('submit', (e) => {
  e.preventDefault();
  const inp = document.getElementById('aiInput');
  const val = inp.value.trim();
  if (!val) return;
  inp.value = '';
  handleAiPrompt(val);
});

document.getElementById('modalBackdrop').addEventListener('click', (e) => {
  if (e.target.id === 'modalBackdrop') closeModal();
});

// Initial render
renderApp();
