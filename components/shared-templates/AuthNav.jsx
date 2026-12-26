'use client';

import { usePathname } from 'next/navigation';
import HomeLink from './HomeLink';

const TAGLINES = {
  '/login': 'Welcome back',
  '/signup': 'Join the map',
  '/forgot-password': 'Find your way',
  '/check-email': 'Almost there',
  '/reset-password': 'A fresh start',
  '/age-gate': 'Before you explore',
};

export default function AuthNav() {
  const pathname = usePathname();
  const tagline = Object.hasOwn(TAGLINES, pathname) ? TAGLINES[pathname] : '';

  return (
    <nav className="auth-nav">
      <HomeLink className="auth-nav-logo" />
      {tagline && <div className="auth-nav-tagline">{tagline}</div>}
    </nav>
  );
}
