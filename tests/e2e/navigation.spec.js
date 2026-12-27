import { test, expect } from '@playwright/test';

const current = (page, name) =>
  expect(page.getByRole('button', { name })).toHaveAttribute('aria-current', 'true');

test('cookie banner: first visit, decline, reload', async ({ page }) => {
  await page.goto('/');
  const banner = page.getByRole('region', { name: 'Cookie consent' });
  await banner.getByRole('button', { name: 'Decline' }).click();
  await expect(banner).toBeHidden();
  await expect(page.locator('#main-content')).toBeFocused();
  await page.reload();
  await expect(banner).toBeHidden();
});

test('dev log: tab follows the URL, including Back', async ({ page }) => {
  await page.goto('/dev-log?tab=bugs');
  await current(page, /Bug Log/);
  await page.getByRole('button', { name: /Tech Stack/ }).click();
  await expect(page).toHaveURL(/tab=stack/);
  await current(page, /Tech Stack/);
  await page.goBack();
  await current(page, /Bug Log/);
});
test('legal pages show no literal entities', async ({ page }) => {
  for (const path of ['/privacy', '/terms']) {
    await page.goto(path);
    await expect(page.locator('body')).not.toContainText(/&(apos|quot|rsquo);/);
  }
});

test('focus restarts at the top after following a link', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('contentinfo').getByRole('link', { name: 'Privacy' }).click();
  await expect(page).toHaveURL(/\/privacy/);
  await expect(page.locator('#route-start')).toBeFocused();
  await page.keyboard.press('Tab');
  await expect(page.getByRole('link', { name: 'Skip to main content' })).toBeFocused();
});

test('logo on / scrolls back to the top', async ({ page }) => {
  await page.goto('/');
  await page.evaluate(() => window.scrollTo({ top: document.body.scrollHeight, behavior: 'instant' }));
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBeGreaterThan(0);
  await page.locator('.site-nav-logo').dispatchEvent('click');
  await expect.poll(() => page.evaluate(() => window.scrollY)).toBe(0);
});

test('each dev log tab opens at its top', async ({ page }) => {
  await page.goto('/dev-log?tab=progression');
  const main = page.locator('.dn-main');
  await main.evaluate((el) => el.scrollTo({ top: 600, behavior: 'instant' }));
  await page.getByRole('button', { name: /Bug Log/ }).click();
  await expect(page).toHaveURL(/tab=bugs/);
  await expect.poll(() => main.evaluate((el) => el.scrollTop)).toBe(0);
});
