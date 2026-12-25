import { useEffect, useState } from 'react';
import api from '../api';
import Table from '../components/Table';
import Pagination from '../components/Pagination';

const columns = [
  { key: 'displayTitle', label: 'Title', render: (_v, r) => r.displayTitle || `${r.propertyType} ${r.subType}` },
  { key: 'classification', label: 'Type', render: (_v, r) => <span className={`tag tag-${r.classification}`}>{r.classification}</span> },
  { key: 'dealType', label: 'Deal' },
  { key: 'location', label: 'Location' },
  { key: 'displayPrice', label: 'Price', render: (_v, r) => r.displayPrice || (r.budgetMin ? `₹${r.budgetMin.toLocaleString()}` : '—') },
  { key: 'displaySqft', label: 'Size', render: (_v, r) => r.displaySqft || (r.size ? `${r.size} ${r.sizeUnit}` : '—') },
  { key: 'bedrooms', label: 'BHK', render: (_v, r) => r.bedrooms || '—' },
  { key: 'userId', label: 'Owner', render: (_v, r) => r.userId?.fullName || r.userId?.email || '—' },
  { key: 'confidence', label: 'Confidence', render: (_v, r) => r.confidence ? `${r.confidence}%` : '—' },
  { key: 'createdAt', label: 'Date', render: (_v, r) => r.createdAt ? new Date(r.createdAt).toLocaleDateString() : '—' },
];

export default function Listings() {
  const [data, setData] = useState([]);
  const [page, setPage] = useState(1);
  const [pages, setPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [filter, setFilter] = useState('all');
  const [error, setError] = useState(null);

  const load = (p = 1) => {
    setLoading(true);
    setError(null);
    api.get(`/admin/listings?page=${p}&limit=20`)
      .then((r) => {
        setData(r.data.data);
        setPages(r.data.pages);
        setTotal(r.data.total);
        setPage(p);
        setLoading(false);
      })
      .catch((err) => {
        console.error('Listings API Error:', err);
        setError(err.response?.data?.message || err.message || 'Failed to load listings');
        setLoading(false);
      });
  };

  useEffect(() => { load(); }, []);

  const handleDelete = async (id) => {
    if (!confirm('Delete this listing?')) return;
    await api.delete(`/admin/listings/${id}`);
    load(page);
  };

  const filtered = filter === 'all' ? data : data.filter((d) => d.classification === filter);

  return (
    <div className="page">
      <div className="page-header">
        <h2>Listings <span className="badge">{total}</span></h2>
        <div className="filters">
          {['all', 'availability', 'requirement'].map((f) => (
            <button
              key={f}
              className={`filter-btn ${filter === f ? 'active' : ''}`}
              onClick={() => setFilter(f)}
            >
              {f.charAt(0).toUpperCase() + f.slice(1)}
            </button>
          ))}
        </div>
      </div>
      {loading ? <div className="loading">Loading...</div> : error ? (
        <div className="error" style={{ padding: '20px', color: 'red' }}>Error: {error}</div>
      ) : (
        <>
          <Table columns={columns} data={filtered} onDelete={handleDelete} />
          <Pagination page={page} pages={pages} onPage={load} />
        </>
      )}
    </div>
  );
}
