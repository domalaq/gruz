import path from "node:path";
import { fileURLToPath } from "node:url";
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

const __dirname = path.dirname(fileURLToPath(import.meta.url));

export default defineConfig({
  plugins: [react()],
  resolve: {
    alias: {
      "react-native": path.resolve(__dirname, "src/rn-web-shim.jsx"),
    },
  },
  server: {
    port: 5174,
    proxy: {
      "/api": "http://localhost:4000",
      "/health": "http://localhost:4000",
      "/ws": {
        target: "ws://localhost:4000",
        ws: true,
      },
    },
  },
});
