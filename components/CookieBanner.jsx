"use client";

import { useEffect, useRef, useSyncExternalStore } from "react";
import Link from 'next/link';
import { CONSENT_COOKIE, parseConsent, hasConsentDecision } from "../lib/consent";
import "../css/cookieBanner.css";

const listeners = new Set();
let dismissed = false; // hides the banner even if the browser refuses the cookie

function subscribe(onChange) {
  listeners.add(onChange);
  return () => listeners.delete(onChange);
}

function needsConsent() {
  if (dismissed) return false;
  const match = document.cookie
    .split("; ")
    .find((row) => row.startsWith(`${CONSENT_COOKIE}=`));
  return !hasConsentDecision(parseConsent(match ? match.split("=")[1] : null));
}

const serverSnapshot = () => false;

export default function CookieBanner() {
  const visible = useSyncExternalStore(subscribe, needsConsent, serverSnapshot);
  const bannerRef = useRef(null);

  useEffect(() => {
    const el = bannerRef.current;
    if (!visible || !el) return;
    const root = document.documentElement;
    const update = () =>
      root.style.setProperty("--cookie-banner-h", `${el.offsetHeight}px`);
    update();
    const observer = new ResizeObserver(update);
    observer.observe(el);
    return () => {
      observer.disconnect();
      root.style.removeProperty("--cookie-banner-h");
    };
  }, [visible]);

  function setConsentCookie(value) {
    const oneYear = 60 * 60 * 24 * 365;
    document.cookie = `${CONSENT_COOKIE}=${value}; path=/; max-age=${oneYear}; SameSite=Lax`;
    dismissed = true;
    listeners.forEach((notify) => notify());
  }

  function moveFocusToMain() {
    document.getElementById("main-content")?.focus({ preventScroll: true });
  }

  function handleAccept() {
    setConsentCookie("accepted");
    // PostHog init call goes here once ROA-0XX installs the package.
    // Intentionally left as a marker, not a silent no-op — see note below.
    moveFocusToMain();
  }

  function handleDecline() {
    setConsentCookie("declined");
    moveFocusToMain();
  }

  if (!visible) return null;

  return (
    <section ref={bannerRef} className="roam-cookie-banner" aria-label="Cookie consent">
      <p className="roam-cookie-banner__text">
        We use cookies to understand how people use Roam. Read our{" "}
        <Link href="/privacy" className="roam-cookie-banner__link">
          Privacy Policy
        </Link>{" "}
        to learn more.
      </p>
      <div className="roam-cookie-banner__actions">
        <button
          type="button"
          className="roam-cookie-banner__btn roam-cookie-banner__btn--decline"
          onClick={handleDecline}
        >
          Decline
        </button>
        <button
          type="button"
          className="roam-cookie-banner__btn roam-cookie-banner__btn--accept"
          onClick={handleAccept}
        >
          Accept
        </button>
      </div>
    </section>
  );
}