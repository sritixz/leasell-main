import { useEffect, useState } from 'react';
import api from '../api';

export default function Dashboard() {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    api.get('/admin/stats')
      .then((r) => {
        setStats(r.data.data);
        setLoading(false);
      })
      .catch((err) => {
        console.error('Dashboard API Error:', err);
        setError(err.response?.data?.message || err.message || 'Failed to load dashboard data');
        setLoading(false);
      });
  }, []);

  if (loading) return <div className="loading">Loading...</div>;
  if (error) return <div className="error" style={{ padding: '20px', color: 'red' }}>Error: {error}</div>;

  const cards = [
    { label: 'Total Users',  value: stats.users,    icon: '👤', accent: 'linear-gradient(135deg,#6366f1,#818cf8)', border: '#6366f1' },
    { label: 'Listings',     value: stats.listings,  icon: '🏠', accent: 'linear-gradient(135deg,#10b981,#34d399)', border: '#10b981' },
    { label: 'Leads',        value: stats.matches,   icon: '📋', accent: 'linear-gradient(135deg,#f59e0b,#fbbf24)', border: '#f59e0b' },
  ];

  return (
    <div className="page">
      <div style={{ marginBottom: 8 }}>
        <h2 style={{ marginBottom: 4 }}>Dashboard</h2>
        <p style={{ color: '#64748b', fontSize: 14 }}>Welcome back — here's a snapshot of Leasell.</p>
      </div>
      <div className="stats-grid">
        {cards.map((c) => (
          <div
            className="stat-card"
            key={c.label}
            style={{ borderTop: `3px solid ${c.border}` }}
          >
            <span
              className="stat-icon"
              style={{ background: c.accent.replace('135deg', '135deg').replace(')', ',0.15)').replace('linear-gradient(135deg,', 'linear-gradient(135deg,').replace(c.border, c.border + '26') }}
            >
              {c.icon}
            </span>
            <div>
              <div className="stat-value">{c.value.toLocaleString()}</div>
              <div className="stat-label">{c.label}</div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
