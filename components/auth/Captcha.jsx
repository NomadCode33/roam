'use client';

import { useEffect, useRef } from 'react';

const TURNSTILE_SRC =
  'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
const WIDGET_MIN_WIDTH = 300;
const WIDGET_HEIGHT = 65;

let scriptPromise = null;

function loadTurnstile() {
  if (window.turnstile) return Promise.resolve(window.turnstile);
  if (!scriptPromise) {
    scriptPromise = new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = TURNSTILE_SRC;
      script.async = true;
      script.onload = () => resolve(window.turnstile);
      script.onerror = () => {
        scriptPromise = null;
        script.remove();
        reject(new Error('Turnstile script failed to load'));
      };
      document.head.appendChild(script);
    });
  }
  return scriptPromise;
}

export default function Captcha({ onToken, onExpire, onError, resetKey = 0 }) {
  const siteKey = process.env.NEXT_PUBLIC_TURNSTILE_SITE_KEY;
  const outerRef = useRef(null);
  const boxRef = useRef(null);
  const widgetIdRef = useRef(null);
  const handlersRef = useRef({ onToken, onExpire, onError });
  const lastResetKeyRef = useRef(resetKey);

  // Keep the newest callbacks without rebuilding the widget.
  useEffect(() => {
    handlersRef.current = { onToken, onExpire, onError };
  });

  // Create the widget once per mount, remove it on unmount.
  useEffect(() => {
    if (!siteKey) {
      if (process.env.NODE_ENV !== 'production') {
        console.warn(
          'Captcha: NEXT_PUBLIC_TURNSTILE_SITE_KEY is not set; widget not rendered.'
        );
      }
      return undefined;
    }
    let cancelled = false;
    loadTurnstile()
      .then((turnstile) => {
        if (cancelled || !boxRef.current) return;
        widgetIdRef.current = turnstile.render(boxRef.current, {
          sitekey: siteKey,
          theme: 'auto',
          size: 'flexible',
          callback: (token) => handlersRef.current.onToken?.(token),
          'expired-callback': () => {
            // Cloudflare does not reset an expired widget for us.
            if (widgetIdRef.current !== null) {
              window.turnstile.reset(widgetIdRef.current);
            }
            handlersRef.current.onExpire?.();
          },
          'error-callback': () => handlersRef.current.onError?.(),
        });
      })
      .catch(() => handlersRef.current.onError?.());
    return () => {
      cancelled = true;
      if (widgetIdRef.current !== null && window.turnstile) {
        window.turnstile.remove(widgetIdRef.current);
      }
      widgetIdRef.current = null;
    };
  }, [siteKey]);

  // Shrink the 300px-minimum widget to fit a narrower column.
  useEffect(() => {
    const outer = outerRef.current;
    const box = boxRef.current;
    if (!siteKey || !outer || !box || typeof ResizeObserver === 'undefined') {
      return undefined;
    }
    const fit = () => {
      const available = outer.clientWidth;
      const scale =
        available > 0 && available < WIDGET_MIN_WIDTH
          ? available / WIDGET_MIN_WIDTH
          : 1;
      box.style.width = scale < 1 ? `${WIDGET_MIN_WIDTH}px` : '100%';
      box.style.transformOrigin = 'top left';
      box.style.transform = scale < 1 ? `scale(${scale})` : 'none';
      outer.style.height = scale < 1 ? `${WIDGET_HEIGHT * scale}px` : '';
      outer.style.minHeight = `${WIDGET_HEIGHT * scale}px`;
    };
    fit();
    const observer = new ResizeObserver(fit);
    observer.observe(outer);
    return () => observer.disconnect();
  }, [siteKey]);

  // A new resetKey means: get a fresh challenge (tokens are single-use).
  useEffect(() => {
    if (lastResetKeyRef.current === resetKey) return;
    lastResetKeyRef.current = resetKey;
    if (widgetIdRef.current !== null && window.turnstile) {
      window.turnstile.reset(widgetIdRef.current);
    }
  }, [resetKey]);

  if (!siteKey) return null;

  return (
    <div
      ref={outerRef}
      role="group"
      aria-label="Human verification"
      style={{ minHeight: WIDGET_HEIGHT, margin: '12px 0', overflow: 'hidden' }}
    >
      <div ref={boxRef} />
    </div>
  );
}