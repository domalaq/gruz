// Shared strictly typed domain models mirroring contracts/openapi.yaml
// Used by both frontend/ (Web SPA) and mobile/ (React Native Driver App)

@unboxed
type paymentModel =
  | @as("SAFE") Safe
  | @as("FREE") Free

@unboxed
type verificationStatus =
  | @as("unverified") Unverified
  | @as("documents_uploaded") DocumentsUploaded
  | @as("under_review") UnderReview
  | @as("verified") Verified
  | @as("update_required") UpdateRequired
  | @as("suspended") Suspended
  | @as("rejected") Rejected

@unboxed
type shipmentStage =
  | @as("created") Created
  | @as("carrier_found") CarrierFound
  | @as("agreed") Agreed
  | @as("docs_in_progress") DocsInProgress
  | @as("truck_assigned") TruckAssigned
  | @as("arrived_loading") ArrivedLoading
  | @as("loaded") Loaded
  | @as("departed") Departed
  | @as("border_crossing") BorderCrossing
  | @as("in_transit") InTransit
  | @as("arrived_unloading") ArrivedUnloading
  | @as("delivered") Delivered
  | @as("docs_closed") DocsClosed
  | @as("paid") Paid

type cargoSummary = {
  id: string,
  code: string,
  origin_city: string,
  destination_city: string,
  corridor: string,
  cargo_name: string,
  weight_tons: float,
  body_type: string,
  price_kzt: int,
  payment_model: paymentModel,
  shipper_name: string,
  shipper_verification: verificationStatus,
  is_backhaul: bool,
}

type shipmentSummary = {
  id: string,
  code: string,
  origin_city: string,
  destination_city: string,
  stage: shipmentStage,
  payment_model: paymentModel,
  agreed_price_kzt: int,
  platform_fee_kzt: int,
  carrier_payout_kzt: int,
  gps_sharing_enabled: bool,
}

let stageLabelRu = (stage: shipmentStage): string =>
  switch stage {
  | Created => "Заявка создана"
  | CarrierFound => "Перевозчик найден"
  | Agreed => "Перевозка согласована"
  | DocsInProgress => "Документы оформляются"
  | TruckAssigned => "Машина назначена"
  | ArrivedLoading => "Прибыла на загрузку"
  | Loaded => "Загрузка завершена"
  | Departed => "Машина выехала"
  | BorderCrossing => "Проходит границу"
  | InTransit => "В пути"
  | ArrivedUnloading => "Прибыла на выгрузку"
  | Delivered => "Доставка подтверждена"
  | DocsClosed => "Документы закрыты"
  | Paid => "Расчёт завершён"
  }

let verificationLabelRu = (status: verificationStatus): string =>
  switch status {
  | Unverified => "Не проверен"
  | DocumentsUploaded => "Документы загружены"
  | UnderReview => "Проверяется"
  | Verified => "Проверен"
  | UpdateRequired => "Требуется обновление"
  | Suspended => "Проверка приостановлена"
  | Rejected => "Отклонён"
  }

let formatKzt = (amount: int): string => {
  let str = Int.toString(amount)
  str ++ " ₸"
}
