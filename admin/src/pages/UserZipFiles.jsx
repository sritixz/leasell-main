import { useEffect, useState } from 'react';
import api from '../api';
import Table from '../components/Table';
import Pagination from '../components/Pagination';
import '../zipfiles.css';

const columns = [
  { key: 'fullName', label: 'User Name', render: (r) => r.fullName || '—' },
  { key: 'email', label: 'Email' },
  { key: 'phone', label: 'Phone', render: (r) => r.phone || '—' },
  { key: 'zipFileCount', label: 'Zip Files', render: (r) => r.zipFiles?.length || 0 },
  { key: 'totalSize', label: 'Total Size', render: (r) => {
    const total = (r.zipFiles || []).reduce((sum, f) => sum + (f.size || 0), 0);
    return formatBytes(total);
  }},
  { key: 'createdAt', label: 'Joined', render: (r) => new Date(r.createdAt).toLocaleDateString() },
];

function formatBytes(bytes) {
  if (bytes === 0) return '0 Bytes';
  const k = 1024;
  const sizes = ['Bytes', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return Math.round(bytes / Math.pow(k, i) * 100) / 100 + ' ' + sizes[i];
}

export default function UserZipFiles() {
  const [data, setData] = useState([]);
  const [page, setPage] = useState(1);
  const [pages, setPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [expandedUser, setExpandedUser] = useState(null);

  const load = (p = 1) => {
    setLoading(true);
    api.get(`/admin/users-zip-files?page=${p}&limit=20`).then((r) => {
      setData(r.data.data);
      setPages(r.data.pages);
      setTotal(r.data.total);
      setPage(p);
      setLoading(false);
    }).catch((err) => {
      console.error('Error loading zip files:', err);
      setLoading(false);
    });
  };

  useEffect(() => { load(); }, []);

  const downloadFile = (s3Key, fileName) => {
    // Get presigned URL from admin endpoint
    api.get(`/admin/download-zip/${encodeURIComponent(s3Key)}`).then((r) => {
      window.open(r.data.data.downloadUrl, '_blank');
    }).catch((err) => {
      console.error('Error downloading file:', err);
      alert('Failed to download file');
    });
  };

  const handleExpandUser = (userId) => {
    setExpandedUser(expandedUser === userId ? null : userId);
  };

  return (
    <div className="page">
      <div className="page-header">
        <h2>User Zip Files <span className="badge">{total}</span></h2>
      </div>
      {loading ? (
        <div className="loading">Loading...</div>
      ) : data.length === 0 ? (
        <div className="empty-state">No users with zip files found</div>
      ) : (
        <>
          <div className="zip-files-container">
            {data.map((user) => (
              <div key={user._id} className="user-zip-card">
                <div className="card-header" onClick={() => handleExpandUser(user._id)}>
                  <div className="user-info">
                    <h3>{user.fullName || 'Unknown'}</h3>
                    <p>{user.email}</p>
                  </div>
                  <div className="card-stats">
                    <span className="stat">{user.zipFiles?.length || 0} files</span>
                    <span className="stat">
                      {formatBytes((user.zipFiles || []).reduce((sum, f) => sum + (f.size || 0), 0))}
                    </span>
                    <span className="toggle">{expandedUser === user._id ? '▼' : '▶'}</span>
                  </div>
                </div>
                {expandedUser === user._id && (
                  <div className="card-content">
                    {user.zipFiles && user.zipFiles.length > 0 ? (
                      <table className="files-table">
                        <thead>
                          <tr>
                            <th>File Name</th>
                            <th>Size</th>
                            <th>Uploaded</th>
                            <th>Action</th>
                          </tr>
                        </thead>
                        <tbody>
                          {user.zipFiles.map((file, idx) => (
                            <tr key={idx}>
                              <td>{file.fileName}</td>
                              <td>{formatBytes(file.size)}</td>
                              <td>{new Date(file.uploadedAt).toLocaleDateString()}</td>
                              <td>
                                <button 
                                  className="btn-small"
                                  onClick={() => downloadFile(file.s3Key, file.fileName)}
                                >
                                  Download
                                </button>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    ) : (
                      <p className="no-files">No zip files</p>
                    )}
                  </div>
                )}
              </div>
            ))}
          </div>
          <Pagination page={page} pages={pages} onPage={load} />
        </>
      )}
    </div>
  );
}
