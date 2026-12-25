import { useEffect, useRef, useState } from 'react';
import api from '../api';
import Pagination from '../components/Pagination';

// Plan metadata for display
const PLAN_META = {
  free:          { label: 'Free',          color: '#64748b', bg: '#f1f5f9' },
  premium_999:   { label: 'Premium Basic', color: '#6366f1', bg: '#ede9fe' },
  premium_1999:  { label: 'Premium Pro',   color: '#f59e0b', bg: '#fef3c7' },
};

function planMeta(planId) {
  return PLAN_META[planId] || { label: planId || 'Free', color: '#64748b', bg: '#f1f5f9' };
}

function SubBadge({ subscription }) {
  if (!subscription) {
    const m = planMeta('free');
    return (
      <span className="sub-badge" style={{ background: m.bg, color: m.color }}>
        Free
      </span>
    );
  }
  const m = planMeta(subscription.plan);
  return (
    <span className="sub-badge" style={{ background: m.bg, color: m.color }}>
      {m.label}
    </span>
  );
}

function SubStatusBadge({ subscription }) {
  if (!subscription) return <span className="status-dot dot-free">—</span>;
  const cls = {
    active: 'dot-active',
    cancelled: 'dot-cancelled',
    expired: 'dot-expired',
  }[subscription.status] || 'dot-free';
  return <span className={`status-dot ${cls}`}>{subscription.status}</span>;
}

