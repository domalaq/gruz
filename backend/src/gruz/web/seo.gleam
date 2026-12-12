//// Server-rendered SEO landing pages for major Kazakhstan & international freight corridors
//// (Spec Section 23.4) plus XML sitemap and robots.txt.

import gleam/float
import gleam/int
import gleam/list
import gleam/string
import gruz/domain/exchange.{type TruckAvailability}
import gruz/domain/shipment.{type CargoSummary}

pub type CorridorMeta {
  CorridorMeta(
    slug: String,
    code: String,
    title: String,
    description: String,
    border_note: String,
  )
}

pub fn all_corridors() -> List(CorridorMeta) {
  [
    CorridorMeta(
      slug: "kz-ru",
      code: "KZ-RU",
      title: "Грузоперевозки Казахстан — Россия",
      description: "Поиск грузов и проверенных перевозчиков по направлению Казахстан — Россия (Алматы, Астана, Новосибирск, Москва, Екатеринбург). СНТ, CMR, безопасные расчёты SAFE.",
      border_note: "Внутренняя граница ЕАЭС (ПП «Жайсан», «Кайрак», «Ауыл»). Обязательны СНТ и CMR.",
    ),
    CorridorMeta(
      slug: "ru-kz",
      code: "RU-KZ",
      title: "Грузоперевозки Россия — Казахстан (обратные загрузки)",
      description: "Обратные грузы из Москвы, Новосибирска и Екатеринбурга в Казахстан. Снижение порожнего пробега и проверенные грузовладельцы.",
      border_note: "ЕАЭС, ускоренный подбор обратных загрузок в Астану, Алматы и Шымкент.",
    ),
    CorridorMeta(
      slug: "kz-cn",
      code: "KZ-CN",
      title: "Грузоперевозки Казахстан — Китай (Хоргос, Достык)",
      description: "Международные автоперевозки Казахстан — Китай: ПП «Нур Жолы» (Хоргос), «Достык», «Бахты». Предзаполнение CarGoRuqsat, проверенные таможенные брокеры и дозволы.",
      border_note: "Выезд из РК по электронной очереди CarGoRuqsat. Требования китайской стороны и дозвол КНР категории C оформляются отдельно.",
    ),
    CorridorMeta(
      slug: "cn-kz",
      code: "CN-KZ",
      title: "Грузоперевозки Китай — Казахстан",
      description: "Доставка грузов из Урумчи и СУАР в Алматы, Астану и регионы РК с таможенными брокерами и страхованием груза.",
      border_note: "Таможенное оформление и страхование доступны в Единой карточке перевозки.",
    ),
    CorridorMeta(
      slug: "kz-uz",
      code: "KZ-UZ",
      title: "Грузоперевозки Казахстан — Узбекистан",
      description: "Автоперевозки Алматы и Шымкент — Ташкент. Проверенные перевозчики, CMR, таможенные брокеры и безопасные сделки SAFE.",
      border_note: "Основные переходы: ПП «Жибек Жолы» и «Капланбек».",
    ),
    CorridorMeta(
      slug: "kz-kg",
      code: "KZ-KG",
      title: "Грузоперевозки Казахстан — Кыргызстан",
      description: "Оперативная доставка грузов Алматы — Бишкек и по Центральной Азии с проверенным автопарком.",
      border_note: "Переход Кордай / Ак-Жол, оформление СНТ и ТТН/CMR в одном кабинете.",
    ),
    CorridorMeta(
      slug: "kz-eu",
      code: "KZ-EU",
      title: "Грузоперевозки Казахстан — Европа",
      description: "Международная логистика Казахстан — ЕС (вкл. Транскаспийский маршрут через Актау/Курык), дозволы CEMT, страхование и 5-летний архив документов.",
      border_note: "Поддержка мультимодальных маршрутов и проверенных международных перевозчиков.",
    ),
    CorridorMeta(
      slug: "kz",
      code: "KZ",
      title: "Внутренние грузоперевозки по Казахстану",
      description: "Грузоперевозки между Алматы, Астаной, Шымкентом, Карагандой, Актау и всеми областями РК. Быстрая биржа, ТТН, ЭСФ и защита сделок SAFE.",
      border_note: "Внутренние рейсы по РК без пограничного контроля, расчёт через SAFE или FREE.",
    ),
  ]
}

