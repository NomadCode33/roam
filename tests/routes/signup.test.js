import { describe, it, expect, vi, beforeEach } from 'vitest';
import { POST } from '@/app/api/auth/signup/route';

const m = vi.hoisted(() => ({ signUp: vi.fn(), limit: vi.fn() }));
vi.mock('next/headers', () => ({
  cookies: async () => ({ has: () => false, getAll: () => [], set() {} }),
}));
vi.mock('@supabase/ssr', () => ({ createServerClient: () => ({ auth: { signUp: m.signUp } }) }));
vi.mock('@supabase/supabase-js', () => ({
  createClient: () => ({ from: () => ({ update: () => ({ eq: async () => ({ error: null }) }) }) }),
}));
vi.mock('@/lib/email-ratelimit', () => ({ checkEmailLimit: m.limit }));
vi.mock('@/lib/geo', () => ({ lookupCountryFromIp: async () => ({ countryCode: 'US', isEU: false }) }));
vi.mock('@sentry/nextjs', () => ({ captureException: vi.fn(), setUser: vi.fn() }));

const call = () => POST(new Request('http://localhost/api/auth/signup', {
  method: 'POST',
  body: JSON.stringify({ email: 'a@example.com', password: 'long-enough-1', dateOfBirth: '1990-01-01', tosAccepted: true }),
}));

beforeEach(() => {
  vi.spyOn(console, 'log').mockImplementation(() => {});
  m.limit.mockResolvedValue({ allowed: true, retryAfterSeconds: 0 });
  m.signUp.mockResolvedValue({ data: { user: { id: 'u1', identities: [{}] } }, error: null });
});

describe('POST /api/auth/signup', () => {
  it('control: succeeds', async () => expect((await call()).status).toBe(200));
  it.each([['signup_disabled', 403], ['captcha_failed', 400]])('%s -> %i', async (code, status) => {
    m.signUp.mockResolvedValue({ data: {}, error: { code } });
    const res = await call();
    expect([res.status, (await res.json()).code]).toEqual([status, code]);
  });
  it('email_rate_limited -> 429', async () => {
    m.limit.mockResolvedValue({ allowed: false, retryAfterSeconds: 60 });
    const res = await call();
    expect([res.status, (await res.json()).code]).toEqual([429, 'email_rate_limited']);
    expect(m.signUp).not.toHaveBeenCalled();
  });
});

describe('signup uses the real lib rules', () => {
  const post = (changes) => POST(new Request('http://localhost/api/auth/signup', {
    method: 'POST',
    body: JSON.stringify({
      email: 'a@example.com', password: 'long-enough-1',
      dateOfBirth: '1990-01-01', tosAccepted: true, ...changes,
    }),
  }));

  it.each([
    [{ password: 'short' }, 400, 'weak_password'],
    [{ dateOfBirth: `${new Date().getFullYear() - 5}-01-01` }, 403, 'underage'],
  ])('%o -> %i', async (changes, status, code) => {
    const res = await post(changes);
    expect([res.status, (await res.json()).code]).toEqual([status, code]);
    expect(m.signUp).not.toHaveBeenCalled();
  });
});