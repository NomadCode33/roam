'use client';

import { useEffect, useRef } from 'react';
import { usePathname } from 'next/navigation';

export default function RouteFocus() {
  const pathname = usePathname();
  const lastPathname = useRef(pathname);
  const startRef = useRef(null);

  useEffect(() => {
    if (lastPathname.current === pathname) return; // first load, or no change
    lastPathname.current = pathname;
    if (window.location.hash) return; // leave anchor links alone
    startRef.current?.focus({ preventScroll: true });
  }, [pathname]);

  return <span id="route-start" ref={startRef} tabIndex={-1} className="sr-only" />;
}
