'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';

export default function HomeLink({ className }) {
  const pathname = usePathname();

  function handleClick(e) {
    const newTab = e.metaKey || e.ctrlKey || e.shiftKey || e.altKey;
    if (pathname !== '/' || newTab) return;
    e.preventDefault();
    window.history.replaceState(null, '', '/');
    window.scrollTo({ top: 0 });
    document.getElementById('route-start')?.focus({ preventScroll: true });
  }

  return (
    <Link href="/" className={className} onClick={handleClick}>
      Roam
    </Link>
  );
}