pub fn find_corridor(slug: String) -> CorridorMeta {
  let clean = string.lowercase(slug)
  case list.find(all_corridors(), fn(c) { c.slug == clean }) {
    Ok(meta) -> meta
    Error(Nil) ->
      CorridorMeta(
        slug: "kz",
        code: "KZ",
        title: "Грузоперевозки по Казахстану и международные направления",
        description: "Цифровая логистическая платформа ГРУЗ.КОМ — от заявки до доставки.",
        border_note: "Всё в одном месте: биржа грузов, проверенные перевозчики, ЭДО и SAFE.",
      )
  }
}

pub fn render_corridor_page(
  slug: String,
  base_url: String,
  cargos: List(CargoSummary),
  trucks: List(TruckAvailability),
) -> String {
  let meta = find_corridor(slug)
  let matched_cargos = list.filter(cargos, fn(c) { c.corridor == meta.code })
  let shown_cargos = case list.is_empty(matched_cargos) {
    True -> list.take(cargos, 6)
    False -> list.take(matched_cargos, 10)
  }
  let shown_trucks = list.take(trucks, 6)

  let cargo_cards =
    shown_cargos
    |> list.map(fn(c) {
      "<article class=\"card\"><div class=\"row\"><strong>"
      <> escape_html(c.origin_city)
      <> " &rarr; "
      <> escape_html(c.destination_city)
      <> "</strong><span class=\"price\">"
      <> int.to_string(c.price_kzt)
      <> " &#8376;</span></div><p class=\"muted\">"
      <> escape_html(c.cargo_name)
      <> " &bull; "
      <> float.to_string(c.weight_tons)
      <> " т &bull; "
      <> escape_html(c.shipper_name)
      <> "</p></article>"
    })
    |> string.concat

  let truck_cards =
    shown_trucks
    |> list.map(fn(t) {
      "<article class=\"card\"><div class=\"row\"><strong>"
      <> escape_html(t.vehicle_label)
      <> " ("
      <> escape_html(t.plate_number)
      <> ")</strong><span class=\"badge\">"
      <> escape_html(t.location_city)
      <> "</span></div><p class=\"muted\">"
      <> escape_html(t.carrier_name)
      <> " &bull; с "
      <> escape_html(t.available_from)
      <> "</p></article>"
    })
    |> string.concat

  let nav_links =
    all_corridors()
    |> list.map(fn(c) {
      "<a class=\"pill\" href=\"/routes/"
      <> c.slug
      <> "\">"
      <> escape_html(c.title)
      <> "</a>"
    })
    |> string.concat

  "<!doctype html><html lang=\"ru\"><head><meta charset=\"utf-8\">"
  <> "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
  <> "<title>"
  <> escape_html(meta.title)
  <> " | gruz.com</title>"
  <> "<link rel=\"preconnect\" href=\"https://fonts.googleapis.com\">"
  <> "<link rel=\"preconnect\" href=\"https://fonts.gstatic.com\" crossorigin>"
  <> "<link href=\"https://fonts.googleapis.com/css2?family=Onest:wght@400;500;600;700;800&display=swap\" rel=\"stylesheet\">"
  <> "<meta name=\"description\" content=\""
  <> escape_html(meta.description)
  <> "\">"
  <> "<link rel=\"canonical\" href=\""
  <> escape_html(base_url)
  <> "/routes/"
  <> meta.slug
  <> "\">"
  <> "<style>"
  <> "body{font-family:'Onest',-apple-system,sans-serif;background:#f2f5fa;color:#0b1220;margin:0;padding:24px 16px}"
  <> ".brand{display:inline-flex;align-items:center;gap:10px;text-decoration:none;margin-bottom:14px}"
  <> ".brand-word{font-size:21px;font-weight:800;letter-spacing:-0.03em;color:#fff}.brand-word span{color:#38bdf8}"
  <> ".wrap{max-width:980px;margin:0 auto}"
  <> ".hero{background:linear-gradient(135deg,#0f172a,#1e3a8a);color:#fff;padding:26px;border-radius:16px;margin-bottom:20px}"
  <> ".hero h1{margin:0 0 8px;font-size:26px}.hero p{margin:0 0 14px;color:#cbd5e1;line-height:1.5}"
  <> ".cta{display:inline-block;background:#059669;color:#fff;text-decoration:none;padding:10px 16px;border-radius:9px;font-weight:700}"
  <> ".grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:16px}"
  <> ".card{background:#fff;border:1px solid #e2e8f0;border-radius:12px;padding:15px;margin-bottom:10px}"
  <> ".row{display:flex;justify-content:space-between;gap:10px;align-items:center;flex-wrap:wrap}"
  <> ".price{font-weight:800;color:#0f172a}.muted{color:#64748b;font-size:13px;margin:6px 0 0}"
  <> ".badge{background:#ecfdf5;color:#047857;border:1px solid #a7f3d0;padding:3px 9px;border-radius:999px;font-size:12px;font-weight:600}"
  <> ".note{background:#eff6ff;border:1px solid #bfdbfe;color:#1e40af;padding:12px 14px;border-radius:10px;font-size:13px;margin-bottom:18px}"
  <> ".pills{display:flex;flex-wrap:wrap;gap:8px;margin-top:20px}"
  <> ".pill{background:#fff;border:1px solid #cbd5e1;color:#334155;text-decoration:none;padding:6px 11px;border-radius:999px;font-size:12px;font-weight:600}"
  <> "</style></head><body><div class=\"wrap\">"
  <> "<section class=\"hero\">"
  <> "<a class=\"brand\" href=\"/\">"
  <> "<svg width=\"32\" height=\"32\" viewBox=\"0 0 40 40\" fill=\"none\"><rect width=\"40\" height=\"40\" rx=\"10\" fill=\"#2563eb\"/><path d=\"M20 8.5L30.5 14.3V25.7L20 31.5L9.5 25.7V14.3L20 8.5Z\" stroke=\"#fff\" stroke-width=\"2.2\" stroke-linejoin=\"round\"/><path d=\"M9.5 14.3L20 20.1L30.5 14.3M20 20.1V31.5\" stroke=\"#93c5fd\" stroke-width=\"2\"/><path d=\"M23.2 21.8L27.4 19.5M27.4 19.5L26.5 23.4M27.4 19.5L23.9 18.4\" stroke=\"#34d399\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"
  <> "<span class=\"brand-word\">gruz<span>.com</span></span></a>"
  <> "<h1>"
  <> escape_html(meta.title)
  <> "</h1><p>"
  <> escape_html(meta.description)
  <> "</p><a class=\"cta\" href=\"/\">Разместить груз или найти машину &rarr;</a></section>"
  <> "<div class=\"note\"><strong>Особенности направления:</strong> "
  <> escape_html(meta.border_note)
  <> "</div>"
  <> "<div class=\"grid\"><div><h2>Актуальные грузы</h2>"
  <> case cargo_cards == "" {
    True ->
      "<div class=\"card\">Новые заявки появляются ежедневно. Войдите, чтобы опубликовать груз.</div>"
    False -> cargo_cards
  }
  <> "</div><div><h2>Свободный транспорт</h2>"
  <> case truck_cards == "" {
    True ->
      "<div class=\"card\">Проверенные перевозчики готовы к откликам.</div>"
    False -> truck_cards
  }
  <> "</div></div>"
  <> "<section style=\"margin-top:24px\"><h3>Другие направления gruz.com</h3><div class=\"pills\">"
  <> nav_links
  <> "</div></section></div></body></html>"
}

pub fn render_sitemap(base_url: String) -> String {
  let urls =
    all_corridors()
    |> list.map(fn(c) {
      "  <url><loc>"
      <> escape_html(base_url)
      <> "/routes/"
      <> c.slug
      <> "</loc></url>\n"
    })
    |> string.concat

  "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
  <> "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n"
  <> "  <url><loc>"
  <> escape_html(base_url)
  <> "/</loc></url>\n"
  <> urls
  <> "</urlset>\n"
}

pub fn render_robots(base_url: String) -> String {
  "User-agent: *\nAllow: /\nSitemap: " <> base_url <> "/sitemap.xml\n"
}

fn escape_html(input: String) -> String {
  input
  |> string.replace("&", "&amp;")
  |> string.replace("<", "&lt;")
  |> string.replace(">", "&gt;")
  |> string.replace("\"", "&quot;")
}
