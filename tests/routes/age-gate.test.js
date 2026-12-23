import { describe, it, expect, vi, beforeEach } from 'vitest';
import { POST } from '@/app/api/auth/age-gate/route';

const m = vi.hoisted(() => ({ getUser: vi.fn(), select: vi.fn(), locked: false }));
vi.mock('next/headers', () => ({
  cookies: async () => ({ has: () => m.locked, getAll: () => [], set() {} }),
}));
vi.mock('@supabase/ssr', () => ({ createServerClient: () => ({ auth: { getUser: m.getUser } }) }));
vi.mock('@supabase/supabase-js', () => ({
  createClient: () => ({
    from: () => ({ update: () => ({ eq: () => ({ eq: () => ({ select: m.select }) }) }) }),
  }),
}));
vi.mock('@/lib/geo', () => ({ lookupCountryFromIp: async () => ({ countryCode: 'US', isEU: false }) }));
vi.mock('@sentry/nextjs', () => ({ captureException: vi.fn() }));

const call = (dateOfBirth = '1990-01-01') => POST(new Request('http://localhost/api/auth/age-gate', {
  method: 'POST',
  body: JSON.stringify({ dateOfBirth, tosAccepted: true }),
}));

beforeEach(() => {
  vi.spyOn(console, 'log').mockImplementation(() => {});
  m.locked = false;
  m.getUser.mockResolvedValue({ data: { user: { id: 'u1' } } });
  m.select.mockResolvedValue({ data: [{ id: 'u1' }], error: null });
});

describe('POST /api/auth/age-gate', () => {
  it('control: succeeds', async () => expect((await call()).status).toBe(200));
  it('no session -> 401', async () => {
    m.getUser.mockResolvedValue({ data: { user: null } });
    expect((await call()).status).toBe(401);
  });
  it('age lock cookie -> 403', async () => {
    m.locked = true;
    expect((await call()).status).toBe(403);
  });
  it('underage -> 403 and sets the lock', async () => {
    const res = await call(`${new Date().getFullYear() - 5}-01-01`);
    expect(res.status).toBe(403);
    expect(res.cookies.get('roam_age_blocked')?.value).toBe('1');
  });
  it('already completed -> 409', async () => {
    m.select.mockResolvedValue({ data: [], error: null });
    expect((await call()).status).toBe(409);
  });
});