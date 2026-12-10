// Typst template for auto-generated «Договор-заявка на перевозку» (Spec Section 6.1)
// Render with: typst compile --input data='...' infra/typst/contract_order.typ output.pdf

#set page(paper: "a4", margin: 20mm)
#set text(font: "DejaVu Sans", size: 10pt, lang: "ru")

#let data = json(bytes(sys.inputs.at("data", default: "{}")))

#align(center)[
  #text(size: 14pt, weight: "bold")[ДОГОВОР-ЗАЯВКА НА ОРГАНИЗАЦИЮ ГРУЗОПЕРЕВОЗКИ] \
  #text(size: 11pt)[№ #data.at("doc_number", default: "GRZ-0001") от #data.at("date", default: "2026-12-10")]
]

#v(8pt)
*Платформа:* ГРУЗ.КОМ — цифровая логистическая платформа (Республика Казахстан). \
*Код рейса:* #data.at("shipment_code", default: "GRZ-2026-0001") \
*Модель расчёта:* #data.at("payment_model", default: "SAFE")

#v(8pt)
#table(
  columns: (1fr, 1fr),
  inset: 8pt,
  [*ЗАКАЗЧИК* \ #data.at("shipper_name", default: "—") \ БИН/ИИН: #data.at("shipper_bin", default: "—")],
  [*ПЕРЕВОЗЧИК* \ #data.at("carrier_name", default: "—") \ БИН/ИИН: #data.at("carrier_bin", default: "—")],
)

#v(8pt)
#table(
  columns: (auto, 1fr),
  inset: 7pt,
  [*Маршрут*], [#data.at("origin_city", default: "—") → #data.at("destination_city", default: "—")],
  [*Согласованная стоимость*], [#data.at("agreed_price_kzt", default: "0") тенге],
  [*Комиссия платформы*], [#data.at("platform_fee_kzt", default: "0") тенге],
  [*К выплате перевозчику*], [#data.at("carrier_payout_kzt", default: "0") тенге],
)

#v(12pt)
Настоящий электронный документ сформирован автоматически на платформе «Груз.ком»,
подписывается ЭЦП сторон и подлежит хранению в электронном архиве не менее 5 лет.
