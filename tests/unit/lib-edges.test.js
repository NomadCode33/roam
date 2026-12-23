import { describe, it, expect, vi, afterEach } from 'vitest';
import { meetsMinimumAge } from '@/lib/age';
import { lookupCountryFromIp } from '@/lib/geo';

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

it.each([
  ['2025-02-28', false],
  ['2025-03-01', true],
])('leap-day birthday on %s -> %s', (today, ok) => {
  vi.useFakeTimers({ now: new Date(`${today}T12:00:00Z`) });
  expect(meetsMinimumAge('2012-02-29', false)).toBe(ok);
});

it('refuses an unreadable date', () => {
  expect(meetsMinimumAge('not-a-date', false)).toBe(false);
});

it.each([['FR', true], ['US', false]])('geo: %s -> isEU %s', async (countryCode, isEU) => {
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({
    json: async () => ({ status: 'success', countryCode }),
  }));
  await expect(lookupCountryFromIp('1.2.3.4')).resolves.toEqual({ countryCode, isEU });
});

it('geo lookup carries a time limit', async () => {
  const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ status: 'fail' }) });
  vi.stubGlobal('fetch', fetchMock);
  await lookupCountryFromIp('1.2.3.4');
  expect(fetchMock.mock.calls[0][1].signal).toBeInstanceOf(AbortSignal);
});