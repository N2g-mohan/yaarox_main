import React, { useCallback, useEffect, useState } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import { Bug, MessageSquareHeart, Image as ImageIcon, CheckCircle2, Clock3, Search, Lightbulb } from 'lucide-react';

const statuses = ['open', 'reviewing', 'resolved'];

export default function Feedback() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [type, setType] = useState('');
  const [status, setStatus] = useState('');
  const [page, setPage] = useState(1);
  const [pagination, setPagination] = useState({ total: 0, totalPages: 1 });
  const [message, setMessage] = useState({ type: '', text: '' });

  const fetchFeedback = useCallback(async () => {
    setLoading(true);
    try {
      const response = await api.get('/admin/feedback', {
        params: { page, limit: 12, ...(type ? { type } : {}), ...(status ? { status } : {}) },
      });
      if (response.data.success) {
        setItems(response.data.feedback || []);
        setPagination(response.data.pagination || { total: 0, totalPages: 1 });
      }
    } catch (error) {
      setMessage({ type: 'error', text: error.response?.data?.error || 'Unable to load feedback' });
    } finally {
      setLoading(false);
    }
  }, [page, type, status]);

  useEffect(() => { fetchFeedback(); }, [fetchFeedback]);

  const updateStatus = async (id, nextStatus, replyText = '') => {
    try {
      await api.patch(`/admin/feedback/${id}`, { status: nextStatus, adminReply: replyText });
      setMessage({ type: 'success', text: `Request marked ${nextStatus}.` });
      fetchFeedback();
    } catch (error) {
      setMessage({ type: 'error', text: error.response?.data?.error || 'Unable to update request' });
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
      {message.text && <div className={`toast toast-${message.type}`}>{message.text}</div>}
      <div style={{ display: 'flex', justifyContent: 'space-between', gap: '1rem', flexWrap: 'wrap' }}>
        <div>
          <h2 style={{ display: 'flex', alignItems: 'center', gap: '.55rem', color: 'var(--text-primary)', fontSize: '1.2rem' }}>
            <MessageSquareHeart size={21} color="var(--accent-primary)" /> Support Studio
          </h2>
          <p style={{ color: 'var(--text-secondary)', marginTop: '.3rem', fontSize: '.84rem' }}>
            Review bug reports, app feedback and ideas from the YaaroX community.
          </p>
        </div>
        <div style={{ display: 'flex', gap: '.65rem', alignItems: 'center', flexWrap: 'wrap' }}>
          <Search size={16} color="var(--text-muted)" />
          <select className="select-field" value={type} onChange={(e) => { setType(e.target.value); setPage(1); }}>
            <option value="">All requests</option>
            <option value="bug">Bug reports</option>
            <option value="feedback">Feedback</option>
            <option value="feature_request">New feature discussion</option>
          </select>
          <select className="select-field" value={status} onChange={(e) => { setStatus(e.target.value); setPage(1); }}>
            <option value="">All statuses</option>{statuses.map((value) => <option key={value} value={value}>{value}</option>)}
          </select>
        </div>
      </div>

      <div className="table-container">
        <table className="data-table">
          <thead><tr><th>Type</th><th>User</th><th>Details</th><th>Screenshot</th><th>Received</th><th>Status</th><th>Action</th></tr></thead>
          <tbody>
            {loading ? <tr><td colSpan="8" style={{ textAlign: 'center', padding: '2.5rem' }}>Loading Support Studio...</td></tr> : items.length === 0 ? <tr><td colSpan="8" style={{ textAlign: 'center', padding: '2.5rem' }}>No requests found.</td></tr> : items.map((item) => (
              <tr key={item._id}>
                <td><span style={{ display: 'inline-flex', alignItems: 'center', gap: '.4rem', color: item.type === 'bug' ? 'var(--accent-warning)' : item.type === 'feature_request' ? 'var(--accent-success)' : 'var(--accent-primary)' }}>{item.type === 'bug' ? <Bug size={15} /> : item.type === 'feature_request' ? <Lightbulb size={15} /> : <MessageSquareHeart size={15} />} {item.type === 'feature_request' ? 'feature_request' : item.type}</span></td>
                <td><strong>@{item.userId?.username || 'Unknown'}</strong><br /><small style={{ color: 'var(--text-muted)' }}>{item.userId?.email || ''}</small></td>
                <td style={{ maxWidth: 320, whiteSpace: 'pre-wrap', color: 'var(--text-secondary)' }}>{item.message}</td>
                <td>{item.screenshotUrl ? <a href={item.screenshotUrl} target="_blank" rel="noreferrer" style={{ color: 'var(--accent-primary)', display: 'inline-flex', gap: '.3rem' }}><ImageIcon size={15} /> Open</a> : '—'}</td>
                <td style={{ color: 'var(--text-muted)', whiteSpace: 'nowrap' }}>{new Date(item.createdAt).toLocaleString()}</td>
                <td><Badge variant={item.status}>{item.status}</Badge></td>
                <td>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '.65rem', minWidth: '160px' }}>
                    <select className="select-field" value={item.status} onChange={(e) => updateStatus(item._id, e.target.value, item.adminReply || '')}>{statuses.map((value) => <option key={value} value={value}>{value}</option>)}</select>
                    <textarea className="textarea-field" rows="3" value={item.adminReply || ''} placeholder="Admin reply" onChange={(e) => {
                      const nextReply = e.target.value;
                      item.adminReply = nextReply;
                      updateStatus(item._id, item.status || 'open', nextReply);
                    }}></textarea>
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        <Pagination page={page} totalPages={pagination.totalPages || 1} total={pagination.total || 0} limit={12} onPageChange={setPage} />
      </div>
    </div>
  );
}
