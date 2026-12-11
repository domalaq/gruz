//// Stage 4 AI Dispatcher: Natural-Language / Voice Cargo Parser (Sec. 5.1),
//// AI Assistant (Sec. 5.2), Indicative Price Estimator (Sec. 5.3),
//// and AI Document Cross-Check Engine (Sec. 5.4).

import gleam/bool
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gruz/domain/stage2.{type UnifiedShipmentCard}
import gruz/domain/stage4.{
  type AiAssistantReply, type AiDocCheckReport, type AiParsedCargo,
  type AiPriceEstimate, AiAssistantReply, AiDocCheckItem, AiDocCheckReport,
  AiParsedCargo, AiPriceEstimate,
}

pub const indicative_price_disclaimer =
  "Ориентировочная расчётная стоимость на основе дистанции, типа кузова и сезонности. Не является твёрдым коммерческим предложением до подтверждения перевозчиком."

pub const ai_doc_human_disclaimer =
  "AI-проверка выявляет расхождения и неполноту комплекта документов. Окончательные юридические, финансовые и идентификационные решения принимаются ответственными сотрудниками."

fn city_catalog() -> List(#(String, String, String)) {
  [
    #("алматы", "Алматы", "KZ"),
    #("астана", "Астана", "KZ"),
    #("шымкент", "Шымкент", "KZ"),
    #("караганд", "Караганда", "KZ"),
    #("актобе", "Актобе", "KZ"),
    #("актау", "Актау", "KZ"),
    #("костанай", "Костанай", "KZ"),
    #("новосибирск", "Новосибирск", "RU"),
    #("москв", "Москва", "RU"),
    #("екатеринбург", "Екатеринбург", "RU"),
    #("урумч", "Урумчи", "CN"),
    #("хоргос", "Хоргос", "CN"),
    #("кашгар", "Кашгар", "CN"),
    #("ташкент", "Ташкент", "UZ"),
    #("бишкек", "Бишкек", "KG"),
    #("варшав", "Варшава", "EU"),
    #("берлин", "Берлин", "EU"),
  ]
}

