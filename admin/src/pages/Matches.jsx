import { useEffect, useState } from 'react';
import api from '../api';
import Pagination from '../components/Pagination';

// ── Helpers ──────────────────────────────────────────────────────────────────

function formatBudget(min, max) {
  const fmt = (n) => {
    if (!n) return null;
    if (n >= 10_000_000) return `₹${(n / 10_000_000).toFixed(1)}Cr`;
    if (n >= 100_000) return `₹${(n / 100_000).toFixed(1)}L`;
    return `₹${n.toLocaleString()}`;
  };
  const lo = fmt(min);
  const hi = fmt(max);
  if (!lo) return '—';
  return hi && max !== min ? `${lo} – ${hi}` : lo;
}

function ListingCard({ listing, label, labelColor, matchText }) {
  if (!listing || Object.keys(listing).length === 0) {
    return (
      <div className="match-listing-card match-listing-empty">
        <span className="match-listing-label" style={{ background: labelColor }}>{label}</span>
        {matchText ? (
          <p className="match-listing-na" style={{ color: '#666', fontStyle: 'normal', fontSize: '12px' }}>{matchText}</p>
        ) : (
          <p className="match-listing-na">Listing deleted / not available</p>
        )}
      </div>
    );
  }

  const isAvailability = listing.classification === 'availability';
  const owner = listing.userId;

  return (
    <div className={`match-listing-card ${isAvailability ? 'card-availability' : 'card-requirement'}`}>
      <span className="match-listing-label" style={{ background: labelColor }}>{label}</span>

      {/* Classification badge */}
      <div className="match-listing-classification">
        <span className={`classification-badge ${isAvailability ? 'badge-avail' : 'badge-req'}`}>
          {isAvailability ? '🏠 Availability' : '🔍 Requirement'}
        </span>
      </div>

      {/* Title / type */}
      <p className="match-listing-title">
        {listing.displayTitle || `${listing.configuration || ''} ${listing.subType || listing.propertyType || ''}`.trim() || '—'}
      </p>

      <div className="match-listing-meta">
        <span>📍 {listing.location || '—'}</span>
        <span>💰 {formatBudget(listing.budgetMin, listing.budgetMax)}</span>
        {listing.size > 0 && <span>📐 {listing.size} {listing.sizeUnit || 'sqft'}</span>}
        {listing.dealType && <span>🤝 {listing.dealType}</span>}
      </div>

      {/* Owner info */}
      {owner && (
        <div className="match-listing-owner">
          <span>👤 {owner.fullName || owner.email || '—'}</span>
          {owner.phone && <span>📞 {owner.phone}</span>}
        </div>
      )}

      {/* Contact on listing */}
      {listing.contactPhone && listing.contactPhone !== owner?.phone && (
        <div className="match-listing-contact">
          Contact: {listing.contactName || ''} {listing.contactPhone}
        </div>
      )}
    </div>
  );
}

function ScoreBar({ percent, tagColorHex }) {
  // Convert Flutter hex color to CSS
  const cssColor = tagColorHex
    ? '#' + tagColorHex.replace('0xFF', '').replace('0xff', '')
    : '#9e9e9e';

  return (
    <div className="match-score-bar-wrap">
      <div className="match-score-bar-track">
        <div
          className="match-score-bar-fill"
          style={{ width: `${Math.min(percent, 100)}%`, background: cssColor }}
        />
      </div>
      <span className="match-score-pct" style={{ color: cssColor }}>{percent}%</span>
    </div>
  );
}

