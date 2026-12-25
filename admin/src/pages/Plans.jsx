import { useState, useEffect, useCallback } from 'react';
import api from '../api';
import '../plans.css';

const BILLING_PERIODS = ['monthly', 'yearly', 'lifetime'];
const CURRENCIES = ['INR', 'USD', 'EUR'];

const fmt = (n, currency = 'INR') => {
  if (currency === 'INR') return `₹${Number(n).toLocaleString('en-IN')}`;
  if (currency === 'USD') return `$${Number(n).toLocaleString('en-US')}`;
  return `${currency} ${Number(n).toLocaleString()}`;
};

const DEFAULT_LIMITS = {
  maxListings: 5,
  maxLeads: 10,
  aiMatching: false,
  analytics: false,
  prioritySupport: false,
  dedicatedSupport: false,
};

const EMPTY_FORM = {
  planId: '',
  name: '',
  displayName: '',
  price: 0,
  currency: 'INR',
  billingPeriod: 'monthly',
  color: '#6366f1',
  features: [],
  limits: { ...DEFAULT_LIMITS },
  isActive: true,
  sortOrder: 0,
  razorpayPlanId: '',
};

// ── Plan Card ─────────────────────────────────────────────────────────────────
function PlanCard({ plan, onEdit, onToggle, onDelete }) {
  return (
    <div className={`plan-mgmt-card ${!plan.isActive ? 'plan-inactive' : ''}`}
      style={{ borderTop: `4px solid ${plan.color}` }}>
      <div className="pmc-header">
        <div>
          <span className="pmc-name" style={{ color: plan.color }}>{plan.name}</span>
          {!plan.isActive && <span className="pmc-badge inactive">Inactive</span>}
        </div>
        <div className="pmc-price">
          {plan.price === 0 ? 'Free' : `${fmt(plan.price, plan.currency)}/${plan.billingPeriod === 'monthly' ? 'mo' : plan.billingPeriod === 'yearly' ? 'yr' : 'once'}`}
        </div>
      </div>

      <div className="pmc-stats">
        <div className="pmc-stat">
          <span className="pmc-stat-val">{plan.subscriberCount ?? 0}</span>
          <span className="pmc-stat-lbl">subscribers</span>
        </div>
        <div className="pmc-stat">
          <span className="pmc-stat-val">{plan.price > 0 ? fmt(plan.mrr ?? 0, plan.currency) : '—'}</span>
          <span className="pmc-stat-lbl">MRR</span>
        </div>
        <div className="pmc-stat">
          <span className="pmc-stat-val">{plan.planId}</span>
          <span className="pmc-stat-lbl">plan ID</span>
        </div>
      </div>

      <div className="pmc-limits">
        <div className="pmc-limit-row">
          <span>Max Listings</span>
          <strong>{plan.limits?.maxListings === -1 ? 'Unlimited' : plan.limits?.maxListings ?? '—'}</strong>
        </div>
        <div className="pmc-limit-row">
          <span>Max Leads</span>
          <strong>{plan.limits?.maxLeads === -1 ? 'Unlimited' : plan.limits?.maxLeads ?? '—'}</strong>
        </div>
        <div className="pmc-limit-row">
          <span>AI Matching</span>
          <strong>{plan.limits?.aiMatching ? '✅' : '❌'}</strong>
        </div>
        <div className="pmc-limit-row">
          <span>Analytics</span>
          <strong>{plan.limits?.analytics ? '✅' : '❌'}</strong>
        </div>
        <div className="pmc-limit-row">
          <span>Priority Support</span>
          <strong>{plan.limits?.prioritySupport ? '✅' : '❌'}</strong>
        </div>
        <div className="pmc-limit-row">
          <span>Dedicated Support</span>
          <strong>{plan.limits?.dedicatedSupport ? '✅' : '❌'}</strong>
        </div>
      </div>

      <ul className="pmc-features">
        {(plan.features || []).map((f, i) => (
          <li key={i}>✓ {f}</li>
        ))}
      </ul>

      <div className="pmc-actions">
        <button className="pmc-btn pmc-edit" onClick={() => onEdit(plan)}>✏️ Edit</button>
        <button
          className={`pmc-btn ${plan.isActive ? 'pmc-deactivate' : 'pmc-activate'}`}
          onClick={() => onToggle(plan)}
        >
          {plan.isActive ? '⏸ Deactivate' : '▶ Activate'}
        </button>
        <button
          className="pmc-btn pmc-delete"
          onClick={() => onDelete(plan)}
          disabled={(plan.subscriberCount ?? 0) > 0}
          title={(plan.subscriberCount ?? 0) > 0 ? 'Cannot delete plan with active subscribers' : 'Delete plan'}
        >
          🗑 Delete
        </button>
      </div>
    </div>
  );
}

