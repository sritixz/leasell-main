import { useState, useEffect, useCallback } from 'react';
import api from '../api';
import '../billing.css';

const PLANS = [
  { id: 'free', name: 'Free', price: 0, color: '#64748b', features: ['5 listings', '10 leads', 'Basic search'] },
  { id: 'premium_999', name: 'Premium Basic', price: 999, color: '#6366f1', features: ['50 listings', '100 leads', 'AI matching', 'Priority support'] },
  { id: 'premium_1999', name: 'Premium Pro', price: 1999, color: '#f59e0b', features: ['Unlimited listings', 'Unlimited leads', 'AI matching', 'Analytics', 'Dedicated support'] },
];

const planLabel = (id) => PLANS.find((p) => p.id === id)?.name ?? id;
const planColor = (id) => PLANS.find((p) => p.id === id)?.color ?? '#64748b';
const fmt = (n) => `₹${Number(n).toLocaleString('en-IN')}`;

function PlanCard({ plan, subscribers }) {
  const count = subscribers.filter((s) => s.plan === plan.id && s.status === 'active').length;
  const revenue = count * plan.price;
  return (
    <div className="plan-card" style={{ borderTop: `4px solid ${plan.color}` }}>
      <div className="plan-header">
        <span className="plan-name">{plan.name}</span>
        <span className="plan-price">{plan.price === 0 ? 'Free' : `${fmt(plan.price)}/mo`}</span>
      </div>
      <div className="plan-stats">
        <div><span className="ps-val">{count}</span><span className="ps-lbl">subscribers</span></div>
        <div><span className="ps-val">{plan.price > 0 ? fmt(revenue) : '—'}</span><span className="ps-lbl">MRR</span></div>
      </div>
      <ul className="plan-features">
        {plan.features.map((f) => <li key={f}>✓ {f}</li>)}
      </ul>
    </div>
  );
}

function SubscriberRow({ sub, onAction }) {
  const user = sub.userId || {};
  return (
    <tr>
      <td>
        <div className="user-cell">
          <span className="avatar-sm">{(user.fullName || '?')[0]}</span>
          <div>
            <div className="user-name">{user.fullName || '—'}</div>
            <div className="user-email">{user.email || '—'}</div>
          </div>
        </div>
      </td>
      <td><span className="tag" style={{ background: planColor(sub.plan) + '22', color: planColor(sub.plan) }}>{planLabel(sub.plan)}</span></td>
      <td><span className={`status-badge status-${sub.status}`}>{sub.status}</span></td>
      <td>{sub.startDate ? new Date(sub.startDate).toLocaleDateString() : '—'}</td>
      <td>{sub.nextBillingDate ? new Date(sub.nextBillingDate).toLocaleDateString() : '—'}</td>
      <td>{sub.amount > 0 ? fmt(sub.amount) + '/mo' : 'Free'}</td>
      <td>
        <div className="action-btns">
          <button className="act-btn act-upgrade" onClick={() => onAction('upgrade', sub)} title="Upgrade plan">↑</button>
          <button className="act-btn act-downgrade" onClick={() => onAction('downgrade', sub)} title="Downgrade plan">↓</button>
          <button className="act-btn act-cancel" onClick={() => onAction('cancel', sub)} title="Cancel subscription">✕</button>
        </div>
      </td>
    </tr>
  );
}

