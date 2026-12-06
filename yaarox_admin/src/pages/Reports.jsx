import React, { useState, useEffect, useCallback } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import Modal from '../components/Modal';
import { ShieldAlert, CheckCircle2, XCircle, FileText, Video, Users } from 'lucide-react';

export const Reports = () => {
  const [reports, setReports] = useState([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);

  const [statusTab, setStatusTab] = useState('pending');
  const [selectedReport, setSelectedReport] = useState(null);
  const [resolveModalOpen, setResolveModalOpen] = useState(false);
  const [newStatus, setNewStatus] = useState('reviewed');
  const [actionNotes, setActionNotes] = useState('');
  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  const fetchReports = useCallback(async () => {
    try {
      setLoading(true);
      const params = {
        page,
        limit: 10,
        status: statusTab,
      };

      const res = await api.get('/admin/reports', { params });
      if (res.data.success) {
        setReports(res.data.reports);
        setTotalPages(res.data.pagination.totalPages);
        setTotal(res.data.pagination.total);
      }
    } catch (err) {
      console.error('Failed to fetch reports:', err);
    } finally {
      setLoading(false);
    }
  }, [page, statusTab]);

  useEffect(() => {
    fetchReports();
  }, [fetchReports]);

  const handleResolve = async (e) => {
    e.preventDefault();
    if (!selectedReport) return;

    setActionLoading(true);
    try {
      const res = await api.patch(`/admin/reports/${selectedReport._id}`, {
        status: newStatus,
        actionNotes,
      });

      if (res.data.success) {
        setMessage({ type: 'success', text: `Report resolved as ${newStatus}` });
        setResolveModalOpen(false);
        fetchReports();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to update report status' });
    } finally {
      setActionLoading(false);
    }
  };

  const openResolveModal = (report, targetStatus) => {
    setSelectedReport(report);
    setNewStatus(targetStatus);
    setActionNotes('');
    setResolveModalOpen(true);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && (
        <div className={`toast toast-${message.type}`}>
          <span>{message.text}</span>
          <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}>Close</button>
        </div>
      )}

      {/* Status Tabs */}
      <div style={{ display: 'flex', gap: '0.75rem', borderBottom: '1px solid var(--border-color)', paddingBottom: '0.75rem' }}>
        {['pending', 'reviewed', 'dismissed'].map((status) => (
          <button
            key={status}
            className={`btn ${statusTab === status ? 'btn-primary' : 'btn-secondary'}`}
            onClick={() => { setStatusTab(status); setPage(1); }}
            style={{ textTransform: 'capitalize' }}
          >
            {status === 'pending' && <ShieldAlert size={16} />}
            {status === 'reviewed' && <CheckCircle2 size={16} />}
            {status === 'dismissed' && <XCircle size={16} />}
            {status} Reports
          </button>
        ))}
      </div>

      {/* Reports Table */}
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>Reporter</th>
              <th>Content Type</th>
              <th>Reason</th>
              <th>Details</th>
              <th>Reported Content Preview</th>
              <th>Reported Date</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan="8" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  Fetching moderation reports...
                </td>
              </tr>
            ) : reports.length === 0 ? (
              <tr>
                <td colSpan="8" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  No {statusTab} reports found.
                </td>
              </tr>
            ) : (
              reports.map((report) => (
                <tr key={report._id}>
                  <td>
                    <div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>
                      @{report.reporterUserId?.username || 'Anonymous'}
                    </div>
                  </td>
                  <td>
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: '0.35rem', fontSize: '0.8rem', textTransform: 'uppercase', fontWeight: 600, color: report.contentType === 'post' ? 'var(--accent-info)' : 'var(--accent-secondary)' }}>
                      {report.contentType === 'post' ? <FileText size={14} /> : report.contentType === 'group' ? <Users size={14} /> : <Video size={14} />}
                      {report.contentType}
                    </span>
                  </td>
                  <td>
                    <span style={{ fontWeight: 600, color: 'var(--accent-warning)', fontSize: '0.85rem' }}>
                      {report.reason}
                    </span>
                  </td>
                  <td style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', maxWidth: '200px' }}>
                    {report.details || 'No additional details provided'}
                  </td>
                  <td style={{ maxWidth: '240px' }}>
                    {report.targetContent ? (
                      <div style={{ fontSize: '0.8rem', color: 'var(--text-primary)', backgroundColor: 'var(--bg-input)', padding: '0.5rem', borderRadius: 'var(--radius-sm)' }}>
                        <div style={{ fontWeight: 600, fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                          {report.contentType === 'group' ? 'Reported group' : `Author: @${report.targetContent.userId?.username || 'Unknown'}`}
                        </div>
                        <div style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                          {report.contentType === 'group' ? report.targetContent.groupName : report.targetContent.caption || 'Content text'}
                        </div>
                      </div>
                    ) : (
                      <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>[Content deleted]</span>
                    )}
                  </td>
                  <td style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                    {new Date(report.createdAt).toLocaleString()}
                  </td>
                  <td>
                    <Badge variant={report.status}>{report.status}</Badge>
                  </td>
                  <td>
                    {report.status === 'pending' ? (
                      <div style={{ display: 'flex', gap: '0.4rem' }}>
                        <button
                          className="btn btn-primary btn-sm"
                          onClick={() => openResolveModal(report, 'reviewed')}
                        >
                          Review
                        </button>
                        <button
                          className="btn btn-secondary btn-sm"
                          onClick={() => openResolveModal(report, 'dismissed')}
                        >
                          Dismiss
                        </button>
                      </div>
                    ) : (
                      <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>Resolved</span>
                    )}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>

        <Pagination
          page={page}
          totalPages={totalPages}
          total={total}
          limit={10}
          onPageChange={setPage}
        />
      </div>

      {/* Resolution Modal */}
      <Modal
        isOpen={resolveModalOpen}
        onClose={() => setResolveModalOpen(false)}
        title={`Mark Report as ${newStatus.toUpperCase()}`}
      >
        <form onSubmit={handleResolve}>
          <div className="form-group">
            <label className="form-label">Action Taken / Resolution Notes</label>
            <textarea
              className="textarea-field"
              rows={3}
              placeholder="e.g. Content reviewed and user warned, or content removed..."
              value={actionNotes}
              onChange={(e) => setActionNotes(e.target.value)}
              required
            />
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setResolveModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Saving...' : `Confirm ${newStatus}`}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export default Reports;
