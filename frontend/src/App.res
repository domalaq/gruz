// Sprint 0 Web SPA shell — ReScript + React consuming @gruz/client-shared & Gleam API

type fetchState<'a> =
  | Loading
  | Loaded('a)
  | Failed(string)

@val external fetch: string => promise<{..}> = "fetch"

@react.component
let make = () => {
  let (cargosState, setCargosState) = React.useState(() => Loading)

  React.useEffect0(() => {
    let load = async () => {
      try {
        let resp = await fetch("/api/v1/cargos")
        let text: string = await resp["text"]()
        let items = Schemas.parseCargoListJson(text)
        setCargosState(_ => Loaded(items))
      } catch {
      | _ => setCargosState(_ => Failed("Запустите Gleam backend (make backend-run) на :4000"))
      }
    }
    let _ = load()
    None
  })

  <div className="app-wrap">
    <header className="header">
      <div>
        <h1> {React.string("ГРУЗ.КОМ")} </h1>
        <p className="muted">
          {React.string("Sprint 0 • Gleam (BEAM) + ReScript + PostgreSQL 18")}
        </p>
      </div>
      <span className="badge"> {React.string("✓ Типобезопасный монорепозиторий")} </span>
    </header>

    <section>
      <h2 style={{marginBottom: "12px", fontSize: "16px"}}>
        {React.string("Биржа грузов (live из Gleam API /api/v1/cargos)")}
      </h2>
      {switch cargosState {
      | Loading => <div className="card"> {React.string("Загрузка заявок...")} </div>
      | Failed(msg) => <div className="card"> {React.string(msg)} </div>
      | Loaded(items) =>
        items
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
          </article>
        )
        ->React.array
      }}
    </section>
  </div>
}