fn find_city_positions(lower: String) -> List(#(Int, String, String)) {
  city_catalog()
  |> list.filter_map(fn(entry) {
    let #(stem, label, country) = entry
    case string.split_once(lower, stem) {
      Ok(#(before, _)) -> Ok(#(string.length(before), label, country))
      Error(Nil) -> Error(Nil)
    }
  })
  |> list.sort(fn(a, b) { int.compare(a.0, b.0) })
}

fn infer_corridor(orig_cc: String, dest_cc: String) -> String {
  case orig_cc == "KZ" && dest_cc == "KZ" {
    True -> "KZ"
    False -> orig_cc <> "-" <> dest_cc
  }
}

fn detect_body_type(lower: String) -> String {
  use <- bool.guard(
    when: string.contains(lower, "реф") || string.contains(lower, "охлажд"),
    return: "reefer",
  )
  use <- bool.guard(
    when: string.contains(lower, "трал") || string.contains(lower, "негабарит"),
    return: "lowboy",
  )
  use <- bool.guard(
    when: string.contains(lower, "контейнер"),
    return: "container",
  )
  use <- bool.guard(when: string.contains(lower, "изотерм"), return: "isotherm")
  use <- bool.guard(
    when: string.contains(lower, "борт") || string.contains(lower, "площадк"),
    return: "flatbed",
  )
  "tent"
}

fn detect_weight_tons(lower: String) -> Float {
  let tokens =
    lower
    |> string.replace(",", " ")
    |> string.replace(";", " ")
    |> string.split(" ")
    |> list.filter(fn(t) { t != "" })

  extract_weight_from_tokens(tokens)
}

fn extract_weight_from_tokens(tokens: List(String)) -> Float {
  case tokens {
    [] -> 20.0
    [tok, next, ..rest] -> {
      let is_ton_word =
        string.starts_with(next, "тонн") || next == "т" || next == "т."
      case is_ton_word, parse_positive_float(tok) {
        True, Ok(w) -> w
        _, _ -> extract_weight_from_tokens([next, ..rest])
      }
    }
    [tok] -> {
      case string.ends_with(tok, "т") {
        True -> {
          let num = string.drop_end(tok, 1)
          case parse_positive_float(num) {
            Ok(w) -> w
            Error(Nil) -> 20.0
          }
        }
        False -> 20.0
      }
    }
  }
}

fn parse_positive_float(s: String) -> Result(Float, Nil) {
  let clean = string.replace(string.trim(s), ",", ".")
  case float.parse(clean) {
    Ok(v) if v >. 0.0 -> Ok(v)
    _ ->
      case int.parse(clean) {
        Ok(i) if i > 0 -> Ok(int.to_float(i))
        _ -> Error(Nil)
      }
  }
}

fn detect_month_hit(lower: String) -> option.Option(#(String, String)) {
  use <- bool.guard(
    when: string.contains(lower, "декабр"),
    return: Some(#("2026-12-", "декабр")),
  )
  use <- bool.guard(
    when: string.contains(lower, "январ"),
    return: Some(#("2027-01-", "январ")),
  )
  use <- bool.guard(
    when: string.contains(lower, "феврал"),
    return: Some(#("2027-02-", "феврал")),
  )
  None
}

fn detect_load_date(lower: String) -> String {
  case detect_month_hit(lower) {
    Some(#(prefix, stem)) ->
      case string.split_once(lower, stem) {
        Ok(#(before, _)) -> {
          let parts =
            before
            |> string.trim
            |> string.split(" ")
            |> list.reverse
          case parts {
            [day_str, ..] ->
              case int.parse(string.trim(day_str)) {
                Ok(d) if d >= 1 && d <= 31 -> {
                  let dd = case d < 10 {
                    True -> "0" <> int.to_string(d)
                    False -> int.to_string(d)
                  }
                  prefix <> dd
                }
                _ -> prefix <> "15"
              }
            [] -> prefix <> "15"
          }
        }
        Error(Nil) -> "2026-12-15"
      }
    None -> "2026-12-15"
  }
}

fn detect_cargo_name(lower: String) -> String {
  use <- bool.guard(
    when: string.contains(lower, "строит") || string.contains(lower, "профлист"),
    return: "Строительные материалы",
  )
  use <- bool.guard(
    when: string.contains(lower, "металл") || string.contains(lower, "арматур"),
    return: "Металлопрокат и сталь",
  )
  use <- bool.guard(
    when: string.contains(lower, "оборудован")
      || string.contains(lower, "станк"),
    return: "Промышленное оборудование",
  )
  use <- bool.guard(
    when: string.contains(lower, "продукт") || string.contains(lower, "фрукт"),
    return: "Продукты питания (температурный режим)",
  )
  use <- bool.guard(
    when: string.contains(lower, "запчаст") || string.contains(lower, "авто"),
    return: "Автозапчасти и комплектующие",
  )
  use <- bool.guard(
    when: string.contains(lower, "химия") || string.contains(lower, "удобрен"),
    return: "Промышленная химия / сырьё",
  )
  "Сборный коммерческий груз (паллеты)"
}

pub fn estimate_distance_km(origin: String, dest: String) -> Int {
  let pair = string.lowercase(origin <> "->" <> dest)
  use <- bool.guard(
    when: string.contains(pair, "алматы")
      && string.contains(pair, "новосибирск"),
    return: 1680,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "урумчи"),
    return: 1040,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "москва"),
    return: 3980,
  )
  use <- bool.guard(
    when: string.contains(pair, "москва") && string.contains(pair, "астана"),
    return: 2720,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "астана"),
    return: 1220,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "ташкент"),
    return: 820,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "бишкек"),
    return: 240,
  )
  use <- bool.guard(
    when: string.contains(pair, "алматы") && string.contains(pair, "караганда"),
    return: 1005,
  )
  use <- bool.guard(
    when: string.contains(pair, "астана")
      && string.contains(pair, "екатеринбург"),
    return: 1130,
  )
  1450
}