function MatchRow({ match, onDelete }) {
  const [expanded, setExpanded] = useState(false);
  const percent = Math.round((match.barPercent || 0) * 100);

  // Determine which listing is availability and which is requirement
  const sourceListing = match.sourceListing;
  const matchedListing = match.matchedListing;

  const sourceClass = sourceListing?.classification
    || (match.matchText?.includes('your availability') ? 'availability' : match.matchText?.includes('your requirement') ? 'requirement' : 'unknown');
  const matchedClass = matchedListing?.classification
    || (sourceClass === 'availability' ? 'requirement' : sourceClass === 'requirement' ? 'availability' : 'unknown');

  // User who owns this match record sees their sourceId listing
  const matchOwner = match.userId;

  return (
    <div className="match-row">
      {/* ── Header row ── */}
      <div className="match-row-header" onClick={() => setExpanded((e) => !e)}>
        {/* Owner */}
        <div className="match-col match-col-owner">
          <span className="match-col-label">Match Owner</span>
          <span className="match-owner-name">{matchOwner?.fullName || matchOwner?.email || '—'}</span>
          {matchOwner?.phone && <span className="match-owner-phone">{matchOwner.phone}</span>}
        </div>

        {/* Source listing summary */}
        <div className="match-col match-col-source">
          <span className="match-col-label">Their Listing ({sourceClass})</span>
          <span className="match-summary-text">
            {sourceListing
              ? (sourceListing.displayTitle || `${sourceListing.configuration || ''} ${sourceListing.subType || ''}`.trim() || sourceListing.propertyType)
              : match.matchText
                ? <span style={{ fontSize: '11px', color: '#888' }}>{match.matchText.split('\n')[1]?.replace(/"/g, '') || '—'}</span>
                : <em className="na-text">Listing deleted</em>
            }
          </span>
          {sourceListing && <span className="match-loc-text">📍 {sourceListing.location}</span>}
        </div>

        {/* Arrow */}
        <div className="match-col match-col-arrow">
          <span className="match-arrow">↔</span>
        </div>

        {/* Matched listing summary */}
        <div className="match-col match-col-matched">
          <span className="match-col-label">Matched With ({matchedClass})</span>
          <span className="match-summary-text">
            {matchedListing
              ? (matchedListing.displayTitle || `${matchedListing.configuration || ''} ${matchedListing.subType || ''}`.trim() || matchedListing.propertyType)
              : <em className="na-text">Listing deleted</em>
            }
          </span>
          {matchedListing && <span className="match-loc-text">📍 {matchedListing.location || matchedListing.location}</span>}
        </div>

        {/* Score */}
        <div className="match-col match-col-score">
          <span className="match-col-label">Score</span>
          <ScoreBar percent={percent} tagColorHex={match.tagColorHex} />
        </div>

        {/* Flags */}
        <div className="match-col match-col-flags">
          {match.interestedSelected && <span className="flag flag-interested" title="Interested">⭐ Interested</span>}
          {match.viewed && <span className="flag flag-viewed" title="Viewed">👁 Viewed</span>}
        </div>

        {/* Actions */}
        <div className="match-col match-col-actions">
          <button className="btn-expand" onClick={(e) => { e.stopPropagation(); setExpanded((v) => !v); }}>
            {expanded ? '▲ Less' : '▼ More'}
          </button>
          <button className="btn-delete" onClick={(e) => { e.stopPropagation(); onDelete(match._id); }}>🗑</button>
        </div>
      </div>

      {/* ── Expanded detail ── */}
      {expanded && (
        <div className="match-row-detail">
          <div className="match-listings-grid">
            <ListingCard
              listing={sourceListing}
              label={`Source (${sourceClass})`}
              labelColor={sourceClass === 'availability' ? '#2e7d32' : '#1565c0'}
              matchText={match.matchText}
            />
            <div className="match-listings-divider">
              <div className="match-score-circle" style={{
                borderColor: '#' + (match.tagColorHex || '0xFF9E9E9E').replace('0xFF', '').replace('0xff', '')
              }}>
                <span>{percent}%</span>
                <small>match</small>
              </div>
            </div>
            <ListingCard
              listing={matchedListing}
              label={`Matched (${matchedClass})`}
              labelColor={matchedClass === 'availability' ? '#2e7d32' : '#1565c0'}
            />
          </div>

          {/* Score breakdown */}
          {match.scoreBreakdown?.length > 0 && (
            <div className="match-breakdown">
              <h4>Score Breakdown</h4>
              <div className="breakdown-grid">
                {match.scoreBreakdown.map((b, i) => (
                  <div key={i} className="breakdown-item">
                    <div className="breakdown-header">
                      <span className="breakdown-category">{b.category}</span>
                    </div>
                    <div className="breakdown-bar-track">
                      <div
                        className="breakdown-bar-fill"
                        style={{
                          width: `${Math.round((b.barValue || 0) * 100)}%`,
                          background: '#' + (b.colorHex || '0xFF9E9E9E').replace('0xFF', '').replace('0xff', ''),
                        }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          <div className="match-meta-row">
            <span>Created: {new Date(match.createdAt).toLocaleString()}</span>
            <span>Match ID: <code>{match._id}</code></span>
          </div>
        </div>
      )}
    </div>
  );
}

// ── Main page ────────────────────────────────────────────────────────────────

export default function Matches() {
  const [data, setData] = useState([]);
  const [page, setPage] = useState(1);
  const [pages, setPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  // Filters
  const [filterInterested, setFilterInterested] = useState('');
  const [filterViewed, setFilterViewed] = useState('');
  const [filterMinPct, setFilterMinPct] = useState('');

  const buildQuery = (p = 1) => {
    const params = new URLSearchParams({ page: p, limit: 20 });
    if (filterInterested) params.set('interested', filterInterested);
    if (filterViewed === 'unread') params.set('viewed', 'false');
    if (filterMinPct) params.set('minPercent', filterMinPct);
    return params.toString();
  };

  const load = (p = 1) => {
    setLoading(true);
    setError(null);
    api.get(`/admin/matches?${buildQuery(p)}`)
      .then((r) => {
        setData(r.data.data);
        setPages(r.data.pages);
        setTotal(r.data.total);
        setPage(p);
      })
      .catch((err) => setError(err.response?.data?.message || err.message || 'Failed to load matches'))
      .finally(() => setLoading(false));
  };

  useEffect(() => { load(1); }, [filterInterested, filterViewed, filterMinPct]);

  const handleDelete = (id) => {
    if (!window.confirm('Delete this match?')) return;
    api.delete(`/admin/matches/${id}`)
      .then(() => load(page))
      .catch((err) => alert(err.response?.data?.message || 'Delete failed'));
  };

  return (
    <div className="page">
      <style>{matchesStyles}</style>

      <div className="page-header">
        <h2>Matches <span className="badge">{total}</span></h2>
        <p className="page-subtitle">
          Each row shows which of a user's listings was matched to another user's listing, the match score, and interest status.
        </p>
      </div>

      {/* Filters */}
      <div className="matches-filters">
        <select value={filterInterested} onChange={(e) => setFilterInterested(e.target.value)} className="filter-select">
          <option value="">All interest status</option>
          <option value="true">Interested only</option>
        </select>
        <select value={filterViewed} onChange={(e) => setFilterViewed(e.target.value)} className="filter-select">
          <option value="">All viewed status</option>
          <option value="unread">Unread only</option>
        </select>
        <select value={filterMinPct} onChange={(e) => setFilterMinPct(e.target.value)} className="filter-select">
          <option value="">Any score</option>
          <option value="85">≥ 85%</option>
          <option value="75">≥ 75%</option>
          <option value="65">≥ 65%</option>
        </select>
        <button className="btn-reset" onClick={() => { setFilterInterested(''); setFilterViewed(''); setFilterMinPct(''); }}>
          Reset
        </button>
      </div>

      {loading ? (
        <div className="loading">Loading...</div>
      ) : error ? (
        <div className="error" style={{ padding: '20px', color: 'red' }}>Error: {error}</div>
      ) : data.length === 0 ? (
        <div className="empty-state">No matches found.</div>
      ) : (
        <>
          {/* Legend */}
          <div className="matches-legend">
            <span className="legend-item"><span className="legend-dot" style={{ background: '#2e7d32' }} /> Availability (property for rent/sale)</span>
            <span className="legend-item"><span className="legend-dot" style={{ background: '#1565c0' }} /> Requirement (buyer/tenant looking)</span>
          </div>

          <div className="matches-list">
            {data.map((m) => (
              <MatchRow key={m._id} match={m} onDelete={handleDelete} />
            ))}
          </div>

          <Pagination page={page} pages={pages} onPage={load} />
        </>
      )}
    </div>
  );
}

// ── Scoped styles ────────────────────────────────────────────────────────────

const matchesStyles = `
.page-subtitle {
  color: #666;
  font-size: 13px;
  margin-top: 4px;
}

/* Filters */
.matches-filters {
  display: flex;
  gap: 10px;
  margin-bottom: 16px;
  flex-wrap: wrap;
  align-items: center;
}
.filter-select {
  padding: 6px 10px;
  border: 1px solid #ddd;
  border-radius: 6px;
  font-size: 13px;
  background: #fff;
  cursor: pointer;
}
.btn-reset {
  padding: 6px 14px;
  border: 1px solid #ccc;
  border-radius: 6px;
  background: #f5f5f5;
  font-size: 13px;
  cursor: pointer;
}
.btn-reset:hover { background: #e8e8e8; }

/* Legend */
.matches-legend {
  display: flex;
  gap: 20px;
  margin-bottom: 12px;
  font-size: 12px;
  color: #555;
}
.legend-item { display: flex; align-items: center; gap: 6px; }
.legend-dot { width: 10px; height: 10px; border-radius: 50%; display: inline-block; }

/* Match list */
.matches-list { display: flex; flex-direction: column; gap: 8px; }

/* Match row card */
.match-row {
  background: #fff;
  border: 1px solid #e0e0e0;
  border-radius: 10px;
  overflow: hidden;
  box-shadow: 0 1px 3px rgba(0,0,0,0.06);
}

.match-row-header {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px 16px;
  cursor: pointer;
  flex-wrap: wrap;
}
.match-row-header:hover { background: #fafafa; }

.match-col { display: flex; flex-direction: column; gap: 2px; }
.match-col-label { font-size: 10px; text-transform: uppercase; color: #999; letter-spacing: 0.5px; }

.match-col-owner { min-width: 140px; }
.match-owner-name { font-weight: 600; font-size: 13px; color: #222; }
.match-owner-phone { font-size: 12px; color: #666; }

.match-col-source, .match-col-matched { flex: 1; min-width: 160px; }
.match-summary-text { font-size: 13px; color: #333; font-weight: 500; }
.match-loc-text { font-size: 11px; color: #888; }
.na-text { color: #bbb; font-style: italic; }

.match-col-arrow { align-items: center; padding: 0 4px; }
.match-arrow { font-size: 18px; color: #bbb; }

.match-col-score { min-width: 120px; }
.match-score-bar-wrap { display: flex; align-items: center; gap: 8px; }
.match-score-bar-track { flex: 1; height: 6px; background: #eee; border-radius: 3px; overflow: hidden; }
.match-score-bar-fill { height: 100%; border-radius: 3px; transition: width 0.3s; }
.match-score-pct { font-size: 13px; font-weight: 700; min-width: 36px; }

.match-col-flags { display: flex; flex-direction: row; gap: 6px; flex-wrap: wrap; min-width: 80px; }
.flag { font-size: 11px; padding: 2px 6px; border-radius: 10px; }
.flag-interested { background: #fff8e1; color: #f57f17; }
.flag-viewed { background: #e8f5e9; color: #2e7d32; }

.match-col-actions { display: flex; gap: 6px; align-items: center; margin-left: auto; }
.btn-expand {
  padding: 4px 10px;
  font-size: 12px;
  border: 1px solid #ddd;
  border-radius: 6px;
  background: #f5f5f5;
  cursor: pointer;
  white-space: nowrap;
}
.btn-expand:hover { background: #e8e8e8; }
.btn-delete {
  padding: 4px 8px;
  font-size: 13px;
  border: 1px solid #fcc;
  border-radius: 6px;
  background: #fff5f5;
  cursor: pointer;
  color: #c62828;
}
.btn-delete:hover { background: #ffebee; }

/* Expanded detail */
.match-row-detail {
  padding: 16px;
  border-top: 1px solid #f0f0f0;
  background: #fafafa;
}

/* Listing cards */
.match-listings-grid {
  display: grid;
  grid-template-columns: 1fr auto 1fr;
  gap: 16px;
  align-items: start;
  margin-bottom: 16px;
}
.match-listings-divider {
  display: flex;
  align-items: center;
  justify-content: center;
  padding-top: 24px;
}
.match-score-circle {
  width: 60px;
  height: 60px;
  border-radius: 50%;
  border: 3px solid #ccc;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  background: #fff;
}
.match-score-circle span { font-size: 14px; font-weight: 700; line-height: 1; }
.match-score-circle small { font-size: 9px; color: #888; }

.match-listing-card {
  background: #fff;
  border: 1px solid #e0e0e0;
  border-radius: 8px;
  padding: 14px;
  position: relative;
}
.card-availability { border-left: 3px solid #2e7d32; }
.card-requirement { border-left: 3px solid #1565c0; }
.match-listing-empty { border-left: 3px solid #ccc; }

.match-listing-label {
  display: inline-block;
  font-size: 10px;
  color: #fff;
  padding: 2px 8px;
  border-radius: 10px;
  margin-bottom: 8px;
  text-transform: uppercase;
  letter-spacing: 0.4px;
}
.match-listing-classification { margin-bottom: 6px; }
.classification-badge {
  font-size: 11px;
  padding: 2px 8px;
  border-radius: 10px;
  font-weight: 600;
}
.badge-avail { background: #e8f5e9; color: #2e7d32; }
.badge-req { background: #e3f2fd; color: #1565c0; }

.match-listing-title { font-weight: 600; font-size: 14px; margin: 4px 0 8px; color: #222; }
.match-listing-meta {
  display: flex;
  flex-direction: column;
  gap: 4px;
  font-size: 12px;
  color: #555;
}
.match-listing-owner {
  margin-top: 10px;
  padding-top: 8px;
  border-top: 1px solid #f0f0f0;
  display: flex;
  flex-direction: column;
  gap: 3px;
  font-size: 12px;
  color: #555;
}
.match-listing-contact {
  margin-top: 4px;
  font-size: 11px;
  color: #888;
}
.match-listing-na { color: #bbb; font-style: italic; font-size: 13px; }

/* Score breakdown */
.match-breakdown { margin-bottom: 12px; }
.match-breakdown h4 { font-size: 13px; margin: 0 0 10px; color: #555; font-weight: 600; }
.breakdown-grid { display: flex; flex-direction: column; gap: 8px; }
.breakdown-item {}
.breakdown-header { margin-bottom: 4px; }
.breakdown-category { font-size: 12px; color: #444; }
.breakdown-bar-track { height: 6px; background: #eee; border-radius: 3px; overflow: hidden; }
.breakdown-bar-fill { height: 100%; border-radius: 3px; }

/* Meta row */
.match-meta-row {
  display: flex;
  gap: 20px;
  font-size: 11px;
  color: #aaa;
  flex-wrap: wrap;
}
.match-meta-row code { font-size: 10px; color: #bbb; }

/* Empty state */
.empty-state { padding: 40px; text-align: center; color: #999; font-size: 14px; }
`;