export default function Users() {
  const [data, setData] = useState([]);
  const [page, setPage] = useState(1);
  const [pages, setPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [expandedUser, setExpandedUser] = useState(null);
  const [assigningPlan, setAssigningPlan] = useState(null); // userId being assigned
  const [selectedPlan, setSelectedPlan] = useState({});
  const pageRef = useRef(1);

  const load = (p = 1) => {
    setLoading(true);
    setError(null);
    api.get(`/admin/users?page=${p}&limit=20`)
      .then((r) => {
        setData(r.data.data);
        setPages(r.data.pages);
        setTotal(r.data.total);
        setPage(p);
        pageRef.current = p;
        setLoading(false);
      })
      .catch((err) => {
        console.error('Users API Error:', err);
        setError(err.response?.data?.message || err.message || 'Failed to load users');
        setLoading(false);
      });
  };

  useEffect(() => {
    load();
    // Auto-refresh every 30 seconds so newly registered users appear without manual reload
    const interval = setInterval(() => load(pageRef.current), 30_000);
    return () => clearInterval(interval);
  }, []);

  const handleDelete = async (id) => {
    if (!confirm('Delete this user? This cannot be undone.')) return;
    try {
      await api.delete(`/admin/users/${id}`);
      load(page);
    } catch (err) {
      alert(err.response?.data?.message || 'Failed to delete user');
    }
  };

  const handleAssignPlan = async (userId) => {
    const plan = selectedPlan[userId];
    if (!plan) return alert('Please select a plan first.');
    if (!confirm(`Assign "${PLAN_META[plan]?.label || plan}" to this user?`)) return;
    setAssigningPlan(userId);
    try {
      await api.post(`/admin/users/${userId}/assign-plan`, { plan });
      load(page);
    } catch (err) {
      alert(err.response?.data?.message || 'Failed to assign plan');
    } finally {
      setAssigningPlan(null);
    }
  };

  const toggleExpand = (id) => setExpandedUser((prev) => (prev === id ? null : id));

  return (
    <div className="page">
      <div className="page-header">
        <h2>Users <span className="badge">{total}</span></h2>
        <button
          className="btn-refresh"
          onClick={() => load(page)}
          disabled={loading}
          title="Refresh users list"
        >
          {loading ? '⟳ Refreshing…' : '⟳ Refresh'}
        </button>
      </div>

      {loading ? (
        <div className="loading">Loading…</div>
      ) : error ? (
        <div className="error" style={{ padding: '20px', color: 'red' }}>Error: {error}</div>
      ) : (
        <>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>User</th>
                  <th>Phone</th>
                  <th>RERA</th>
                  <th>Plan</th>
                  <th>Sub Status</th>
                  <th>Next Billing</th>
                  <th>Profile</th>
                  <th>Joined</th>
                  <th></th>
                </tr>
              </thead>
              <tbody>
                {data.map((user) => (
                  <>
                    <tr key={user._id} style={{ cursor: 'pointer' }} onClick={() => toggleExpand(user._id)}>
                      <td>
                        <div className="user-cell">
                          <span className="avatar-sm">{(user.fullName || user.email || '?')[0].toUpperCase()}</span>
                          <div>
                            <div className="user-name">{user.fullName || '—'}</div>
                            <div className="user-email">{user.email}</div>
                          </div>
                        </div>
                      </td>
                      <td>{user.phone || '—'}</td>
                      <td>{user.rera || '—'}</td>
                      <td><SubBadge subscription={user.subscription} /></td>
                      <td><SubStatusBadge subscription={user.subscription} /></td>
                      <td>
                        {user.subscription?.nextBillingDate
                          ? new Date(user.subscription.nextBillingDate).toLocaleDateString()
                          : '—'}
                      </td>
                      <td>{user.isProfileComplete ? '✅' : '❌'}</td>
                      <td>{new Date(user.createdAt).toLocaleDateString()}</td>
                      <td onClick={(e) => e.stopPropagation()}>
                        <button
                          className="btn-danger-sm"
                          onClick={() => handleDelete(user._id)}
                        >
                          Delete
                        </button>
                      </td>
                    </tr>

                    {/* Expanded subscription detail row */}
                    {expandedUser === user._id && (
                      <tr key={`${user._id}-detail`} className="expanded-row">
                        <td colSpan={9}>
                          <div className="sub-detail-panel">
                            <div className="sub-detail-title">Subscription Details</div>
                            {user.subscription ? (
                              <div className="sub-detail-grid">
                                <div className="sub-detail-item">
                                  <span className="sdl">Plan</span>
                                  <strong>{planMeta(user.subscription.plan).label}</strong>
                                </div>
                                <div className="sub-detail-item">
                                  <span className="sdl">Status</span>
                                  <strong>{user.subscription.status}</strong>
                                </div>
                                <div className="sub-detail-item">
                                  <span className="sdl">Amount</span>
                                  <strong>
                                    {user.subscription.amount > 0
                                      ? `₹${Number(user.subscription.amount).toLocaleString('en-IN')}/mo`
                                      : 'Free'}
                                  </strong>
                                </div>
                                <div className="sub-detail-item">
                                  <span className="sdl">Start Date</span>
                                  <strong>
                                    {user.subscription.startDate
                                      ? new Date(user.subscription.startDate).toLocaleDateString()
                                      : '—'}
                                  </strong>
                                </div>
                                <div className="sub-detail-item">
                                  <span className="sdl">Next Billing</span>
                                  <strong>
                                    {user.subscription.nextBillingDate
                                      ? new Date(user.subscription.nextBillingDate).toLocaleDateString()
                                      : '—'}
                                  </strong>
                                </div>
                                <div className="sub-detail-item">
                                  <span className="sdl">Subscription ID</span>
                                  <strong className="mono">{user.subscription._id}</strong>
                                </div>
                              </div>
                            ) : (
                              <p className="sub-none">This user is on the Free plan with no active subscription record.</p>
                            )}

                            {/* Assign Plan */}
                            <div className="assign-plan-row" onClick={(e) => e.stopPropagation()}>
                              <span className="sdl">Assign Plan</span>
                              <div className="assign-plan-controls">
                                <select
                                  className="plan-select"
                                  value={selectedPlan[user._id] || ''}
                                  onChange={(e) => setSelectedPlan((prev) => ({ ...prev, [user._id]: e.target.value }))}
                                >
                                  <option value="">— Select plan —</option>
                                  <option value="free">Free</option>
                                  <option value="premium_999">Premium Basic (₹999/mo)</option>
                                  <option value="premium_1999">Premium Pro (₹1999/mo)</option>
                                </select>
                                <button
                                  className="btn-assign"
                                  disabled={!selectedPlan[user._id] || assigningPlan === user._id}
                                  onClick={() => handleAssignPlan(user._id)}
                                >
                                  {assigningPlan === user._id ? 'Saving…' : 'Assign'}
                                </button>
                              </div>
                            </div>
                          </div>
                        </td>
                      </tr>
                    )}
                  </>
                ))}
              </tbody>
            </table>
          </div>
          <Pagination page={page} pages={pages} onPage={load} />
        </>
      )}

      <style>{`
        .page-header {
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 12px;
          margin-bottom: 16px;
        }
        .btn-refresh {
          padding: 6px 14px;
          background: #f1f5f9;
          color: #475569;
          border: 1px solid #e2e8f0;
          border-radius: 6px;
          font-size: 13px;
          font-weight: 500;
          cursor: pointer;
          transition: background 0.15s;
        }
        .btn-refresh:hover:not(:disabled) { background: #e2e8f0; }
        .btn-refresh:disabled { opacity: 0.6; cursor: not-allowed; }
        .sub-badge {
          display: inline-block;
          padding: 3px 9px;
          border-radius: 999px;
          font-size: 11px;
          font-weight: 700;
        }
        .status-dot {
          display: inline-block;
          padding: 2px 8px;
          border-radius: 999px;
          font-size: 11px;
          font-weight: 600;
        }
        .dot-active   { background: #dcfce7; color: #166534; }
        .dot-cancelled{ background: #fee2e2; color: #991b1b; }
        .dot-expired  { background: #fef3c7; color: #92400e; }
        .dot-free     { background: #f1f5f9; color: #64748b; }
        .expanded-row td { padding: 0; background: #f8fafc; }
        .sub-detail-panel {
          padding: 16px 20px;
          border-top: 2px solid #e0e7ff;
        }
        .sub-detail-title {
          font-size: 12px;
          font-weight: 700;
          color: #6366f1;
          text-transform: uppercase;
          letter-spacing: 0.05em;
          margin-bottom: 12px;
        }
        .sub-detail-grid {
          display: flex;
          flex-wrap: wrap;
          gap: 20px;
        }
        .sub-detail-item {
          display: flex;
          flex-direction: column;
          gap: 2px;
          min-width: 120px;
        }
        .sdl {
          font-size: 11px;
          color: #94a3b8;
        }
        .sub-detail-item strong {
          font-size: 13px;
          color: #1e293b;
        }
        .mono { font-family: monospace; font-size: 11px; }
        .sub-none { font-size: 13px; color: #94a3b8; }
        .user-cell { display: flex; align-items: center; gap: 10px; }
        .avatar-sm {
          width: 32px; height: 32px; border-radius: 50%;
          background: #e0e7ff; color: #4f46e5;
          display: flex; align-items: center; justify-content: center;
          font-weight: 700; font-size: 13px; flex-shrink: 0;
        }
        .user-name { font-weight: 600; font-size: 13px; }
        .user-email { font-size: 11px; color: #94a3b8; }
        .assign-plan-row {
          margin-top: 16px;
          padding-top: 14px;
          border-top: 1px solid #e2e8f0;
          display: flex;
          align-items: center;
          gap: 12px;
          flex-wrap: wrap;
        }
        .assign-plan-controls { display: flex; align-items: center; gap: 8px; }
        .plan-select {
          padding: 6px 10px;
          border: 1px solid #cbd5e1;
          border-radius: 6px;
          font-size: 13px;
          background: #fff;
          color: #1e293b;
          cursor: pointer;
          outline: none;
        }
        .plan-select:focus { border-color: #6366f1; box-shadow: 0 0 0 2px #e0e7ff; }
        .btn-assign {
          padding: 6px 16px;
          background: #6366f1;
          color: #fff;
          border: none;
          border-radius: 6px;
          font-size: 13px;
          font-weight: 600;
          cursor: pointer;
          transition: background 0.15s;
        }
        .btn-assign:hover:not(:disabled) { background: #4f46e5; }
        .btn-assign:disabled { background: #a5b4fc; cursor: not-allowed; }
      `}</style>
    </div>
  );
}
