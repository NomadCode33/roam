import { describe, it, expect, vi, afterEach } from 'vitest';
import { calculateAge } from '@/lib/age';
import { parseConsent } from '@/lib/consent';
import { getClientIp } from '@/lib/client-ip';

describe('calculateAge', () => {
  afterEach(() => vi.useRealTimers());
  it('adds the year on the birthday, not before', () => {
    vi.useFakeTimers({ now: new Date('2026-12-22T12:00:00Z') });
    expect(calculateAge('2000-12-22')).toBe(26);
    expect(calculateAge('2000-12-23')).toBe(25);
  });
});

it.each([
  ['accepted', 'accepted'], ['declined', 'declined'], ['yes', null], [undefined, null],
])('parseConsent(%s) -> %s', (raw, out) => expect(parseConsent(raw)).toBe(out));

it.each([
  [{ 'x-forwarded-for': '1.1.1.1, 2.2.2.2', 'x-real-ip': '3.3.3.3' }, '1.1.1.1'],
  [{ 'x-real-ip': '3.3.3.3' }, '3.3.3.3'],
  [{}, null],
])('getClientIp(%o) -> %s', (headers, ip) => {
  expect(getClientIp(new Request('http://localhost', { headers }))).toBe(ip);
});