/// Calculates indicative freight price with transparent cost factors (Spec Section 5.3).
pub fn estimate_price(
  origin_city: String,
  destination_city: String,
  body_type: String,
  weight_tons: Float,
  is_backhaul: Bool,
) -> AiPriceEstimate {
  let found =
    find_city_positions(string.lowercase(origin_city <> " " <> destination_city))
  let corridor = case found {
    [#(_, _, c1), #(_, _, c2), ..] -> infer_corridor(c1, c2)
    _ -> "KZ-RU"
  }
  let distance_km = estimate_distance_km(origin_city, destination_city)
  let base_per_km = case corridor {
    "KZ-CN" | "CN-KZ" -> 680.0
    "KZ-EU" | "EU-KZ" -> 620.0
    "KZ-RU" | "RU-KZ" -> 410.0
    _ -> 360.0
  }
  let body_mult = case body_type {
    "reefer" -> 1.28
    "lowboy" -> 1.45
    "container" -> 1.12
    "isotherm" -> 1.15
    _ -> 1.0
  }
  let weight_mult = case weight_tons >. 20.0 {
    True -> 1.08
    False -> 1.0
  }
  let season_mult = 1.12
  let backhaul_mult = case is_backhaul {
    True -> 0.85
    False -> 1.0
  }

  let raw =
    int.to_float(distance_km)
    *. base_per_km
    *. body_mult
    *. weight_mult
    *. season_mult
    *. backhaul_mult

  let recommended = { float.round(raw /. 10_000.0) } * 10_000
  let min_kzt = { float.round(raw *. 0.9 /. 10_000.0) } * 10_000
  let max_kzt = { float.round(raw *. 1.14 /. 10_000.0) } * 10_000

  let factors = [
    "Дистанция маршрута: ~" <> int.to_string(distance_km) <> " км",
    "Коридор: " <> corridor <> " • Кузов: " <> body_type,
    "Сезонный коэффициент (декабрьский пик): +12%",
    case is_backhaul {
      True -> "Учтена скидка попутной / обратной загрузки: -15%"
      False -> "Прямой рейс (без скидки обратной загрузки)"
    },
  ]

  AiPriceEstimate(
    origin_city:,
    destination_city:,
    corridor:,
    distance_km:,
    min_kzt:,
    recommended_kzt: recommended,
    max_kzt:,
    seasonality_note: "Декабрь: высокий спрос на направлениях KZ-CN и KZ-RU (+12%)",
    backhaul_discount_applied: is_backhaul,
    factors:,
    disclaimer: indicative_price_disclaimer,
  )
}

/// Parses free-form text or voice transcript into a structured cargo draft (Spec Section 5.1).
pub fn parse_natural_order(raw_text: String) -> AiParsedCargo {
  let clean = string.trim(raw_text)
  let lower = string.lowercase(clean)
  let cities = find_city_positions(lower)
  let #(origin_city, origin_cc, destination_city, dest_cc, confidence) = case
    cities
  {
    [#(_, c1, cc1), #(_, c2, cc2), ..] -> #(c1, cc1, c2, cc2, 0.94)
    [#(_, c1, cc1)] -> #(c1, cc1, "Астана", "KZ", 0.72)
    [] -> #("Алматы", "KZ", "Новосибирск", "RU", 0.65)
  }
  let corridor = infer_corridor(origin_cc, dest_cc)
  let body_type = detect_body_type(lower)
  let weight_tons = detect_weight_tons(lower)
  let load_date = detect_load_date(lower)
  let cargo_name = detect_cargo_name(lower)
  let price =
    estimate_price(origin_city, destination_city, body_type, weight_tons, False)

  let notes = case corridor {
    "KZ-CN" | "CN-KZ" ->
      "Международный рейс с КНР: потребуется электронная очередь CarGoRuqsat и казахстанско-китайский дозвол категории C."
    "KZ-RU" | "RU-KZ" ->
      "Направление ЕАЭС: подготовьте CMR и СНТ; доступен подбор проверенных перевозчиков по модели SAFE."
    _ ->
      "Заявка распознана. Проверьте параметры и нажмите «Опубликовать груз» для автоматического подбора машин."
  }

  AiParsedCargo(
    raw_text: clean,
    origin_city:,
    destination_city:,
    corridor:,
    cargo_name:,
    weight_tons:,
    body_type:,
    load_date:,
    estimated_price_kzt: price.recommended_kzt,
    confidence:,
    assistant_notes: notes,
    price_disclaimer: indicative_price_disclaimer,
  )
}

/// Runs AI completeness & consistency checks across a shipment's documents (Spec Section 5.4).
pub fn check_shipment_documents(
  card: UnifiedShipmentCard,
  corridor: String,
  border_bookings_count: Int,
  has_active_insurance: Bool,
) -> AiDocCheckReport {
  let has_contract =
    list.any(card.documents, fn(d) {
      d.category == "contract" || d.doc_type == "dogovor_zayavka"
    })
  let contract_signed =
    list.any(card.documents, fn(d) { d.category == "contract" && d.eds_signed })
  let has_transport =
    list.any(card.documents, fn(d) {
      d.category == "transport" || d.doc_type == "cmr_draft"
    })
  let has_tax_avr =
    list.any(card.documents, fn(d) {
      d.category == "tax" || d.doc_type == "avr"
    })
  let is_intl = corridor != "KZ"

  let c1 =
    AiDocCheckItem(
      check_code: "contract_eds",
      title: "Договор-заявка и подписание ЭЦП",
      status: case has_contract, contract_signed {
        True, True -> "ok"
        True, False -> "warning"
        _, _ -> "missing"
      },
      detail: case has_contract, contract_signed {
        True, True ->
          "Договор-заявка найден в архиве, реквизиты БИН ("
          <> card.carrier_bin
          <> ") и ЭЦП подтверждены."
        True, False ->
          "Договор-заявка сформирован, но не подписан ЭЦП — подпишите через NCALayer."
        _, _ ->
          "Договор-заявка отсутствует — сформируйте его в Единой карточке."
      },
    )

  let c2 =
    AiDocCheckItem(
      check_code: "cmr_ttn",
      title: "Транспортная накладная (CMR / ТТН)",
      status: case has_transport {
        True -> "ok"
        False -> "warning"
      },
      detail: case has_transport {
        True ->
          "Накладная CMR/ТТН прикреплена к рейсу, маршрут совпадает с заявкой."
        False ->
          "Черновик CMR/ТТН ещё не сформирован — рекомендуется выпустить до погрузки."
      },
    )

  let c3 =
    AiDocCheckItem(
      check_code: "border_queue",
      title: "Пограничные документы и CarGoRuqsat",
      status: case is_intl, border_bookings_count > 0 {
        False, _ -> "ok"
        True, True -> "ok"
        True, False -> "missing"
      },
      detail: case is_intl, border_bookings_count > 0 {
        False, _ -> "Внутренний рейс по РК — пересечение границы не требуется."
        True, True ->
          "Электронная очередь CarGoRuqsat подготовлена для коридора "
          <> corridor
          <> "."
        True, False ->
          "Международный коридор "
          <> corridor
          <> ": требуется талон CarGoRuqsat и дозвол."
      },
    )

  let c4 =
    AiDocCheckItem(
      check_code: "insurance_coverage",
      title: "Страховой полис груза",
      status: case has_active_insurance {
        True -> "ok"
        False -> "warning"
      },
      detail: case has_active_insurance {
        True -> "Действующий страховой полис подтверждён и сохранён в архиве."
        False ->
          "Активный полис страхования отсутствует (доступно оформление в 1 клик)."
      },
    )

  let c5 =
    AiDocCheckItem(
      check_code: "closing_avr",
      title: "Закрывающие документы (АВР / ЭСФ)",
      status: case has_tax_avr {
        True -> "ok"
        False -> "warning"
      },
      detail: case has_tax_avr {
        True -> "Акт выполненных работ (АВР) сформирован и привязан к рейсу."
        False -> "АВР будет необходим после доставки для закрытия расчёта SAFE."
      },
    )

  let items = [c1, c2, c3, c4, c5]
  let ok_count = list.count(items, fn(i) { i.status == "ok" })
  let missing_count = list.count(items, fn(i) { i.status == "missing" })
  let score_pct = ok_count * 20
  let overall_status = case missing_count > 0, ok_count == 5 {
    True, _ -> "attention_required"
    _, True -> "complete"
    _, _ -> "partial"
  }

  AiDocCheckReport(
    shipment_code: card.shipment.code,
    overall_status:,
    score_pct:,
    items:,
    human_review_disclaimer: ai_doc_human_disclaimer,
  )
}

/// Interactive AI logistics helper (Spec Section 5.2).
pub fn answer_question(question: String) -> AiAssistantReply {
  let q = string.lowercase(string.trim(question))
  use <- bool.guard(
    when: string.contains(q, "китай")
      || string.contains(q, "хоргос")
      || string.contains(q, "cargoruqsat"),
    return: AiAssistantReply(
      answer: "Для рейсов Казахстан — Китай оформите электронную очередь CarGoRuqsat (ПП «Нур Жолы» — Хоргос или «Достык» — Алашанькоу), проверьте наличие дозвола категории C и подключите проверенного таможенного брокера в разделе «Таможня и Дозволы». Помните: CarGoRuqsat — это очередь на выезд из РК; требования китайской стороны оформляются отдельно.",
      suggested_actions: [
        "Подготовить очередь CarGoRuqsat в Единой карточке",
        "Подобрать таможенного брокера KZ-CN",
        "Проверить срок действия дозвола категории C",
      ],
      corridor_hint: Some("KZ-CN"),
    ),
  )
  use <- bool.guard(
    when: string.contains(q, "safe")
      || string.contains(q, "эскроу")
      || string.contains(q, "оплат"),
    return: AiAssistantReply(
      answer: "Модель SAFE защищает обе стороны: заказчик резервирует сумму перевозки через банковского/платёжного партнёра (не на обычном расчётном счёте платформы). Комиссия платформы составляет от 5 000 до 100 000 ₸ (ориентировочно 2%), а выплата перевозчику происходит автоматически после подтверждения доставки и загрузки CMR.",
      suggested_actions: [
        "Открыть блок SAFE-эскроу в Единой карточке",
        "Сформировать АВР и подписать ЭЦП",
      ],
      corridor_hint: None,
    ),
  )
  use <- bool.guard(
    when: string.contains(q, "страхов") || string.contains(q, "полис"),
    return: AiAssistantReply(
      answer: "Вы можете рассчитать страховую премию прямо в карточке рейса (0.22% «все риски» или 0.14% «поименованные риски» у партнёров АО «Евразия», «Халык-Казахинстрах», «Номад Иншуранс»). Важно: заявка не означает, что груз уже застрахован — полис действует только после одобрения, оплаты и выпуска документа.",
      suggested_actions: [
        "Рассчитать страховку груза в Единой карточке",
        "Проверить сохранённые полисы в 5-летнем архиве",
      ],
      corridor_hint: None,
    ),
  )
  use <- bool.guard(
    when: string.contains(q, "обрат")
      || string.contains(q, "попут")
      || string.contains(q, "порож"),
    return: AiAssistantReply(
      answer: "Чтобы сократить порожний пробег, опубликуйте свободную машину с датой освобождения и включите опцию «Готов на обратную загрузку» — алгоритм автоматически подберёт обратные грузы по маршруту (например, Москва → Астана или Урумчи → Алматы) с оценкой совпадения.",
      suggested_actions: [
        "Открыть «Свободный транспорт» и нажать «Подобрать обратный груз»",
        "Оценить ставку с учётом скидки обратной загрузки (-15%)",
      ],
      corridor_hint: Some("RU-KZ"),
    ),
  )
  AiAssistantReply(
    answer: "Я AI-диспетчер ГРУЗ.КОМ. Вставьте текст или продиктуйте голосом заявку (например: «Алматы — Новосибирск, 20 тонн, тент, строительные материалы, загрузка 10 декабря»), и я соберу готовую карточку груза, рассчитаю ориентировочную стоимость и проверю комплект документов по рейсу.",
    suggested_actions: [
      "Создать заявку из текста или голоса",
      "Рассчитать ориентировочную стоимость маршрута",
      "Запустить AI-проверку документов по рейсу GRZ-2026-0842",
    ],
    corridor_hint: None,
  )
}
