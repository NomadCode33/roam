import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { meetsMinimumAge } from '@/lib/age';
import { passwordProblem } from '@/lib/password-policy';
import { logRequest } from '@/lib/logger';
import { limiterKey } from '@/lib/email-ratelimit';
import { lookupCountryFromIp } from '@/lib/geo';

vi.mock('@upstash/redis', () => ({ Redis: { fromEnv: () => ({}) } }));
vi.mock('@upstash/ratelimit', () => ({
  Ratelimit: class { static slidingWindow() {} },
}));

describe('age', () => {
  beforeEach(() => vi.useFakeTimers({ now: new Date('2026-12-22T12:00:00Z') }));
  afterEach(() => vi.useRealTimers());
  it.each([
    ['2013-12-22', false, true], ['2013-12-23', false, false],
    ['2010-12-22', true, true], ['2010-12-23', true, false],
  ])('%s EU=%s -> %s', (dob, eu, ok) => expect(meetsMinimumAge(dob, eu)).toBe(ok));
});

describe('password bytes', () => {
  it('accepts 8 and 72 bytes', () => {
    for (const p of ['a'.repeat(8), 'é'.repeat(36), '😀'.repeat(18)]) expect(passwordProblem(p)).toBeNull();
  });
  it('rejects 7 chars and over 72 bytes', () => {
    for (const p of ['a'.repeat(7), 'é'.repeat(37), '😀'.repeat(19)]) expect(passwordProblem(p)).toBeTruthy();
  });
});

it('redacts sensitive meta keys (top level only)', () => {
  const log = vi.spyOn(console, 'log').mockImplementation(() => {});
  logRequest({ meta: { password: 'hunter2', route: 'x' } });
  expect(JSON.parse(log.mock.calls[0][0]).meta).toEqual({ password: '[REDACTED]', route: 'x' });
});

it('normalises limiter keys', () => {
  expect(limiterKey('First.Last+x@GMail.com')).toBe('firstlast@gmail.com');
  expect(limiterKey('a.b+tag@example.com')).toBe('a.b@example.com');
});

it('geo fails safe to the stricter rule', async () => {
  vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new Error('down')));
  await expect(lookupCountryFromIp('1.2.3.4')).resolves.toEqual({ countryCode: null, isEU: true });
  vi.unstubAllGlobals();
});