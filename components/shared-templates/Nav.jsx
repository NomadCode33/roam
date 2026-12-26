import Link from 'next/link';
import HomeLink from './HomeLink';

export default function Nav() {
  return (
    <>
      {/* NAV */}
      <nav className="site-nav">
        <HomeLink className="site-nav-logo" />
        <div className="site-nav-actions">
          <Link href="/login" className="btn-ghost">Log in</Link>
          <Link href="/signup" className="btn-solid">Sign up</Link>
        </div>
      </nav>
    </>
  );
}
