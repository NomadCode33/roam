import { test, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';

for (const scheme of ['light', 'dark']) {
  for (const path of ['/', '/login', '/signup', '/forgot-password', '/privacy', '/terms']) {
    test(`axe ${scheme} ${path}`, async ({ page }) => {
      await page.emulateMedia({ colorScheme: scheme });
      await page.goto(path);
      const { violations } = await new AxeBuilder({ page }).exclude('iframe').analyze();
      expect(violations.filter((v) => ['serious', 'critical'].includes(v.impact))).toEqual([]);
    });
  }
}