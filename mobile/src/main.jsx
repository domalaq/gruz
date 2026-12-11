import React from "react";
import { createRoot } from "react-dom/client";
import { make as DriverApp } from "./DriverApp.res.mjs";

createRoot(document.getElementById("root")).render(
  React.createElement(
    "div",
    { className: "device-stage" },
    React.createElement("div", { className: "phone-frame" }, React.createElement(DriverApp, null)),
  ),
);
