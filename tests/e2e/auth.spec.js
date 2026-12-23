import { test, expect } from '@playwright/test';
import { admin, PASSWORD, newEmail, resetLimits, captchaReady, mailLink } from './helpers';

test.beforeEach(() => resetLimits());

async function makeUser() {
  const email = newEmail();
  const { error } = await admin.auth.admin.createUser({ email, password: PASSWORD, email_confirm: true });
  if (error) throw error;
  return email;
}

async function login(page, email, password) {
  await page.goto('/login');
  await page.getByLabel('Email').fill(email);
  await page.getByLabel('Password', { exact: true }).fill(password);
  await captchaReady(page);
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
}

async function fillSignup(page, email) {
  await page.goto('/signup');
  await page.getByLabel('Email').fill(email);
  await page.getByLabel('Password', { exact: true }).fill(PASSWORD);
  await page.locator('#dob-month').selectOption('1');
  await page.locator('#dob-day').selectOption('1');
  await page.locator('#dob-year').selectOption('1990');
  await page.locator('#tosgate').check();
  await captchaReady(page);
  await page.getByRole('button', { name: 'Create account' }).click();
}

test('signup, confirm, land', async ({ page }) => {
  const email = newEmail();
  await fillSignup(page, email);
  await expect(page).toHaveURL(/check-email/);
  await page.goto(await mailLink(email));
  await expect(page).toHaveURL('http://localhost:3000/');
});

test('wrong password is refused (control)', async ({ page }) => {
  await login(page, await makeUser(), 'wrong-password-1');
  await expect(page.getByText('Incorrect email or password.').first()).toBeVisible();
});

test('unfinished account is sent to the age gate', async ({ page }) => {
  await login(page, await makeUser(), PASSWORD);
  await expect(page).toHaveURL('http://localhost:3000/');
  await page.goto('/dashboard');
  await expect(page).toHaveURL(/age-gate/);
});

test('forgot and reset password', async ({ page }) => {
  const email = await makeUser();
  await page.goto('/forgot-password');
  await page.getByLabel('Email').fill(email);
  await captchaReady(page);
  await page.getByRole('button', { name: 'Send reset link' }).click();
  await page.goto(await mailLink(email));
  await page.getByLabel('New password', { exact: true }).fill('a-brand-new-password-2');
  await page.getByLabel('Confirm new password').fill('a-brand-new-password-2');
  await page.getByRole('button', { name: 'Update password' }).click();
  await expect(page).toHaveURL(/login/);
});

test('signups closed shows the refusal', async ({ page }) => {
  await page.route('**/api/auth/signup', (route) => route.fulfill({
    status: 403, json: { code: 'signup_disabled', error: 'Sign-ups are closed right now. Please check back soon.' },
  }));
  await fillSignup(page, newEmail());
  await expect(page.getByText('Sign-ups are closed').first()).toBeVisible();
});