function PlanActionModal({ sub, action, onClose, onSuccess }) {
  const user = sub.userId || {};
  const [selected, setSelected] = useState(sub.plan);
  const [note, setNote] = useState('');
  const [loading, setLoading] = useState(false);

  const handleConfirm = async () => {
    setLoading(true);
    try {
      await api.patch(`/admin/billing/subscribers/${sub._id}`, {
        action,
        plan: selected,
        note,
      });
      onSuccess();
      onClose();
    } catch (e) {
      alert(e.response?.data?.message || 'Action failed');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="modal-overlay" onClick={onClose}>
      <div className="modal" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <h3>{action === 'cancel' ? 'Cancel Subscription' : `${action.charAt(0).toUpperCase() + action.slice(1)} Plan`}</h3>
          <button className="modal-close" onClick={onClose}>✕</button>
        </div>
        <div className="modal-body">
          <p className="modal-user">{user.fullName} · <span>{user.email}</span></p>
          {action !== 'cancel' ? (
            <div className="field">
              <label>Select new plan</label>
              <select value={selected} onChange={(e) => setSelected(e.target.value)}>
                {PLANS.map((p) => <option key={p.id} value={p.id}>{p.name} {p.price > 0 ? `— ${fmt(p.price)}/mo` : '— Free'}</option>)}
              </select>
            </div>
          ) : (
            <p className="cancel-warn">This will immediately cancel the user's subscription. They will revert to the Free plan.</p>
          )}
          <div className="field">
            <label>Admin note (optional)</label>
            <input value={note} onChange={(e) => setNote(e.target.value)} placeholder="Reason for change..." />
          </div>
        </div>
        <div className="modal-footer">
          <button className="btn-ghost" onClick={onClose}>Cancel</button>
          <button className={action === 'cancel' ? 'btn-danger' : 'btn-primary'} onClick={handleConfirm} disabled={loading}>
            {loading ? 'Processing...' : action === 'cancel' ? 'Confirm Cancel' : 'Apply Change'}
          </button>
        </div>
      </div>
    </div>
  );
}

const TABS = ['Overview', 'Subscribers', 'Transactions'];

export default function Billing() {
  const [tab, setTab] = useState('Overview');
  const [modal, setModal] = useState(null);
  const [stats, setStats] = useState({ mrr: 0, totalRevenue: 0, activeCount: 0, churnRate: '0.0' });
  const [subscribers, setSubscribers] = useState([]);
  const [loading, setLoading] = useState(true);

  const fetchData = useCallback(async () => {
    setLoading(true);
    try {
      const [statsRes, subsRes] = await Promise.all([
        api.get('/admin/billing/stats'),
        api.get('/admin/billing/subscribers?limit=100'),
      ]);
      setStats(statsRes.data.data);
      setSubscribers(subsRes.data.data);
    } catch (e) {
      console.error('Failed to load billing data', e);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { fetchData(); }, [fetchData]);

  const handleAction = (action, sub) => setModal({ type: 'action', action, sub });

  // Transactions derived from subscribers that have a razorpayPaymentId
  const transactions = subscribers.filter((s) => s.razorpayPaymentId);

  return (
    <div className="page billing-page">
      <div className="page-header">
        <h2>Subscription & Billing</h2>
      </div>

      <div className="tabs">
        {TABS.map((t) => (
          <button key={t} className={`tab-btn ${tab === t ? 'active' : ''}`} onClick={() => setTab(t)}>{t}</button>
        ))}
      </div>

      {loading && <div style={{ padding: 32, textAlign: 'center', color: '#64748b' }}>Loading...</div>}

      {!loading && tab === 'Overview' && (
        <div className="tab-content">
          <div className="kpi-row">
            <div className="kpi-card" style={{ borderTop: '4px solid #10b981' }}>
              <div className="kpi-val">{fmt(stats.mrr)}</div>
              <div className="kpi-lbl">Monthly Recurring Revenue</div>
            </div>
            <div className="kpi-card" style={{ borderTop: '4px solid #6366f1' }}>
              <div className="kpi-val">{fmt(stats.totalRevenue)}</div>
              <div className="kpi-lbl">Total Revenue (all time)</div>
            </div>
            <div className="kpi-card" style={{ borderTop: '4px solid #f59e0b' }}>
              <div className="kpi-val">{stats.activeCount}</div>
              <div className="kpi-lbl">Active Subscribers</div>
            </div>
            <div className="kpi-card" style={{ borderTop: '4px solid #ef4444' }}>
              <div className="kpi-val">{stats.churnRate}%</div>
              <div className="kpi-lbl">Churn Rate</div>
            </div>
          </div>

          <h3 className="section-title">Plans</h3>
          <div className="plans-grid">
            {PLANS.map((p) => <PlanCard key={p.id} plan={p} subscribers={subscribers} />)}
          </div>
        </div>
      )}

      {!loading && tab === 'Subscribers' && (
        <div className="tab-content">
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>User</th><th>Plan</th><th>Status</th><th>Start Date</th><th>Next Billing</th><th>Amount</th><th>Actions</th></tr>
              </thead>
              <tbody>
                {subscribers.length === 0
                  ? <tr><td colSpan={7} style={{ textAlign: 'center', color: '#64748b' }}>No subscribers yet</td></tr>
                  : subscribers.map((s) => <SubscriberRow key={s._id} sub={s} onAction={handleAction} />)
                }
              </tbody>
            </table>
          </div>
        </div>
      )}

      {!loading && tab === 'Transactions' && (
        <div className="tab-content">
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>Payment ID</th><th>User</th><th>Plan</th><th>Amount</th><th>Date</th></tr>
              </thead>
              <tbody>
                {transactions.length === 0
                  ? <tr><td colSpan={5} style={{ textAlign: 'center', color: '#64748b' }}>No transactions yet</td></tr>
                  : transactions.map((t) => (
                    <tr key={t._id}>
                      <td><code className="txn-id">{t.razorpayPaymentId}</code></td>
                      <td>
                        <div className="user-name">{t.userId?.fullName || '—'}</div>
                        <div className="user-email">{t.userId?.email || '—'}</div>
                      </td>
                      <td>{planLabel(t.plan)}</td>
                      <td className="amount-cell">{fmt(t.amount)}</td>
                      <td>{new Date(t.createdAt).toLocaleDateString()}</td>
                    </tr>
                  ))
                }
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modal?.type === 'action' && (
        <PlanActionModal sub={modal.sub} action={modal.action} onClose={() => setModal(null)} onSuccess={fetchData} />
      )}
    </div>
  );
}
