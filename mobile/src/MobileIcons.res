// Crisp SVG icon set & `gruz.com` mobile logo mark for the Driver Mobile App.
// Zero emojis — works in Web Preview and with react-native-svg on iOS/Android.

module BrandLogo = {
  @react.component
  let make = (~subtitle: string) => {
    <div style={{display: "inline-flex", alignItems: "center", gap: "10px"}}>
      <svg
        width="30"
        height="30"
        viewBox="0 0 40 40"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        ariaHidden={true}>
        <defs>
          <linearGradient id="gruzMobGrad" x1="0" y1="0" x2="40" y2="40" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#1e293b" />
            <stop offset="100%" stopColor="#2563eb" />
          </linearGradient>
        </defs>
        <rect width="40" height="40" rx="10" fill="url(#gruzMobGrad)" />
        <path
          d="M20 8.5L30.5 14.3V25.7L20 31.5L9.5 25.7V14.3L20 8.5Z"
          stroke="#ffffff"
          strokeWidth="2.1"
          strokeLinejoin="round"
        />
        <path d="M9.5 14.3L20 20.1L30.5 14.3" stroke="#93c5fd" strokeWidth="1.9" strokeLinejoin="round" />
        <path d="M20 20.1V31.5" stroke="#93c5fd" strokeWidth="1.9" strokeLinecap="round" />
        <path
          d="M23.2 21.8L27.4 19.5M27.4 19.5L26.5 23.4M27.4 19.5L23.9 18.4"
          stroke="#34d399"
          strokeWidth="2.1"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      </svg>
      <div style={{display: "flex", flexDirection: "column", lineHeight: "1.1"}}>
        <div style={{display: "inline-flex", alignItems: "center", gap: "6px"}}>
          <span
            style={{
              fontSize: "17px",
              fontWeight: "800",
              letterSpacing: "-0.03em",
              color: "#ffffff",
            }}>
            {React.string("gruz")}
            <span style={{color: "#38bdf8"}}> {React.string(".com")} </span>
          </span>
          <span
            style={{
              fontSize: "10px",
              fontWeight: "700",
              textTransform: "uppercase",
              letterSpacing: "0.04em",
              backgroundColor: "#1e293b",
              color: "#93c5fd",
              padding: "2px 6px",
              borderRadius: "6px",
              border: "1px solid #334155",
            }}>
            {React.string("Driver")}
          </span>
        </div>
        <span style={{fontSize: "11px", color: "#94a3b8", marginTop: "3px"}}>
          {React.string(subtitle)}
        </span>
      </div>
    </div>
  }
}

module Icon = {
  @react.component
  let make = (~name: string, ~size=15, ~color="currentColor") => {
    let s = Int.toString(size)
    <svg
      width={s}
      height={s}
      viewBox="0 0 24 24"
      fill="none"
      stroke={color}
      strokeWidth="1.95"
      strokeLinecap="round"
      strokeLinejoin="round"
      style={{flexShrink: "0", display: "inline-block", verticalAlign: "middle"}}
      ariaHidden={true}>
      {switch name {
      | "bell" =>
        <>
          <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9" />
          <path d="M13.73 21a2 2 0 0 1-3.46 0" />
        </>
      | "truck" =>
        <>
          <rect x="1" y="3" width="15" height="13" rx="1.5" />
          <polygon points="16 8 20 8 23 11 23 16 16 16 16 8" />
          <circle cx="5.5" cy="18.5" r="2.5" />
          <circle cx="18.5" cy="18.5" r="2.5" />
        </>
      | "message" =>
        <path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z" />
      | "shield-check" =>
        <>
          <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" />
          <polyline points="9 12 11 14 15 10" />
        </>
      | "compass" =>
        <>
          <circle cx="12" cy="12" r="10" />
          <polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76" />
        </>
      | "camera" =>
        <>
          <path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z" />
          <circle cx="12" cy="13" r="4" />
        </>
      | "phone" =>
        <path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72 12.84 12.84 0 0 0 .7 2.81 2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45 12.84 12.84 0 0 0 2.81.7A2 2 0 0 1 22 16.92z" />
      | "map" =>
        <>
          <polygon points="1 6 1 22 8 18 16 22 23 18 23 2 16 6 8 2 1 6" />
          <line x1="8" y1="2" x2="8" y2="18" />
          <line x1="16" y1="6" x2="16" y2="22" />
        </>
      | "map-pin" =>
        <>
          <path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z" />
          <circle cx="12" cy="10" r="3" />
        </>
      | "warehouse" =>
        <>
          <path d="M22 8.35V20a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V8.35A2 2 0 0 1 3.26 6.5l8-3.2a2 2 0 0 1 1.48 0l8 3.2A2 2 0 0 1 22 8.35Z" />
          <path d="M6 18h12" />
          <path d="M6 14h12" />
          <rect x="6" y="10" width="12" height="12" />
        </>
      | "gift" =>
        <>
          <polyline points="20 12 20 22 4 22 4 12" />
          <rect x="2" y="7" width="20" height="5" />
          <line x1="12" y1="22" x2="12" y2="7" />
          <path d="M12 7H7.5a2.5 2.5 0 0 1 0-5C11 2 12 7 12 7z" />
          <path d="M12 7h4.5a2.5 2.5 0 0 0 0-5C13 2 12 7 12 7z" />
        </>
      | "check" =>
        <polyline points="20 6 9 17 4 12" />
      | "star" =>
        <polygon
          points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"
          fill="currentColor"
        />
      | "external-link" =>
        <>
          <path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6" />
          <polyline points="15 3 21 3 21 9" />
          <line x1="10" y1="14" x2="21" y2="3" />
        </>
      | "logout" =>
        <>
          <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4" />
          <polyline points="16 17 21 12 16 7" />
          <line x1="21" y1="12" x2="9" y2="12" />
        </>
      | _ =>
        <circle cx="12" cy="12" r="9" />
      }}
    </svg>
  }
}
