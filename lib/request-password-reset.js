export async function requestPasswordReset(email, captchaToken) {
  try {
    const res = await fetch('/api/auth/forgot-password', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, captchaToken }),
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      return { ok: false, message: data.error || 'Something went wrong. Please try again.' };
    }
    return { ok: true, message: data.message };
  } catch {
    return { ok: false, message: 'Network error. Please try again.' };
  }
}