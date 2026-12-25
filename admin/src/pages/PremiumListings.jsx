import { useState, useEffect } from 'react';
import api from '../api';

// ── tiny helpers ──────────────────────────────────────────────────────────────
const CATEGORIES = ['residential', 'commercial', 'industrial', 'agricultural', 'other'];
const SPONSOR_TYPES = ['featured', 'premium', 'sponsored'];
const CTA_ACTIONS = [
  { value: 'enquiry', label: 'Enquiry Form' },
  { value: 'url',     label: 'External URL' },
  { value: 'phone',   label: 'Phone Call' },
  { value: 'whatsapp',label: 'WhatsApp' },
];
const PLANS = [
  { id: 'premium_999',  label: 'Premium Basic', price: '₹999' },
  { id: 'premium_1999', label: 'Premium Pro',   price: '₹1999' },
];

const EMPTY_FORM = {
  title: '', subtitle: '', imageUrl: '',
  category: 'residential', sponsorType: 'premium',
  ctaText: 'View Details →', ctaAction: 'url', ctaValue: '',
  // UI-only helpers (not sent to API directly)
  _contactMode: 'url',   // 'url' | 'contact'
  _contactName: '',
  _contactPhone: '',
  _propertyUrl: '',
  targetPlans: ['premium_999', 'premium_1999'],
  displayOrder: 0, isActive: true,
  startDate: new Date().toISOString().split('T')[0], endDate: '',
};

// Encode contact info into ctaValue
const encodeContact = (name, phone) => `${name.trim()}||${phone.trim()}`;
// Decode ctaValue back to { name, phone }
const decodeContact = (val = '') => {
  const [name = '', phone = ''] = val.split('||');
  return { name, phone };
};

const sponsorBadge = {
  featured:  { bg: '#fef3c7', color: '#92400e', dot: '#f59e0b' },
  premium:   { bg: '#ede9fe', color: '#5b21b6', dot: '#7c3aed' },
  sponsored: { bg: '#dcfce7', color: '#166534', dot: '#22c55e' },
};
const categoryBadge = {
  residential:  { bg: '#dbeafe', color: '#1e40af' },
  commercial:   { bg: '#fce7f3', color: '#9d174d' },
  industrial:   { bg: '#ffedd5', color: '#9a3412' },
  agricultural: { bg: '#d1fae5', color: '#065f46' },
  other:        { bg: '#f1f5f9', color: '#475569' },
};

function Badge({ label, style }) {
  return (
    <span style={{
      display: 'inline-flex', alignItems: 'center', gap: 4,
      padding: '2px 10px', borderRadius: 999, fontSize: 11, fontWeight: 600,
      background: style.bg, color: style.color,
    }}>
      {style.dot && <span style={{ width: 6, height: 6, borderRadius: '50%', background: style.dot, display: 'inline-block' }} />}
      {label}
    </span>
  );
}

function Field({ label, required, children }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
      <label style={{ fontSize: 12, fontWeight: 600, color: '#374151', textTransform: 'uppercase', letterSpacing: '0.04em' }}>
        {label}{required && <span style={{ color: '#ef4444', marginLeft: 2 }}>*</span>}
      </label>
      {children}
    </div>
  );
}

const inputStyle = {
  width: '100%', padding: '9px 12px', border: '1px solid #e2e8f0',
  borderRadius: 8, fontSize: 14, outline: 'none', background: '#fff',
  color: '#1e293b', transition: 'border-color 0.15s, box-shadow 0.15s',
};

