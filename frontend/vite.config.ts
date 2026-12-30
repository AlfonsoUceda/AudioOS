import react from "@vitejs/plugin-react";
import { defineConfig } from "vitest/config";

// Keep the browser's Host header, so the signed file links the API returns stay on this origin.
const api = { target: process.env.AUDIOOS_API ?? "http://localhost:3000", changeOrigin: false };

export default defineConfig({
  plugins: [react()],
  // The API and its signed file links are reached through the same origin in development.
  server: { proxy: { "/api": api, "/rails": api } },
  // The page may load fonts only from its own address, so none may be written into the styles.
  build: { assetsInlineLimit: 0 },
  test: {
    environment: "jsdom",
    include: ["src/**/*.test.{ts,tsx}"],
    restoreMocks: true,
    unstubGlobals: true,
  },
});
