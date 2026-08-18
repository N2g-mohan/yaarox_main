import React, { useCallback, useEffect, useState } from 'react';
import { BadgeCheck, Check, Search, X } from 'lucide-react';
import api from '../api/axiosInstance';
import Pagination from '../components/Pagination';
import { getImageUrl, getInitials } from '../utils/imageUrl';

const VerificationRequests = () => {
  const [requests, setRequests] = useState([]);
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(1);
  const [pagination, setPagination] = useState({ total: 0, totalPages: 1 });
  const [loading, setLoading] = useState(true);
  const [actionLoading, setActionLoading] = useState('');
  const [message, setMessage] = useState({ type: '', text: '' });

  const fetchRequests = useCallback(async () => {
    setLoading(true);
    try {
      const response = await api.get('/admin/verification-requests', {
        params: { page, limit: 20, ...(search ? { search } : {}) },
      });
      if (response.data.success) {
        setRequests(response.data.requests || []);
        setPagination(response.data.pagination || { total: 0, totalPages: 1 });
      }
    } catch (error) {
      setMessage({ type: 'error', text: error.response?.data?.message || 'Failed to load verification requests.' });
    } finally {
      setLoading(false);
    }
  }, [page, search]);

  useEffect(() => { fetchRequests(); }, [fetchRequests]);

  const handleAction = async (user, action) => {
    const reason = action === 'reject'
      ? window.prompt('Reason for rejecting this request:', 'Request rejected by admin')
      : '';
    if (action === 'reject' && reason === null) return;

    setActionLoading(`${user._id}:${action}`);
    try {
      await api.patch(`/admin/users/${user._id}/verify`, { action, reason });
      setMessage({ type: 'success', text: `Verification ${action}d for @${user.username}.` });
      fetchRequests();
    } catch (error) {
      setMessage({ type: 'error', text: error.response?.data?.message || `Failed to ${action} verification.` });
    } finally {
      setActionLoading('');
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && <div className={`toast toast-${message.type}`}>
        <span>{message.text}</span>
        <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}><X size={14} /></button>
      </div>}

      <div>
        <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
          <BadgeCheck size={20} color="var(--accent-primary)" /> Verification Requests
        </h2>
        <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.25rem' }}>
          Review users waiting for a verified badge. Pending requests: {pagination.total || 0}
        </p>
      </div>

      <div className="card" style={{ display: 'flex', gap: '0.75rem', alignItems: 'center' }}>
        <Search size={18} style={{ color: 'var(--text-muted)' }} />
        <input
          className="input-field"
          style={{ flex: 1 }}
          placeholder="Search username, email, or name..."
          value={search}
          onChange={(event) => { setSearch(event.target.value); setPage(1); }}
        />
      </div>

      <div className="table-container">
        <table className="data-table">
          <thead><tr><th>User</th><th>Email</th><th>Type</th><th>Requested</th><th>Actions</th></tr></thead>
          <tbody>
            {loading ? <tr><td colSpan="5" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>Loading requests...</td></tr>
              : requests.length === 0 ? <tr><td colSpan="5" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>No pending verification requests.</td></tr>
                : requests.map((user) => {
                  const approveKey = `${user._id}:approve`;
                  const rejectKey = `${user._id}:reject`;
                  return <tr key={user._id}>
                    <td><div style={{ display: 'flex', alignItems: 'center', gap: '0.75rem' }}>
                      <div style={{ width: 36, height: 36, borderRadius: '50%', background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))', color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center', fontWeight: 700, overflow: 'hidden' }}>
                        {getImageUrl(user.profilePicture) ? <img src={getImageUrl(user.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} /> : getInitials(user.username)}
                      </div>
                      <div><div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>@{user.username}</div><div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>{user.fullName || 'Yaarox Member'}</div></div>
                    </div></td>
                    <td style={{ color: 'var(--text-secondary)', fontSize: '0.85rem' }}>{user.email}</td>
                    <td style={{ color: 'var(--text-secondary)', textTransform: 'capitalize' }}>{user.verificationType || 'identity'}</td>
                    <td style={{ color: 'var(--text-muted)', fontSize: '0.8rem' }}>{user.verificationRequestedAt ? new Date(user.verificationRequestedAt).toLocaleString('en-IN') : '—'}</td>
                    <td><div style={{ display: 'flex', gap: '0.4rem' }}>
                      <button className="btn btn-success btn-sm" disabled={Boolean(actionLoading)} onClick={() => handleAction(user, 'approve')}><Check size={14} /> {actionLoading === approveKey ? 'Approving...' : 'Approve'}</button>
                      <button className="btn btn-secondary btn-sm" disabled={Boolean(actionLoading)} onClick={() => handleAction(user, 'reject')}><X size={14} /> {actionLoading === rejectKey ? 'Rejecting...' : 'Reject'}</button>
                    </div></td>
                  </tr>;
                })}
          </tbody>
        </table>
        <Pagination page={page} totalPages={pagination.totalPages || 1} total={pagination.total || 0} limit={20} onPageChange={setPage} />
      </div>
    </div>
  );
};

export default VerificationRequests;
