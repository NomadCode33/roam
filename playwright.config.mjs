import { defineConfig } from '@playwright/test';

if (!process.env.NEXT_PUBLIC_SUPABASE_URL?.startsWith('http://127.0.0.1')) {
  throw new Error('Local database only. Run: npm run test:e2e');
}

export default defineConfig({
  testDir: 'tests/e2e',
  workers: 1,
  timeout: 60_000,               // whole test (default 30 s)
  expect: { timeout: 10_000 },   // each expect (default 5 s)
  use: {
    baseURL: 'http://localhost:3000',
    trace: 'retain-on-failure',
    channel: process.env.CI ? undefined : 'chrome',
  },
  webServer: {
    command: 'npm run build && npm run start',
    url: 'http://localhost:3000/login',
    reuseExistingServer: false,
    timeout: 180_000,
    stdout: 'pipe',
  },
});