// ── Main component ────────────────────────────────────────────────────────────
export default function PremiumListings() {
  const [listings, setListings]       = useState([]);
  const [loading, setLoading]         = useState(true);
  const [error, setError]             = useState('');
  const [showModal, setShowModal]     = useState(false);
  const [editingListing, setEditing]  = useState(null);
  const [filters, setFilters]         = useState({ isActive: '', category: '', sponsorType: '' });
  const [formData, setForm]           = useState(EMPTY_FORM);
  const [focusedField, setFocused]    = useState('');
  const [lastRefreshed, setLastRefreshed] = useState(null);

  // Auto-refresh every 30 seconds to pick up impression/click updates from the app
  useEffect(() => {
    fetchListings();
    const interval = setInterval(fetchListings, 30_000);
    return () => clearInterval(interval);
  }, [filters]); // eslint-disable-line

  const fetchListings = async () => {
    try {
      setLoading(true); setError('');
      const params = new URLSearchParams();
      if (filters.isActive)    params.append('isActive',    filters.isActive);
      if (filters.category)    params.append('category',    filters.category);
      if (filters.sponsorType) params.append('sponsorType', filters.sponsorType);
      const res = await api.get(`/premium-listings?${params.toString()}`);
      setListings(res.data.data || []);
      setLastRefreshed(new Date());
    } catch (err) {
      setError(err.response?.data?.message || err.message || 'Failed to fetch premium listings');
    } finally { setLoading(false); }
  };

  const resetForm = () => { setEditing(null); setForm(EMPTY_FORM); };

  const openAdd = () => { resetForm(); setShowModal(true); };

  const handleEdit = (listing) => {
    setEditing(listing);
    const isContact = listing.ctaAction === 'phone' || listing.ctaAction === 'whatsapp';
    const { name, phone } = isContact ? decodeContact(listing.ctaValue) : { name: '', phone: '' };
    setForm({
      title: listing.title, subtitle: listing.subtitle, imageUrl: listing.imageUrl,
      category: listing.category, sponsorType: listing.sponsorType,
      ctaText: listing.ctaText, ctaAction: listing.ctaAction, ctaValue: listing.ctaValue,
      _contactMode: isContact ? 'contact' : 'url',
      _contactName: name,
      _contactPhone: phone,
      _propertyUrl: isContact ? '' : (listing.ctaValue || ''),
      targetPlans: listing.targetPlans, displayOrder: listing.displayOrder,
      isActive: listing.isActive,
      startDate: listing.startDate ? new Date(listing.startDate).toISOString().split('T')[0] : '',
      endDate:   listing.endDate   ? new Date(listing.endDate).toISOString().split('T')[0]   : '',
    });
    setShowModal(true);
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Delete this premium listing?')) return;
    try { await api.delete(`/premium-listings/${id}`); fetchListings(); }
    catch (err) { setError(err.response?.data?.message || 'Failed to delete listing'); }
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    try {
      // Build the real ctaAction + ctaValue from the UI mode helpers
      let ctaAction = formData.ctaAction;
      let ctaValue  = formData.ctaValue;

      if (formData._contactMode === 'contact') {
        ctaAction = 'phone';
        ctaValue  = encodeContact(formData._contactName, formData._contactPhone);
      } else {
        ctaAction = 'url';
        ctaValue  = formData._propertyUrl;
      }

      // Strip UI-only keys before sending
      const { _contactMode, _contactName, _contactPhone, _propertyUrl, ...rest } = formData;
      const payload = { ...rest, ctaAction, ctaValue, endDate: formData.endDate || null };

      if (editingListing) await api.put(`/premium-listings/${editingListing._id}`, payload);
      else                await api.post('/premium-listings', payload);
      setShowModal(false); resetForm(); fetchListings();
    } catch (err) { setError(err.response?.data?.message || 'Failed to save listing'); }
  };

  const togglePlan = (plan) =>
    setForm((prev) => ({
      ...prev,
      targetPlans: prev.targetPlans.includes(plan)
        ? prev.targetPlans.filter((p) => p !== plan)
        : [...prev.targetPlans, plan],
    }));

  const set = (key, val) => setForm((prev) => ({ ...prev, [key]: val }));

  // stats
  const total   = listings.length;
  const active  = listings.filter((l) => l.isActive).length;
  const totalImp = listings.reduce((s, l) => s + (l.impressions || 0), 0);
  const totalClk = listings.reduce((s, l) => s + (l.clicks || 0), 0);

  return (
    <div style={{ padding: '28px 24px', maxWidth: 1280 }}>

      {/* ── Header ── */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: 24, flexWrap: 'wrap', gap: 12 }}>
        <div>
          <h2 style={{ fontSize: 22, fontWeight: 700, margin: 0 }}>⭐ Premium Listings</h2>
          <p style={{ color: '#64748b', fontSize: 13, marginTop: 4 }}>Manage sponsored and featured property listings</p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
          {/* Last refreshed + manual refresh */}
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            {lastRefreshed && (
              <span style={{ fontSize: 11, color: '#94a3b8' }}>
                Updated {lastRefreshed.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' })}
              </span>
            )}
            <button
              onClick={fetchListings}
              disabled={loading}
              title="Refresh impressions & clicks"
              style={{
                display: 'inline-flex', alignItems: 'center', gap: 5,
                background: '#f1f5f9', color: '#475569',
                border: '1px solid #e2e8f0', borderRadius: 8, padding: '7px 12px',
                fontSize: 13, fontWeight: 600, cursor: loading ? 'not-allowed' : 'pointer',
                opacity: loading ? 0.6 : 1,
              }}
            >
              <span style={{ display: 'inline-block', animation: loading ? 'spin 1s linear infinite' : 'none' }}>↻</span>
              Refresh
            </button>
          </div>
          <button onClick={openAdd} style={{
            display: 'inline-flex', alignItems: 'center', gap: 6,
            background: 'linear-gradient(135deg,#6366f1,#4f46e5)', color: '#fff',
            border: 'none', borderRadius: 10, padding: '10px 18px',
            fontSize: 14, fontWeight: 600, cursor: 'pointer',
            boxShadow: '0 2px 8px rgba(99,102,241,0.35)',
          }}>
            <span style={{ fontSize: 18, lineHeight: 1 }}>+</span> Add Premium Listing
          </button>
        </div>
      </div>
      <style>{`@keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }`}</style>

      {/* ── Error ── */}
      {error && (
        <div style={{
          background: '#fef2f2', border: '1px solid #fecaca', color: '#dc2626',
          borderRadius: 10, padding: '12px 16px', marginBottom: 16,
          display: 'flex', justifyContent: 'space-between', alignItems: 'center',
        }}>
          <span>{error}</span>
          <button onClick={() => setError('')} style={{ background: 'none', border: 'none', cursor: 'pointer', color: '#dc2626', fontSize: 18 }}>×</button>
        </div>
      )}

      {/* ── Stats row ── */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill,minmax(160px,1fr))', gap: 14, marginBottom: 20 }}>
        {[
          { label: 'Total Listings', value: total,    icon: '📋', color: '#6366f1' },
          { label: 'Active',         value: active,   icon: '✅', color: '#22c55e' },
          { label: 'Impressions',    value: totalImp, icon: '👁️', color: '#f59e0b' },
          { label: 'Clicks',         value: totalClk, icon: '🖱️', color: '#3b82f6' },
        ].map((s) => (
          <div key={s.label} style={{
            background: '#fff', borderRadius: 12, padding: '16px 18px',
            boxShadow: '0 1px 3px rgba(0,0,0,0.07)', display: 'flex', alignItems: 'center', gap: 12,
          }}>
            <div style={{ fontSize: 26 }}>{s.icon}</div>
            <div>
              <div style={{ fontSize: 22, fontWeight: 700, color: s.color }}>{s.value}</div>
              <div style={{ fontSize: 11, color: '#94a3b8', fontWeight: 600, textTransform: 'uppercase', letterSpacing: '0.04em' }}>{s.label}</div>
            </div>
          </div>
        ))}
      </div>

      {/* ── Filters ── */}
      <div style={{
        background: '#fff', borderRadius: 12, padding: '14px 16px',
        boxShadow: '0 1px 3px rgba(0,0,0,0.07)', marginBottom: 16,
        display: 'flex', gap: 10, flexWrap: 'wrap', alignItems: 'center',
      }}>
        <span style={{ fontSize: 12, fontWeight: 600, color: '#94a3b8', textTransform: 'uppercase', letterSpacing: '0.05em', marginRight: 4 }}>Filter</span>
        {[
          { key: 'isActive', options: [['', 'All Status'], ['true', 'Active'], ['false', 'Inactive']] },
          { key: 'category', options: [['', 'All Categories'], ...CATEGORIES.map((c) => [c, c.charAt(0).toUpperCase() + c.slice(1)])] },
          { key: 'sponsorType', options: [['', 'All Types'], ...SPONSOR_TYPES.map((t) => [t, t.charAt(0).toUpperCase() + t.slice(1)])] },
        ].map(({ key, options }) => (
          <select key={key}
            value={filters[key]}
            onChange={(e) => setFilters({ ...filters, [key]: e.target.value })}
            style={{
              border: '1px solid #e2e8f0', borderRadius: 8, padding: '7px 12px',
              fontSize: 13, color: '#374151', background: '#f8fafc', cursor: 'pointer', outline: 'none',
            }}
          >
            {options.map(([val, lbl]) => <option key={val} value={val}>{lbl}</option>)}
          </select>
        ))}
        {(filters.isActive || filters.category || filters.sponsorType) && (
          <button onClick={() => setFilters({ isActive: '', category: '', sponsorType: '' })}
            style={{ fontSize: 12, color: '#6366f1', background: 'none', border: 'none', cursor: 'pointer', fontWeight: 600 }}>
            Clear filters
          </button>
        )}
      </div>

      {/* ── Table ── */}
      {loading ? (
        <div style={{ textAlign: 'center', padding: '60px 0', color: '#94a3b8' }}>
          <div style={{ fontSize: 32, marginBottom: 8 }}>⏳</div>Loading listings…
        </div>
      ) : listings.length === 0 ? (
        <div style={{
          background: '#fff', borderRadius: 12, padding: '60px 24px', textAlign: 'center',
          boxShadow: '0 1px 3px rgba(0,0,0,0.07)',
        }}>
          <div style={{ fontSize: 48, marginBottom: 12 }}>⭐</div>
          <div style={{ fontSize: 16, fontWeight: 600, color: '#374151', marginBottom: 6 }}>No premium listings yet</div>
          <div style={{ color: '#94a3b8', fontSize: 13, marginBottom: 20 }}>Create your first sponsored listing to get started.</div>
          <button onClick={openAdd} style={{
            background: '#6366f1', color: '#fff', border: 'none', borderRadius: 8,
            padding: '10px 20px', fontSize: 14, fontWeight: 600, cursor: 'pointer',
          }}>+ Add Premium Listing</button>
        </div>
      ) : (
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                {['Listing', 'Category', 'Type', 'CTA', 'Target Plans', 'Status', 'Impressions', 'Clicks', 'Order', 'Actions'].map((h) => (
                  <th key={h}>{h}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {listings.map((l) => (
                <tr key={l._id}>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                      {l.imageUrl && (
                        <img src={l.imageUrl} alt="" style={{ width: 40, height: 40, borderRadius: 8, objectFit: 'cover', flexShrink: 0 }}
                          onError={(e) => { e.target.style.display = 'none'; }} />
                      )}
                      <div>
                        <div style={{ fontWeight: 600, fontSize: 13 }}>{l.title}</div>
                        <div style={{ color: '#94a3b8', fontSize: 11, marginTop: 1 }}>{l.subtitle}</div>
                      </div>
                    </div>
                  </td>
                  <td><Badge label={l.category} style={categoryBadge[l.category] || categoryBadge.other} /></td>
                  <td><Badge label={l.sponsorType} style={sponsorBadge[l.sponsorType] || sponsorBadge.premium} /></td>
                  <td style={{ maxWidth: 180 }}>
                    {l.ctaAction === 'phone' || l.ctaAction === 'whatsapp' ? (() => {
                      const { name, phone } = decodeContact(l.ctaValue);
                      return (
                        <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
                          <span style={{ fontWeight: 600, fontSize: 12, color: '#374151' }}>{name || '—'}</span>
                          <a href={`tel:${phone}`} style={{ fontSize: 11, color: '#6366f1', textDecoration: 'none', fontWeight: 600 }}>{phone}</a>
                        </div>
                      );
                    })() : l.ctaAction === 'url' ? (
                      <a href={l.ctaValue} target="_blank" rel="noopener noreferrer"
                        style={{ fontSize: 11, color: '#3b82f6', textDecoration: 'none', fontWeight: 600,
                          display: 'block', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', maxWidth: 160 }}
                        title={l.ctaValue}>
                        🔗 {l.ctaValue}
                      </a>
                    ) : (
                      <span style={{ fontSize: 11, color: '#94a3b8' }}>Enquiry form</span>
                    )}
                  </td>
                  <td style={{ fontSize: 11, color: '#64748b', maxWidth: 160 }}>
                    <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4 }}>
                      {l.targetPlans.map((p) => (
                        <span key={p} style={{ background: '#f1f5f9', borderRadius: 4, padding: '2px 6px', fontSize: 10, fontWeight: 600 }}>{p}</span>
                      ))}
                    </div>
                  </td>
                  <td>
                    <span style={{
                      display: 'inline-flex', alignItems: 'center', gap: 4,
                      padding: '3px 10px', borderRadius: 999, fontSize: 11, fontWeight: 600,
                      background: l.isActive ? '#dcfce7' : '#fee2e2',
                      color: l.isActive ? '#166534' : '#dc2626',
                    }}>
                      <span style={{ width: 6, height: 6, borderRadius: '50%', background: l.isActive ? '#22c55e' : '#ef4444', display: 'inline-block' }} />
                      {l.isActive ? 'Active' : 'Inactive'}
                    </span>
                  </td>
                  <td style={{ fontWeight: 600 }}>
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <span style={{ fontSize: 14 }}>👁️</span>
                      {(l.impressions || 0).toLocaleString()}
                    </span>
                  </td>
                  <td style={{ fontWeight: 600 }}>
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <span style={{ fontSize: 14 }}>🖱️</span>
                      {(l.clicks || 0).toLocaleString()}
                    </span>
                  </td>
                  <td>
                    <span style={{ background: '#f1f5f9', borderRadius: 6, padding: '3px 8px', fontSize: 12, fontWeight: 700, color: '#475569' }}>
                      #{l.displayOrder}
                    </span>
                  </td>
                  <td>
                    <div style={{ display: 'flex', gap: 6 }}>
                      <button onClick={() => handleEdit(l)} style={{
                        padding: '5px 12px', background: '#ede9fe', color: '#5b21b6',
                        border: 'none', borderRadius: 6, fontSize: 12, fontWeight: 600, cursor: 'pointer',
                      }}>Edit</button>
                      <button onClick={() => handleDelete(l._id)} style={{
                        padding: '5px 12px', background: '#fee2e2', color: '#dc2626',
                        border: 'none', borderRadius: 6, fontSize: 12, fontWeight: 600, cursor: 'pointer',
                      }}>Delete</button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* ── Modal ── */}
      {showModal && (
        <div style={{
          position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.55)',
          display: 'flex', alignItems: 'center', justifyContent: 'center',
          zIndex: 50, padding: 16, backdropFilter: 'blur(2px)',
        }}>
          <div style={{
            background: '#fff', borderRadius: 16, width: '100%', maxWidth: 640,
            maxHeight: '92vh', overflowY: 'auto',
            boxShadow: '0 20px 60px rgba(0,0,0,0.2)',
          }}>
            {/* Modal header */}
            <div style={{
              display: 'flex', justifyContent: 'space-between', alignItems: 'center',
              padding: '20px 24px', borderBottom: '1px solid #f1f5f9',
              position: 'sticky', top: 0, background: '#fff', zIndex: 1, borderRadius: '16px 16px 0 0',
            }}>
              <div>
                <h3 style={{ fontSize: 17, fontWeight: 700, margin: 0 }}>
                  {editingListing ? '✏️ Edit Premium Listing' : '✨ New Premium Listing'}
                </h3>
                <p style={{ fontSize: 12, color: '#94a3b8', margin: '3px 0 0' }}>
                  {editingListing ? 'Update the listing details below' : 'Fill in the details to create a new sponsored listing'}
                </p>
              </div>
              <button onClick={() => { setShowModal(false); resetForm(); }} style={{
                background: '#f1f5f9', border: 'none', borderRadius: 8,
                width: 32, height: 32, fontSize: 18, cursor: 'pointer', color: '#64748b',
                display: 'flex', alignItems: 'center', justifyContent: 'center',
              }}>×</button>
            </div>

            <form onSubmit={handleSubmit} style={{ padding: '20px 24px', display: 'flex', flexDirection: 'column', gap: 18 }}>

              {/* Section: Basic Info */}
              <div style={{ background: '#f8fafc', borderRadius: 10, padding: '14px 16px', display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div style={{ fontSize: 11, fontWeight: 700, color: '#6366f1', textTransform: 'uppercase', letterSpacing: '0.06em' }}>📝 Basic Info</div>

                <Field label="Title" required>
                  <input type="text" required value={formData.title}
                    onChange={(e) => set('title', e.target.value)}
                    onFocus={() => setFocused('title')} onBlur={() => setFocused('')}
                    placeholder="e.g. Luxury Apartments in Bandra"
                    style={{ ...inputStyle, borderColor: focusedField === 'title' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'title' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                  />
                </Field>

                <Field label="Subtitle" required>
                  <input type="text" required value={formData.subtitle}
                    onChange={(e) => set('subtitle', e.target.value)}
                    onFocus={() => setFocused('subtitle')} onBlur={() => setFocused('')}
                    placeholder="e.g. Starting from ₹1.2 Cr · Sea-facing units"
                    style={{ ...inputStyle, borderColor: focusedField === 'subtitle' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'subtitle' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                  />
                </Field>

                <Field label="Image URL" required>
                  <input type="url" required value={formData.imageUrl}
                    onChange={(e) => set('imageUrl', e.target.value)}
                    onFocus={() => setFocused('imageUrl')} onBlur={() => setFocused('')}
                    placeholder="https://example.com/image.jpg"
                    style={{ ...inputStyle, borderColor: focusedField === 'imageUrl' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'imageUrl' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                  />
                  {formData.imageUrl && (
                    <div style={{ marginTop: 8, borderRadius: 8, overflow: 'hidden', height: 80, background: '#f1f5f9' }}>
                      <img src={formData.imageUrl} alt="Preview"
                        style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                        onError={(e) => { e.target.parentElement.style.display = 'none'; }} />
                    </div>
                  )}
                </Field>
              </div>

              {/* Section: Classification */}
              <div style={{ background: '#f8fafc', borderRadius: 10, padding: '14px 16px', display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div style={{ fontSize: 11, fontWeight: 700, color: '#6366f1', textTransform: 'uppercase', letterSpacing: '0.06em' }}>🏷️ Classification</div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
                  <Field label="Category" required>
                    <select value={formData.category} onChange={(e) => set('category', e.target.value)} style={inputStyle}>
                      {CATEGORIES.map((c) => <option key={c} value={c}>{c.charAt(0).toUpperCase() + c.slice(1)}</option>)}
                    </select>
                  </Field>
                  <Field label="Sponsor Type" required>
                    <select value={formData.sponsorType} onChange={(e) => set('sponsorType', e.target.value)} style={inputStyle}>
                      {SPONSOR_TYPES.map((t) => <option key={t} value={t}>{t.charAt(0).toUpperCase() + t.slice(1)}</option>)}
                    </select>
                  </Field>
                </div>
              </div>

              {/* Section: CTA */}
              <div style={{ background: '#f8fafc', borderRadius: 10, padding: '14px 16px', display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div style={{ fontSize: 11, fontWeight: 700, color: '#6366f1', textTransform: 'uppercase', letterSpacing: '0.06em' }}>🔗 Call to Action</div>

                {/* CTA Text */}
                <Field label="Button Text" required>
                  <input type="text" required value={formData.ctaText}
                    onChange={(e) => set('ctaText', e.target.value)}
                    onFocus={() => setFocused('ctaText')} onBlur={() => setFocused('')}
                    placeholder="e.g. View Details →"
                    style={{ ...inputStyle, borderColor: focusedField === 'ctaText' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'ctaText' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                  />
                </Field>

                {/* Mode toggle */}
                <div>
                  <div style={{ fontSize: 12, fontWeight: 600, color: '#374151', textTransform: 'uppercase', letterSpacing: '0.04em', marginBottom: 8 }}>
                    Action Type <span style={{ color: '#ef4444' }}>*</span>
                  </div>
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
                    {[
                      { mode: 'contact', icon: '📞', title: 'Contact Info', desc: 'Show name & phone number' },
                      { mode: 'url',     icon: '🔗', title: 'Property URL', desc: 'Redirect to a webpage' },
                    ].map(({ mode, icon, title, desc }) => {
                      const active = formData._contactMode === mode;
                      return (
                        <button key={mode} type="button"
                          onClick={() => set('_contactMode', mode)}
                          style={{
                            display: 'flex', alignItems: 'center', gap: 10, padding: '12px 14px',
                            borderRadius: 10, border: `2px solid ${active ? '#6366f1' : '#e2e8f0'}`,
                            background: active ? '#ede9fe' : '#fff', cursor: 'pointer',
                            transition: 'all 0.15s', textAlign: 'left',
                          }}>
                          <span style={{ fontSize: 22 }}>{icon}</span>
                          <div>
                            <div style={{ fontWeight: 600, fontSize: 13, color: active ? '#5b21b6' : '#374151' }}>{title}</div>
                            <div style={{ fontSize: 11, color: active ? '#7c3aed' : '#94a3b8' }}>{desc}</div>
                          </div>
                          {active && (
                            <span style={{ marginLeft: 'auto', width: 18, height: 18, borderRadius: '50%', background: '#6366f1', display: 'flex', alignItems: 'center', justifyContent: 'center', flexShrink: 0 }}>
                              <span style={{ color: '#fff', fontSize: 11, fontWeight: 700 }}>✓</span>
                            </span>
                          )}
                        </button>
                      );
                    })}
                  </div>
                </div>

                {/* Contact fields */}
                {formData._contactMode === 'contact' && (
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12, padding: '12px 14px', background: '#ede9fe', borderRadius: 10, border: '1px solid #c4b5fd' }}>
                    <Field label="Contact Name" required>
                      <input type="text" required value={formData._contactName}
                        onChange={(e) => set('_contactName', e.target.value)}
                        onFocus={() => setFocused('cname')} onBlur={() => setFocused('')}
                        placeholder="e.g. Rahul Sharma"
                        style={{ ...inputStyle, borderColor: focusedField === 'cname' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'cname' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                      />
                    </Field>
                    <Field label="Phone Number" required>
                      <input type="tel" required value={formData._contactPhone}
                        onChange={(e) => set('_contactPhone', e.target.value)}
                        onFocus={() => setFocused('cphone')} onBlur={() => setFocused('')}
                        placeholder="+919876543210"
                        style={{ ...inputStyle, borderColor: focusedField === 'cphone' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'cphone' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                      />
                    </Field>
                    <div style={{ gridColumn: '1/-1', fontSize: 11, color: '#7c3aed', display: 'flex', alignItems: 'center', gap: 4 }}>
                      <span>ℹ️</span> Users will see the contact name and can call or WhatsApp this number directly.
                    </div>
                  </div>
                )}

                {/* URL field */}
                {formData._contactMode === 'url' && (
                  <div style={{ padding: '12px 14px', background: '#eff6ff', borderRadius: 10, border: '1px solid #bfdbfe' }}>
                    <Field label="Property Page URL" required>
                      <input type="url" required value={formData._propertyUrl}
                        onChange={(e) => set('_propertyUrl', e.target.value)}
                        onFocus={() => setFocused('purl')} onBlur={() => setFocused('')}
                        placeholder="https://example.com/property/123"
                        style={{ ...inputStyle, borderColor: focusedField === 'purl' ? '#3b82f6' : '#e2e8f0', boxShadow: focusedField === 'purl' ? '0 0 0 3px rgba(59,130,246,0.12)' : 'none' }}
                      />
                    </Field>
                    <div style={{ fontSize: 11, color: '#2563eb', marginTop: 8, display: 'flex', alignItems: 'center', gap: 4 }}>
                      <span>ℹ️</span> Clicking the CTA button will open this URL in a new tab.
                    </div>
                  </div>
                )}
              </div>

              {/* Section: Target Plans — removed: listings now shown to all users */}

              {/* Section: Settings */}
              <div style={{ background: '#f8fafc', borderRadius: 10, padding: '14px 16px', display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div style={{ fontSize: 11, fontWeight: 700, color: '#6366f1', textTransform: 'uppercase', letterSpacing: '0.06em' }}>⚙️ Settings</div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
                  <Field label="Display Order">
                    <input type="number" value={formData.displayOrder}
                      onChange={(e) => set('displayOrder', parseInt(e.target.value) || 0)}
                      onFocus={() => setFocused('order')} onBlur={() => setFocused('')}
                      style={{ ...inputStyle, borderColor: focusedField === 'order' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'order' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                    />
                  </Field>
                  <div style={{ display: 'flex', alignItems: 'flex-end', paddingBottom: 2 }}>
                    <label style={{
                      display: 'flex', alignItems: 'center', gap: 10, cursor: 'pointer',
                      padding: '10px 14px', borderRadius: 10, border: `2px solid ${formData.isActive ? '#22c55e' : '#e2e8f0'}`,
                      background: formData.isActive ? '#dcfce7' : '#fff', transition: 'all 0.15s', width: '100%',
                    }}>
                      <input type="checkbox" checked={formData.isActive}
                        onChange={(e) => set('isActive', e.target.checked)}
                        style={{ width: 16, height: 16, accentColor: '#22c55e' }} />
                      <div>
                        <div style={{ fontWeight: 600, fontSize: 13, color: formData.isActive ? '#166534' : '#374151' }}>Active</div>
                        <div style={{ fontSize: 11, color: formData.isActive ? '#16a34a' : '#94a3b8' }}>
                          {formData.isActive ? 'Visible to users' : 'Hidden from users'}
                        </div>
                      </div>
                    </label>
                  </div>
                </div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
                  <Field label="Start Date">
                    <input type="date" value={formData.startDate}
                      onChange={(e) => set('startDate', e.target.value)}
                      onFocus={() => setFocused('startDate')} onBlur={() => setFocused('')}
                      style={{ ...inputStyle, borderColor: focusedField === 'startDate' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'startDate' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                    />
                  </Field>
                  <Field label="End Date (optional)">
                    <input type="date" value={formData.endDate}
                      onChange={(e) => set('endDate', e.target.value)}
                      onFocus={() => setFocused('endDate')} onBlur={() => setFocused('')}
                      style={{ ...inputStyle, borderColor: focusedField === 'endDate' ? '#6366f1' : '#e2e8f0', boxShadow: focusedField === 'endDate' ? '0 0 0 3px rgba(99,102,241,0.12)' : 'none' }}
                    />
                  </Field>
                </div>
              </div>

              {/* Footer */}
              <div style={{
                display: 'flex', justifyContent: 'flex-end', gap: 10,
                paddingTop: 4, borderTop: '1px solid #f1f5f9', marginTop: 4,
              }}>
                <button type="button" onClick={() => { setShowModal(false); resetForm(); }} style={{
                  padding: '10px 20px', border: '1px solid #e2e8f0', borderRadius: 8,
                  background: '#fff', color: '#374151', fontSize: 14, fontWeight: 600, cursor: 'pointer',
                }}>Cancel</button>
                <button type="submit" style={{
                  padding: '10px 24px', border: 'none', borderRadius: 8,
                  background: 'linear-gradient(135deg,#6366f1,#4f46e5)', color: '#fff',
                  fontSize: 14, fontWeight: 600, cursor: 'pointer',
                  boxShadow: '0 2px 8px rgba(99,102,241,0.35)',
                }}>
                  {editingListing ? '💾 Update Listing' : '✨ Create Listing'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
