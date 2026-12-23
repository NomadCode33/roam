import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: 'tests/e2e',
  workers: 1,
  use: { baseURL: 'http://localhost:3000', trace: 'retain-on-failure' },
  webServer: {
    command: 'npm run build && npm run start',
    url: 'http://localhost:3000/login',
    reuseExistingServer: false,
    timeout: 180_000,
  },
});
import { execSync } from 'node:child_process';
import { createClient } from '@supabase/supabase-js';
import { expect } from '@playwright/test';

export const admin = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY);
export const PASSWORD = 'e2e-long-password-1';
export const newEmail = () => `e2e-${Date.now()}@example.com`;
export const resetLimits = () => execSync('docker exec roam-redis redis-cli FLUSHALL');
export const captchaReady = (page) =>
  expect(page.locator('[name="cf-turnstile-response"]')).toHaveValue(/.+/);

export async function mailLink(email) {
  const base = 'http://127.0.0.1:54324/api/v1';
  let id;
  await expect.poll(async () => {
    const r = await (await fetch(`${base}/search?query=${encodeURIComponent('to:' + email)}`)).json();
    id = r.messages?.[0]?.ID;
    return Boolean(id);
  }, { timeout: 15_000 }).toBe(true);
  const msg = await (await fetch(`${base}/message/${id}`)).json();
  const link = msg.HTML.match(/href="([^"]*\/auth\/v1\/verify[^"]*)"/)?.[1];
  if (!link) throw new Error('no auth link in email');
  return link.replaceAll('&amp;', '&');
}