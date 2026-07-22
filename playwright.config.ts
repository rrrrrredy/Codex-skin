import { defineConfig, devices } from "@playwright/test";

export default defineConfig({
  testDir: "./tests/e2e",
  outputDir: "./tmp/playwright-artifacts",
  fullyParallel: true,
  // This project deliberately does not depend on GitHub Actions, so the local
  // release gate must reject focused tests too.
  forbidOnly: true,
  retries: process.env.CI ? 2 : 0,
  // The formal theme contract drives 75 native controls per platform branch.
  // Two workers keep Vite navigation and interaction timing deterministic on
  // ordinary developer machines without weakening the 30 second test timeout.
  workers: 2,
  reporter: "list",
  use: {
    baseURL: "http://127.0.0.1:4176",
    trace: "retain-on-failure",
    screenshot: "only-on-failure",
  },
  webServer: {
    command: "pnpm dev",
    url: "http://127.0.0.1:4176",
    reuseExistingServer: false,
  },
  projects: [
    {
      name: "chromium-desktop",
      use: {
        ...devices["Desktop Chrome"],
        viewport: { width: 1448, height: 1085 },
        deviceScaleFactor: 1,
      },
    },
    {
      name: "chromium-narrow",
      use: {
        ...devices["Desktop Chrome"],
        viewport: { width: 900, height: 768 },
        deviceScaleFactor: 1,
      },
    },
  ],
});
