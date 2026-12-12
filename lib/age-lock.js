// lib/age-lock.js
export const AGE_LOCK_COOKIE = 'roam_age_blocked';
export const AGE_LOCK_SECONDS = 60 * 60 * 24;
export const AGE_LOCK_MESSAGE = 'We cannot create an account with that date of birth.';

export function setAgeLock(response) {
  response.cookies.set(AGE_LOCK_COOKIE, '1', {
    httpOnly: true,
    sameSite: 'lax',
    secure: process.env.NODE_ENV === 'production',
    path: '/',
    maxAge: AGE_LOCK_SECONDS,
  });
  return response;
}