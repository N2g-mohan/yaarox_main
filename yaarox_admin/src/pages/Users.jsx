import React, { useState, useEffect, useCallback } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import Modal from '../components/Modal';
import { useAuth } from '../context/AuthContext';
import { Search, UserX, CheckCircle, Eye, Filter, X, Users as UsersIcon, UserPlus } from 'lucide-react';
import { getImageUrl, getInitials } from '../utils/imageUrl';

export const Users = () => {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);

  // Filters — NO roleFilter here, Users page always shows roleType=user only
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');
  const [accountStatusFilter, setAccountStatusFilter] = useState('');
  const [verifiedFilter, setVerifiedFilter] = useState('');

  // Modals
  const [selectedUser, setSelectedUser] = useState(null);
  const [statusModalOpen, setStatusModalOpen] = useState(false);
  const [detailModalOpen, setDetailModalOpen] = useState(false);

  // Create User Modal
  const [createModalOpen, setCreateModalOpen] = useState(false);
  const [createForm, setCreateForm] = useState({ username: '', email: '', password: '', fullName: '' });

  const [newStatus, setNewStatus] = useState('active');
  const [statusReason, setStatusReason] = useState('');
  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  const { hasRole } = useAuth();

  // ─── Fetch only regular users (roleType=user) ─────────────────
  const fetchUsers = useCallback(async () => {
    try {
      setLoading(true);
      const params = {
        page,
        limit: 10,
        roleType: 'user',   // 🔒 Always filter to regular users only
        ...(search ? { search } : {}),
        ...(statusFilter ? { status: statusFilter } : {}),
        ...(accountStatusFilter ? { accountStatus: accountStatusFilter } : {}),
        ...(verifiedFilter !== '' ? { isVerified: verifiedFilter } : {}),
      };

      const res = await api.get('/admin/users', { params });
      if (res.data.success) {
        setUsers(res.data.users);
        setTotalPages(res.data.pagination.totalPages);
        setTotal(res.data.pagination.total);
      }
    } catch (err) {
      console.error('Failed to fetch users:', err);
    } finally {
      setLoading(false);
    }
  }, [page, search, statusFilter, accountStatusFilter, verifiedFilter]);

  useEffect(() => { fetchUsers(); }, [fetchUsers]);

  // ─── Handlers ─────────────────────────────────────────────────
  const handleCreateUser = async (e) => {
    e.preventDefault();
    setActionLoading(true);
    try {
      const res = await api.post('/admin/users/create', createForm);
      if (res.data.success) {
        setMessage({ type: 'success', text: `User @${createForm.username} created successfully` });
        setCreateModalOpen(false);
        setCreateForm({ username: '', email: '', password: '', fullName: '' });
        fetchUsers();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to create user' });
    } finally {
      setActionLoading(false);
    }
  };

  const handleStatusUpdate = async (e) => {
    e.preventDefault();
    if (!selectedUser) return;
    setActionLoading(true);
    try {
      const res = await api.patch(`/admin/users/${selectedUser._id}/status`, {
        status: newStatus,
        reason: statusReason,
      });
      if (res.data.success) {
        setMessage({ type: 'success', text: `@${selectedUser.username} status updated to ${newStatus}` });
        setStatusModalOpen(false);
        fetchUsers();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to update status' });
    } finally {
      setActionLoading(false);
    }
  };

  const handleVerificationAction = async (userId, action, reason = '') => {
    try {
      await api.patch(`/admin/users/${userId}/verify`, { action, reason });
      fetchUsers();
      setMessage({ type: 'success', text: `Verification ${action} applied successfully.` });
    } catch (err) {
      console.error('Verification action failed:', err);
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to update verification status.' });
    }
  };

  const openStatusModal = (user) => {
    setSelectedUser(user);
    setNewStatus(user.status || 'active');
    setStatusReason('');
    setStatusModalOpen(true);
  };

  const openDetailModal = (user) => {
    setSelectedUser(user);
    setDetailModalOpen(true);
  };

  const statusColor = (s) => {
    if (s === 'suspended') return '#f59e0b';
    if (s === 'banned') return '#ef4444';
    return '#22c55e';
  };

  // ─── Render ────────────────────────────────────────────────────
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && (
        <div className={`toast toast-${message.type}`}>
          <span>{message.text}</span>
          <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}>
            <X size={14} />
          </button>
        </div>
      )}

      {/* Header */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', flexWrap: 'wrap', gap: '1rem' }}>
        <div>
          <h2 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
            <UsersIcon size={20} color="var(--accent-primary)" /> Regular Users
          </h2>
          <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.25rem' }}>
            {total} app member{total !== 1 ? 's' : ''} — Admins &amp; staff are managed separately under "Admin &amp; Staff"
          </p>
        </div>
        <button className="btn btn-primary" onClick={() => setCreateModalOpen(true)}>
          <UserPlus size={16} /> Add New User
        </button>
      </div>

      {/* Filters Bar */}
      <div className="card" style={{ display: 'flex', flexWrap: 'wrap', gap: '1rem', alignItems: 'center' }}>
        <div style={{ position: 'relative', minWidth: '280px', flex: 1 }}>
          <Search size={18} style={{ position: 'absolute', left: '0.9rem', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            type="text"
            className="input-field"
            style={{ paddingLeft: '2.5rem' }}
            placeholder="Search by username, email, name..."
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1); }}
          />
        </div>

        <div style={{ display: 'flex', gap: '0.75rem', alignItems: 'center', flexWrap: 'wrap' }}>
          <Filter size={16} style={{ color: 'var(--text-muted)' }} />

          <select
            className="select-field"
            style={{ width: '145px' }}
            value={statusFilter}
            onChange={(e) => { setStatusFilter(e.target.value); setPage(1); }}
          >
            <option value="">All Statuses</option>
            <option value="active">Active</option>
            <option value="suspended">Suspended</option>
            <option value="banned">Banned</option>
          </select>

          <select
            className="select-field"
            style={{ width: '165px' }}
            value={accountStatusFilter}
            onChange={(e) => { setAccountStatusFilter(e.target.value); setPage(1); }}
          >
            <option value="">All Account States</option>
            <option value="active">Account Active</option>
            <option value="deactivated">Deactivated</option>
          </select>

          <select
            className="select-field"
            style={{ width: '145px' }}
            value={verifiedFilter}
            onChange={(e) => { setVerifiedFilter(e.target.value); setPage(1); }}
          >
            <option value="">All Verified</option>
            <option value="true">Verified ✓</option>
            <option value="false">Unverified</option>
          </select>

          {(search || statusFilter || accountStatusFilter || verifiedFilter) && (
            <button
              className="btn btn-secondary btn-sm"
              onClick={() => { setSearch(''); setStatusFilter(''); setAccountStatusFilter(''); setVerifiedFilter(''); setPage(1); }}
            >
              <X size={14} /> Clear
            </button>
          )}
        </div>
      </div>

      {/* Users Table */}
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>User</th>
              <th>Email</th>
              <th>Status</th>
              <th>Account</th>
              <th>Verified</th>
              <th>Joined</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan="7" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>
                  Loading users...
                </td>
              </tr>
            ) : users.length === 0 ? (
              <tr>
                <td colSpan="6" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>
                  <UsersIcon size={32} style={{ opacity: 0.3, display: 'block', margin: '0 auto 0.5rem' }} />
                  No users found{search ? ` for "${search}"` : ''}.
                </td>
              </tr>
            ) : (
              users.map((user) => (
                <tr key={user._id}>
                  {/* Avatar + name */}
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '0.75rem' }}>
                      <div style={{
                        width: '36px', height: '36px', borderRadius: '50%',
                        background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
                        color: '#fff', display: 'flex', alignItems: 'center',
                        justifyContent: 'center', fontWeight: 700, fontSize: '0.82rem',
                        overflow: 'hidden', flexShrink: 0,
                      }}>
                        {getImageUrl(user.profilePicture)
                          ? <img src={getImageUrl(user.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display='none'; }}/>
                          : getInitials(user.username)}
                      </div>
                      <div>
                        <div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>
                          {user.username}
                        </div>
                        <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                          {user.fullName || 'Yaarox Member'}
                        </div>
                      </div>
                    </div>
                  </td>

                  <td style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>{user.email}</td>

                  {/* Status badge */}
                  <td>
                    <span style={{
                      display: 'inline-flex', alignItems: 'center', gap: '0.3rem',
                      fontSize: '0.75rem', fontWeight: 600, padding: '2px 10px',
                      borderRadius: '99px', textTransform: 'capitalize',
                      background: `${statusColor(user.status)}22`,
                      color: statusColor(user.status),
                      border: `1px solid ${statusColor(user.status)}44`,
                    }}>
                      <span style={{ width: '6px', height: '6px', borderRadius: '50%', background: statusColor(user.status) }} />
                      {user.status || 'active'}
                    </span>
                  </td>

                  <td>
                    <Badge variant={user.accountStatus === 'deactivated' ? 'banned' : 'active'}>
                      {user.accountStatus || 'active'}
                    </Badge>
                  </td>

                  {/* Verified */}
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '0.35rem' }}>
                      <span
                        title={user.verificationStatus || (user.isVerified ? 'verified' : 'none')}
                        style={{
                          display: 'inline-flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          minWidth: '28px',
                          color: user.isVerified ? '#22c55e' : 'var(--text-muted)',
                        }}
                      >
                        <CheckCircle size={16} fill={user.isVerified ? '#22c55e' : 'none'} />
                      </span>
                      {user.isVerified && (
                        <button
                          className="btn btn-secondary btn-sm"
                          onClick={() => handleVerificationAction(user._id, 'revoke', 'Admin revoked verification badge')}
                          style={{ padding: '0.2rem 0.5rem', fontSize: '0.7rem' }}
                        >
                          Revoke
                        </button>
                      )}
                    </div>
                  </td>

                  {/* Joined date */}
                  <td style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                    {user.createdAt ? new Date(user.createdAt).toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' }) : '—'}
                  </td>

                  {/* Actions */}
                  <td>
                    <div style={{ display: 'flex', gap: '0.4rem' }}>
                      <button
                        className="btn btn-secondary btn-icon btn-sm"
                        title="View Profile"
                        onClick={() => openDetailModal(user)}
                      >
                        <Eye size={15} />
                      </button>
                      {user.verificationStatus === 'pending' && (
                        <>
                          <button
                            className="btn btn-success btn-sm"
                            title="Approve verification"
                            onClick={() => handleVerificationAction(user._id, 'approve')}
                          >
                            Approve
                          </button>
                          <button
                            className="btn btn-secondary btn-sm"
                            title="Reject verification"
                            onClick={() => handleVerificationAction(user._id, 'reject', 'Request rejected by admin')}
                          >
                            Reject
                          </button>
                        </>
                      )}
                      <button
                        className="btn btn-secondary btn-icon btn-sm"
                        title="Update Status"
                        onClick={() => openStatusModal(user)}
                      >
                        <UserX size={15} />
                      </button>
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>

        <Pagination page={page} totalPages={totalPages} total={total} limit={10} onPageChange={setPage} />
      </div>

      {/* ── Modal: Update Status ── */}
      <Modal
        isOpen={statusModalOpen}
        onClose={() => setStatusModalOpen(false)}
        title={`Update Status: @${selectedUser?.username}`}
      >
        <form onSubmit={handleStatusUpdate}>
          <div style={{
            background: 'var(--bg-input)', borderRadius: 'var(--radius-md)',
            padding: '0.75rem 1rem', marginBottom: '1.25rem',
            display: 'flex', alignItems: 'center', gap: '0.75rem',
          }}>
            <div style={{
              width: '38px', height: '38px', borderRadius: '50%',
              background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
              color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center', fontWeight: 700,
            }}>
              {selectedUser?.username?.substring(0, 2).toUpperCase()}
            </div>
            <div>
              <div style={{ fontWeight: 700, color: 'var(--text-primary)' }}>@{selectedUser?.username}</div>
              <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>{selectedUser?.email}</div>
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">New Status</label>
            <select
              className="select-field"
              value={newStatus}
              onChange={(e) => setNewStatus(e.target.value)}
            >
              <option value="active">Active — Full access</option>
              <option value="suspended">Suspended — Temporary restriction</option>
              <option value="banned">Banned — Permanent block</option>
            </select>
          </div>

          <div className="form-group">
            <label className="form-label">Reason (optional)</label>
            <textarea
              className="input-field"
              rows={3}
              style={{ resize: 'vertical' }}
              placeholder="Why is this status being changed?"
              value={statusReason}
              onChange={(e) => setStatusReason(e.target.value)}
            />
          </div>

          {newStatus === 'banned' && (
            <div style={{
              background: 'rgba(239,68,68,0.1)', border: '1px solid rgba(239,68,68,0.3)',
              borderRadius: 'var(--radius-md)', padding: '0.75rem 1rem',
              fontSize: '0.83rem', color: '#f87171', marginBottom: '1rem',
            }}>
              ⚠️ Banning a user will permanently block their access to Yaarox.
            </div>
          )}

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setStatusModalOpen(false)}>Cancel</button>
            <button
              type="submit"
              className={`btn ${newStatus === 'banned' ? 'btn-danger' : 'btn-primary'}`}
              disabled={actionLoading}
            >
              {actionLoading ? 'Updating...' : 'Update Status'}
            </button>
          </div>
        </form>
      </Modal>

      {/* ── Modal: View User Detail ── */}
      <Modal
        isOpen={detailModalOpen}
        onClose={() => setDetailModalOpen(false)}
        title={`User Profile: @${selectedUser?.username}`}
        maxWidth="580px"
      >
        {selectedUser && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            {/* Profile header */}
            <div style={{ display: 'flex', alignItems: 'center', gap: '1rem', paddingBottom: '1rem', borderBottom: '1px solid var(--border-color)' }}>
              <div style={{
                width: '64px', height: '64px', borderRadius: '50%',
                background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
                color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center',
                fontSize: '1.5rem', fontWeight: 700, overflow: 'hidden', flexShrink: 0,
              }}>
                {getImageUrl(selectedUser.profilePicture)
                  ? <img src={getImageUrl(selectedUser.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display='none'; }}/>
                  : getInitials(selectedUser.username)}
              </div>
              <div>
                <h4 style={{ fontSize: '1.1rem', fontWeight: 700, color: 'var(--text-primary)' }}>
                  {selectedUser.fullName || selectedUser.username}
                </h4>
                <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                  @{selectedUser.username} · {selectedUser.email}
                </p>
                <div style={{ display: 'flex', gap: '0.5rem', marginTop: '0.4rem' }}>
                  <Badge variant={selectedUser.status || 'active'}>{selectedUser.status || 'active'}</Badge>
                  {selectedUser.isVerified && <Badge variant="verified">Verified</Badge>}
                </div>
              </div>
            </div>

            {/* Stats grid */}
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0.75rem', fontSize: '0.85rem' }}>
              {[
                { label: 'Followers', value: selectedUser.followers || 0 },
                { label: 'Following', value: selectedUser.following || 0 },
                { label: 'Posts', value: selectedUser.posts || 0 },
                { label: 'Reels', value: selectedUser.reels || 0 },
              ].map(({ label, value }) => (
                <div key={label} style={{
                  background: 'var(--bg-input)', borderRadius: 'var(--radius-md)',
                  padding: '0.6rem 0.9rem',
                }}>
                  <div style={{ color: 'var(--text-muted)', fontSize: '0.75rem' }}>{label}</div>
                  <div style={{ fontWeight: 700, fontSize: '1.1rem', color: 'var(--text-primary)' }}>{value}</div>
                </div>
              ))}
            </div>

            {/* Meta info */}
            <div style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', display: 'flex', flexDirection: 'column', gap: '0.35rem' }}>
              <div><span style={{ color: 'var(--text-muted)' }}>Account ID: </span>
                <span style={{ fontFamily: 'monospace' }}>{selectedUser._id}</span></div>
              <div><span style={{ color: 'var(--text-muted)' }}>Joined: </span>
                {selectedUser.createdAt ? new Date(selectedUser.createdAt).toLocaleString() : '—'}</div>
              <div><span style={{ color: 'var(--text-muted)' }}>Account status: </span>
                {selectedUser.accountStatus || 'active'}</div>
              {selectedUser.deactivatedAt && (
                <>
                  <div><span style={{ color: 'var(--text-muted)' }}>Deactivated: </span>
                    {selectedUser.deactivatedAt ? new Date(selectedUser.deactivatedAt).toLocaleString() : '—'}</div>
                  {(selectedUser.deactivationReason || selectedUser.customDeactivationReason) && (
                    <div><span style={{ color: 'var(--text-muted)' }}>Reason: </span>
                      {selectedUser.deactivationReason || '—'}
                      {selectedUser.customDeactivationReason
                        ? ` — ${selectedUser.customDeactivationReason}`
                        : ''}</div>
                  )}
                  <div><span style={{ color: 'var(--text-muted)' }}>Reactivated: </span>
                    {selectedUser.reactivatedAt ? new Date(selectedUser.reactivatedAt).toLocaleString() : '—'}</div>
                  <div><span style={{ color: 'var(--text-muted)' }}>Next deactivation allowed: </span>
                    {selectedUser.nextDeactivationAllowedAt
                      ? new Date(selectedUser.nextDeactivationAllowedAt).toLocaleString()
                      : '—'}</div>
                </>
              )}
            </div>

            {selectedUser.bio && (
              <div style={{
                background: 'var(--bg-input)', padding: '0.75rem', borderRadius: 'var(--radius-md)',
                fontSize: '0.85rem', color: 'var(--text-secondary)',
              }}>
                <strong style={{ color: 'var(--text-primary)' }}>Bio: </strong>{selectedUser.bio}
              </div>
            )}

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem' }}>
              <button className="btn btn-secondary" onClick={() => { setDetailModalOpen(false); openStatusModal(selectedUser); }}>
                <UserX size={15} /> Update Status
              </button>
              <button className="btn btn-secondary" onClick={() => setDetailModalOpen(false)}>Close</button>
            </div>
          </div>
        )}
      </Modal>

      {/* ── Modal: Add New User ── */}
      <Modal isOpen={createModalOpen} onClose={() => setCreateModalOpen(false)} title="Add New User Account">
        <form onSubmit={handleCreateUser}>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Username *</label>
              <input
                type="text" className="input-field"
                placeholder="e.g. rahul_99"
                value={createForm.username}
                onChange={(e) => setCreateForm({ ...createForm, username: e.target.value })}
                required
              />
            </div>
            <div className="form-group">
              <label className="form-label">Full Name</label>
              <input
                type="text" className="input-field"
                placeholder="e.g. Rahul Sharma"
                value={createForm.fullName}
                onChange={(e) => setCreateForm({ ...createForm, fullName: e.target.value })}
              />
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">Email Address *</label>
            <input
              type="email" className="input-field"
              placeholder="e.g. rahul@gmail.com"
              value={createForm.email}
              onChange={(e) => setCreateForm({ ...createForm, email: e.target.value })}
              required
            />
          </div>

          <div className="form-group">
            <label className="form-label">Initial Password *</label>
            <input
              type="password" className="input-field"
              placeholder="Min 6 characters"
              value={createForm.password}
              onChange={(e) => setCreateForm({ ...createForm, password: e.target.value })}
              required
            />
          </div>

          <div style={{
            background: 'rgba(99,102,241,0.08)', border: '1px solid rgba(99,102,241,0.2)',
            borderRadius: 'var(--radius-md)', padding: '0.65rem 0.9rem',
            fontSize: '0.8rem', color: 'var(--text-secondary)', marginBottom: '1rem',
          }}>
            ℹ️ This will create a regular user account with <strong>role: user</strong>. The user can log in via the Yaarox app.
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.25rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setCreateModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Creating...' : 'Create User'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export default Users;
