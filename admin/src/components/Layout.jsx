import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../AuthContext';

const nav = [
  { to: '/', label: '📊 Dashboard', end: true },
  { to: '/users', label: '👤 Users' },
  { to: '/zip-files', label: '📦 Zip Files' },
  { to: '/listings', label: '🏠 Listings' },
  { to: '/matches', label: '🔗 Matches' },
  { to: '/billing', label: '💰 Billing' },
  { to: '/plans', label: '🏷️ Plans & Pricing' },
  { to: '/premium-listings', label: '⭐ Premium Listings' },
];

export default function Layout() {
  const { logout } = useAuth();
  return (
    <div className="layout">
      <aside className="sidebar">
        <div className="sidebar-logo">Leasell Admin</div>
        <nav>
          {nav.map((n) => (
            <NavLink key={n.to} to={n.to} end={n.end} className={({ isActive }) => isActive ? 'nav-link active' : 'nav-link'}>
              {n.label}
            </NavLink>
          ))}
        </nav>
        <button className="logout-btn" onClick={logout}>Sign Out</button>
      </aside>
      <main className="content">
        <Outlet />
      </main>
    </div>
  );
}
