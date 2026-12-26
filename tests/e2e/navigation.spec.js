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