// ── Feature List Editor ───────────────────────────────────────────────────────
function FeatureEditor({ features, onChange }) {
  const [input, setInput] = useState('');

  const add = () => {
    const trimmed = input.trim();
    if (!trimmed) return;
    onChange([...features, trimmed]);
    setInput('');
  };

  const remove = (i) => onChange(features.filter((_, idx) => idx !== i));

  return (
    <div className="feature-editor">
      <div className="feature-input-row">
        <input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && (e.preventDefault(), add())}
          placeholder="Add a feature (press Enter)"
        />
        <button type="button" onClick={add} className="fe-add-btn">Add</button>
      </div>
      <ul className="feature-list">
        {features.map((f, i) => (
          <li key={i}>
            <span>✓ {f}</span>
            <button type="button" onClick={() => remove(i)} className="fe-remove">✕</button>
          </li>
        ))}
      </ul>
    </div>
  );
}

// ── Plan Form Modal ───────────────────────────────────────────────────────────
function PlanFormModal({ plan, onClose, onSaved }) {
  const isEdit = !!plan?._id;
  const [form, setForm] = useState(() => {
    if (plan) {
      return {
        planId: plan.planId || '',
        name: plan.name || '',
        displayName: plan.displayName || '',
        price: plan.price ?? 0,
        currency: plan.currency || 'INR',
        billingPeriod: plan.billingPeriod || 'monthly',
        color: plan.color || '#6366f1',
        features: plan.features || [],
        limits: { ...DEFAULT_LIMITS, ...(plan.limits || {}) },
        isActive: plan.isActive ?? true,
        sortOrder: plan.sortOrder ?? 0,
        razorpayPlanId: plan.razorpayPlanId || '',
      };
    }
    return { ...EMPTY_FORM, limits: { ...DEFAULT_LIMITS } };
  });
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const set = (key, val) => setForm((f) => ({ ...f, [key]: val }));
  const setLimit = (key, val) => setForm((f) => ({ ...f, limits: { ...f.limits, [key]: val } }));

  const handleSubmit = async (e) => {
    e.preventDefault();
    setLoading(true);
    setError('');
    try {
      const payload = {
        ...form,
        price: Number(form.price),
        sortOrder: Number(form.sortOrder),
        limits: {
          ...form.limits,
          maxListings: form.limits.maxListings === '' ? -1 : Number(form.limits.maxListings),
          maxLeads: form.limits.maxLeads === '' ? -1 : Number(form.limits.maxLeads),
        },
        razorpayPlanId: form.razorpayPlanId || null,
      };
      if (isEdit) {
        await api.patch(`/admin/plans/${plan._id}`, payload);
      } else {
        await api.post('/admin/plans', payload);
      }
      onSaved();
      onClose();
    } catch (err) {
      setError(err.response?.data?.message || 'Failed to save plan');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="modal-overlay" onClick={onClose}>
      <div className="modal plan-modal" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <h3>{isEdit ? 'Edit Plan' : 'Create New Plan'}</h3>
          <button className="modal-close" onClick={onClose}>✕</button>
        </div>
        <form className="modal-body plan-form" onSubmit={handleSubmit}>
          {error && <div className="form-error">{error}</div>}

          <div className="form-grid-2">
            <div className="field">
              <label>Plan ID <span className="req">*</span></label>
              <input
                value={form.planId}
                onChange={(e) => set('planId', e.target.value)}
                placeholder="e.g. premium_999"
                required
                disabled={isEdit}
              />
              {isEdit && <small>Plan ID cannot be changed after creation</small>}
            </div>
            <div className="field">
              <label>Display Name <span className="req">*</span></label>
              <input
                value={form.displayName}
                onChange={(e) => set('displayName', e.target.value)}
                placeholder="e.g. Premium Basic"
                required
              />
            </div>
          </div>

          <div className="form-grid-2">
            <div className="field">
              <label>Internal Name <span className="req">*</span></label>
              <input
                value={form.name}
                onChange={(e) => set('name', e.target.value)}
                placeholder="e.g. Premium Basic"
                required
              />
            </div>
            <div className="field">
              <label>Accent Color</label>
              <div className="color-row">
                <input
                  type="color"
                  value={form.color}
                  onChange={(e) => set('color', e.target.value)}
                  className="color-picker"
                />
                <input
                  value={form.color}
                  onChange={(e) => set('color', e.target.value)}
                  placeholder="#6366f1"
                />
              </div>
            </div>
          </div>

          <div className="form-grid-3">
            <div className="field">
              <label>Price <span className="req">*</span></label>
              <input
                type="number"
                min="0"
                value={form.price}
                onChange={(e) => set('price', e.target.value)}
                required
              />
            </div>
            <div className="field">
              <label>Currency</label>
              <select value={form.currency} onChange={(e) => set('currency', e.target.value)}>
                {CURRENCIES.map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
            </div>
            <div className="field">
              <label>Billing Period</label>
              <select value={form.billingPeriod} onChange={(e) => set('billingPeriod', e.target.value)}>
                {BILLING_PERIODS.map((b) => <option key={b} value={b}>{b}</option>)}
              </select>
            </div>
          </div>

          <div className="form-grid-2">
            <div className="field">
              <label>Sort Order</label>
              <input
                type="number"
                min="0"
                value={form.sortOrder}
                onChange={(e) => set('sortOrder', e.target.value)}
              />
            </div>
            <div className="field">
              <label>Razorpay Plan ID</label>
              <input
                value={form.razorpayPlanId}
                onChange={(e) => set('razorpayPlanId', e.target.value)}
                placeholder="Optional"
              />
            </div>
          </div>

          {/* Feature Restrictions */}
          <div className="section-divider">Feature Restrictions</div>
          <div className="form-grid-2">
            <div className="field">
              <label>Max Listings <small>(-1 = unlimited)</small></label>
              <input
                type="number"
                min="-1"
                value={form.limits.maxListings}
                onChange={(e) => setLimit('maxListings', e.target.value)}
              />
            </div>
            <div className="field">
              <label>Max Leads <small>(-1 = unlimited)</small></label>
              <input
                type="number"
                min="-1"
                value={form.limits.maxLeads}
                onChange={(e) => setLimit('maxLeads', e.target.value)}
              />
            </div>
          </div>

          <div className="toggle-grid">
            {[
              { key: 'aiMatching', label: 'AI Matching' },
              { key: 'analytics', label: 'Analytics' },
              { key: 'prioritySupport', label: 'Priority Support' },
              { key: 'dedicatedSupport', label: 'Dedicated Support' },
            ].map(({ key, label }) => (
              <label key={key} className="toggle-label">
                <input
                  type="checkbox"
                  checked={!!form.limits[key]}
                  onChange={(e) => setLimit(key, e.target.checked)}
                />
                <span className="toggle-text">{label}</span>
              </label>
            ))}
          </div>

          {/* Features List */}
          <div className="section-divider">Feature Bullets (shown to users)</div>
          <FeatureEditor
            features={form.features}
            onChange={(f) => set('features', f)}
          />

          <div className="field">
            <label className="toggle-label">
              <input
                type="checkbox"
                checked={form.isActive}
                onChange={(e) => set('isActive', e.target.checked)}
              />
              <span className="toggle-text">Plan is active (visible to users)</span>
            </label>
          </div>

          <div className="modal-footer">
            <button type="button" className="btn-secondary" onClick={onClose}>Cancel</button>
            <button type="submit" className="btn-primary" disabled={loading}>
              {loading ? 'Saving…' : isEdit ? 'Save Changes' : 'Create Plan'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

// ── Main Plans Page ───────────────────────────────────────────────────────────
export default function Plans() {
  const [plans, setPlans] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [showForm, setShowForm] = useState(false);
  const [editingPlan, setEditingPlan] = useState(null);

  const load = useCallback(() => {
    setLoading(true);
    setError(null);
    api.get('/admin/plans')
      .then((r) => {
        setPlans(r.data.data);
        setLoading(false);
      })
      .catch((err) => {
        setError(err.response?.data?.message || 'Failed to load plans');
        setLoading(false);
      });
  }, []);

  useEffect(() => { load(); }, [load]);

  const handleEdit = (plan) => {
    setEditingPlan(plan);
    setShowForm(true);
  };

  const handleCreate = () => {
    setEditingPlan(null);
    setShowForm(true);
  };

  const handleToggle = async (plan) => {
    try {
      await api.patch(`/admin/plans/${plan._id}`, { isActive: !plan.isActive });
      load();
    } catch (err) {
      alert(err.response?.data?.message || 'Failed to update plan');
    }
  };

  const handleDelete = async (plan) => {
    if (!confirm(`Delete plan "${plan.name}"? This cannot be undone.`)) return;
    try {
      await api.delete(`/admin/plans/${plan._id}`);
      load();
    } catch (err) {
      alert(err.response?.data?.message || 'Failed to delete plan');
    }
  };

  const totalMRR = plans.reduce((sum, p) => sum + (p.mrr || 0), 0);
  const totalSubscribers = plans.reduce((sum, p) => sum + (p.subscriberCount || 0), 0);

  return (
    <div className="page">
      <div className="page-header">
        <div>
          <h2>Plans &amp; Pricing</h2>
          <p className="page-subtitle">Manage subscription plans, pricing, and feature restrictions</p>
        </div>
        <button className="btn-primary" onClick={handleCreate}>+ New Plan</button>
      </div>

      {/* Summary Stats */}
      <div className="plans-summary">
        <div className="ps-card">
          <span className="ps-val">{plans.length}</span>
          <span className="ps-lbl">Total Plans</span>
        </div>
        <div className="ps-card">
          <span className="ps-val">{plans.filter((p) => p.isActive).length}</span>
          <span className="ps-lbl">Active Plans</span>
        </div>
        <div className="ps-card">
          <span className="ps-val">{totalSubscribers}</span>
          <span className="ps-lbl">Total Subscribers</span>
        </div>
        <div className="ps-card">
          <span className="ps-val">₹{totalMRR.toLocaleString('en-IN')}</span>
          <span className="ps-lbl">Total MRR</span>
        </div>
      </div>

      {loading ? (
        <div className="loading">Loading plans…</div>
      ) : error ? (
        <div className="error-box">
          <p>{error}</p>
          <button className="btn-secondary" onClick={load}>Retry</button>
        </div>
      ) : plans.length === 0 ? (
        <div className="empty-state">
          <p>No plans found. Create your first plan to get started.</p>
          <button className="btn-primary" onClick={handleCreate}>+ Create Plan</button>
        </div>
      ) : (
        <div className="plans-grid">
          {plans.map((plan) => (
            <PlanCard
              key={plan._id}
              plan={plan}
              onEdit={handleEdit}
              onToggle={handleToggle}
              onDelete={handleDelete}
            />
          ))}
        </div>
      )}

      {showForm && (
        <PlanFormModal
          plan={editingPlan}
          onClose={() => { setShowForm(false); setEditingPlan(null); }}
          onSaved={load}
        />
      )}
    </div>
  );
}
