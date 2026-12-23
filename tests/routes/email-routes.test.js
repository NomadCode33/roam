import { describe, it, expect, vi, beforeEach } from 'vitest';
import { POST as forgot } from '@/app/api/auth/forgot-password/route';
import { POST as resend } from '@/app/api/auth/resend/route';

const m = vi.hoisted(() => ({ send: vi.fn(), limit: vi.fn() }));
vi.mock('next/headers', () => ({
  cookies: async () => ({ getAll: () => [], set() {} }),
}));
vi.mock('@supabase/ssr', () => ({
  createServerClient: () => ({ auth: { resetPasswordForEmail: m.send, resend: m.send } }),
}));
vi.mock('@/lib/email-ratelimit', () => ({ checkEmailLimit: m.limit }));
vi.mock('@sentry/nextjs', () => ({ captureException: vi.fn() }));

beforeEach(() => {
  vi.spyOn(console, 'log').mockImplementation(() => {});
  m.limit.mockResolvedValue({ allowed: true, retryAfterSeconds: 0 });
  m.send.mockResolvedValue({ error: null });
});

describe.each([['forgot-password', forgot], ['resend', resend]])('%s', (name, POST) => {
  const call = (email = 'a@example.com') => POST(new Request(`http://localhost/api/auth/${name}`, {
    method: 'POST',
    body: JSON.stringify({ email }),
  }));

  it('control: succeeds', async () => expect((await call()).status).toBe(200));

  it('rejects a bad email', async () => {
    const res = await call('nope');
    expect([res.status, (await res.json()).code]).toEqual([400, 'invalid_email']);
  });

  it.each([
    [{ code: 'captcha_failed' }, 400, 'captcha_failed'],
    [{ code: 'unexpected_failure' }, 503, 'email_send_failed'],
  ])('%o -> %i', async (error, status, code) => {
    m.send.mockResolvedValue({ error });
    const res = await call();
    expect([res.status, (await res.json()).code]).toEqual([status, code]);
  });

  it('email limit -> 429', async () => {
    m.limit.mockResolvedValue({ allowed: false, retryAfterSeconds: 60 });
    const res = await call();
    expect([res.status, (await res.json()).code]).toEqual([429, 'email_rate_limited']);
    expect(m.send).not.toHaveBeenCalled();
  });
});