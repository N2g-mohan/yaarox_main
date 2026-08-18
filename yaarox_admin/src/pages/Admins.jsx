import React, { useState, useEffect, useCallback } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import Modal from '../components/Modal';
import { useAuth } from '../context/AuthContext';
import { Search, Shield, UserPlus, Crown, X } from 'lucide-react';
import { getImageUrl, getInitials } from '../utils/imageUrl';

export const Admins = () => {
  const [admins, setAdmins] = useState([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);

  const [search, setSearch] = useState('');
  const [roleFilter, setRoleFilter] = useState('');

  // === Provision New Staff Modal ===
  const [createModalOpen, setCreateModalOpen] = useState(false);
  const [formData, setFormData] = useState({
    username: '',
    email: '',
    password: '',
    fullName: '',
    role: 'moderator',
  });

  // === Change Role / Revoke Modal ===
  const [selectedAdmin, setSelectedAdmin] = useState(null);
  const [roleModalOpen, setRoleModalOpen] = useState(false);
  const [newRole, setNewRole] = useState('admin');

  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  const { hasRole, admin: currentAdmin } = useAuth();

  // ─── Fetch Staff List ──────────────────────────────────────────
  const fetchAdmins = useCallback(async () => {
    try {
      setLoading(true);
      const params = {
        page,
        limit: 10,
        search,
        isStaff: 'true',
        ...(roleFilter ? { role: roleFilter } : {}),
      };
      const res = await api.get('/admin/users', { params });
      if (res.data.success) {
        setAdmins(res.data.users);
        setTotalPages(res.data.pagination.totalPages);
        setTotal(res.data.pagination.total);
      }
    } catch (err) {
      console.error('Failed to fetch admin accounts:', err);
    } finally {
      setLoading(false);
    }
  }, [page, search, roleFilter]);

  useEffect(() => { fetchAdmins(); }, [fetchAdmins]);


  // ─── Handlers ─────────────────────────────────────────────────
  const handleCreateAdmin = async (e) => {
    e.preventDefault();
    setActionLoading(true);
    try {
      const res = await api.post('/admin/users/create-admin', formData);
      if (res.data.success) {
        setMessage({ type: 'success', text: res.data.message || 'Staff account created successfully' });
        setCreateModalOpen(false);
        setFormData({ username: '', email: '', password: '', fullName: '', role: 'moderator' });
        fetchAdmins();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to create staff user' });
    } finally {
      setActionLoading(false);
    }
  };

  const handleRoleUpdate = async (e) => {
    e.preventDefault();
    if (!selectedAdmin) return;
    setActionLoading(true);
    try {
      const res = await api.patch(`/admin/users/${selectedAdmin._id}/role`, { role: newRole });
      if (res.data.success) {
        setMessage({ type: 'success', text: `Role updated to ${newRole}` });
        setRoleModalOpen(false);
        fetchAdmins();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to update role' });
    } finally {
      setActionLoading(false);
    }
  };

  const openRoleModal = (adminItem) => {
    setSelectedAdmin(adminItem);
    setNewRole(adminItem.role || 'admin');
    setRoleModalOpen(true);
  };

  const avatarBg = (role) => {
    if (role === 'super_admin') return 'linear-gradient(135deg, #f59e0b, #d97706)';
    if (role === 'admin') return 'linear-gradient(135deg, #8b5cf6, #6d28d9)';
    return 'linear-gradient(135deg, #3b82f6, #1d4ed8)';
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
            <Crown size={20} color="var(--accent-secondary)" /> Administrative Staff & Team
          </h2>
          <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.25rem' }}>
            {total} staff account{total !== 1 ? 's' : ''} — Super Admins, Admins, and Moderators only
          </p>
        </div>

        {hasRole('super_admin') && (
          <div style={{ display: 'flex', gap: '0.75rem', flexWrap: 'wrap' }}>
            <button className="btn btn-primary" onClick={() => setCreateModalOpen(true)}>
              <UserPlus size={16} /> Provision New Staff Account
            </button>
          </div>
        )}
      </div>

      {/* Search & Role Filter */}
      <div className="card" style={{ display: 'flex', flexWrap: 'wrap', gap: '1rem', alignItems: 'center' }}>
        <div style={{ position: 'relative', minWidth: '280px', flex: 1 }}>
          <Search size={18} style={{ position: 'absolute', left: '0.9rem', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            type="text"
            className="input-field"
            style={{ paddingLeft: '2.5rem' }}
            placeholder="Search staff by username, email, name..."
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1); }}
          />
        </div>
        <select
          className="select-field"
          style={{ width: '170px' }}
          value={roleFilter}
          onChange={(e) => { setRoleFilter(e.target.value); setPage(1); }}
        >
          <option value="">All Staff Roles</option>
          <option value="super_admin">Super Admin</option>
          <option value="admin">Admin</option>
          <option value="moderator">Moderator</option>
        </select>
      </div>

      {/* Staff Table */}
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>Staff Member</th>
              <th>Email</th>
              <th>Role</th>
              <th>Status</th>
              <th>Account ID</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan="6" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>
                  Loading staff accounts...
                </td>
              </tr>
            ) : admins.length === 0 ? (
              <tr>
                <td colSpan="6" style={{ textAlign: 'center', padding: '3rem', color: 'var(--text-muted)' }}>
                  <Crown size={32} style={{ opacity: 0.3, display: 'block', margin: '0 auto 0.5rem' }} />
                  No staff accounts found.
                </td>
              </tr>
            ) : (
              admins.map((adminItem) => (
                <tr key={adminItem._id}>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '0.75rem' }}>
                      <div style={{
                        width: '38px', height: '38px', borderRadius: '50%',
                        background: avatarBg(adminItem.role),
                        color: '#fff', display: 'flex', alignItems: 'center',
                        justifyContent: 'center', fontWeight: 700, fontSize: '0.85rem',
                        overflow: 'hidden', flexShrink: 0,
                      }}>
                        {getImageUrl(adminItem.profilePicture)
                          ? <img src={getImageUrl(adminItem.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display = 'none'; }} />
                          : getInitials(adminItem.username)}
                      </div>
                      <div>
                        <div style={{ fontWeight: 600, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.35rem' }}>
                          {adminItem.username}
                          {adminItem._id === currentAdmin?.id && (
                            <span style={{ fontSize: '0.65rem', background: 'var(--accent-success)', color: '#fff', padding: '1px 6px', borderRadius: '99px' }}>You</span>
                          )}
                          {adminItem.role === 'super_admin' && <Crown size={12} color="#f59e0b" />}
                        </div>
                        <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                          {adminItem.fullName || 'Yaarox Staff'}
                        </div>
                      </div>
                    </div>
                  </td>
                  <td style={{ fontSize: '0.85rem' }}>{adminItem.email}</td>
                  <td><Badge variant={adminItem.role}>{adminItem.role?.replace('_', ' ')}</Badge></td>
                  <td><Badge variant={adminItem.status || 'active'}>{adminItem.status || 'active'}</Badge></td>
                  <td style={{ fontSize: '0.72rem', fontFamily: 'monospace', color: 'var(--text-muted)', maxWidth: '140px', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                    {adminItem._id}
                  </td>
                  <td>
                    {hasRole('super_admin') && adminItem._id !== currentAdmin?.id ? (
                      <button className="btn btn-secondary btn-sm" onClick={() => openRoleModal(adminItem)}>
                        <Shield size={13} /> Change Role / Revoke
                      </button>
                    ) : (
                      <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                        {adminItem._id === currentAdmin?.id ? 'Your account' : 'Protected'}
                      </span>
                    )}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>

        <Pagination page={page} totalPages={totalPages} total={total} limit={10} onPageChange={setPage} />
      </div>

      {/* ── Modal: Provision New Staff Account ── */}
      <Modal isOpen={createModalOpen} onClose={() => setCreateModalOpen(false)} title="Provision New Staff Account">
        <form onSubmit={handleCreateAdmin}>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Username *</label>
              <input
                type="text" className="input-field"
                value={formData.username}
                onChange={(e) => setFormData({ ...formData, username: e.target.value })}
                required placeholder="e.g. john_mod"
              />
            </div>
            <div className="form-group">
              <label className="form-label">Full Name</label>
              <input
                type="text" className="input-field"
                value={formData.fullName}
                onChange={(e) => setFormData({ ...formData, fullName: e.target.value })}
                placeholder="e.g. John Doe"
              />
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">Email Address *</label>
            <input
              type="email" className="input-field"
              value={formData.email}
              onChange={(e) => setFormData({ ...formData, email: e.target.value })}
              required placeholder="e.g. john@yaarox.com"
            />
          </div>

          <div className="form-group">
            <label className="form-label">Initial Password *</label>
            <input
              type="password" className="input-field"
              value={formData.password}
              onChange={(e) => setFormData({ ...formData, password: e.target.value })}
              required placeholder="Min 8 chars, include uppercase & number"
            />
          </div>

          <div className="form-group">
            <label className="form-label">Staff Role *</label>
            <select className="select-field" value={formData.role} onChange={(e) => setFormData({ ...formData, role: e.target.value })}>
              <option value="moderator">Moderator — Content review only</option>
              <option value="admin">Admin — Full user & content management</option>
              <option value="super_admin">Super Admin — System control & staff creation</option>
            </select>
          </div>

          {message.text && (
            <div className={`toast toast-${message.type}`} style={{ marginBottom: '1rem' }}>
              <span>{message.text}</span>
            </div>
          )}

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setCreateModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Provisioning...' : 'Create Staff Account'}
            </button>
          </div>
        </form>
      </Modal>

      {/* ── Modal: Change Role / Revoke ── */}
      <Modal isOpen={roleModalOpen} onClose={() => setRoleModalOpen(false)} title={`Change Role: @${selectedAdmin?.username}`}>
        <form onSubmit={handleRoleUpdate}>
          <div style={{
            background: 'var(--bg-input)', borderRadius: 'var(--radius-md)',
            padding: '0.75rem 1rem', marginBottom: '1.25rem',
            display: 'flex', alignItems: 'center', gap: '0.75rem',
          }}>
            <div style={{
              width: '38px', height: '38px', borderRadius: '50%',
              background: avatarBg(selectedAdmin?.role),
              color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center', fontWeight: 700,
            }}>
              {selectedAdmin?.username?.substring(0, 2).toUpperCase()}
            </div>
            <div>
              <div style={{ fontWeight: 700, color: 'var(--text-primary)' }}>@{selectedAdmin?.username}</div>
              <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                Current role: <Badge variant={selectedAdmin?.role}>{selectedAdmin?.role}</Badge>
              </div>
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">New Role</label>
            <select className="select-field" value={newRole} onChange={(e) => setNewRole(e.target.value)}>
              <option value="super_admin">Super Admin</option>
              <option value="admin">Admin</option>
              <option value="moderator">Moderator</option>
              <option value="user">User (Revoke staff access)</option>
            </select>
          </div>

          {newRole === 'user' && (
            <div style={{
              background: 'rgba(239,68,68,0.1)', border: '1px solid rgba(239,68,68,0.3)',
              borderRadius: 'var(--radius-md)', padding: '0.75rem 1rem',
              fontSize: '0.83rem', color: '#f87171', marginBottom: '1rem',
            }}>
              ⚠️ Demoting to <strong>User</strong> will immediately revoke all admin panel access.
            </div>
          )}

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setRoleModalOpen(false)}>Cancel</button>
            <button
              type="submit"
              className={`btn ${newRole === 'user' ? 'btn-danger' : 'btn-primary'}`}
              disabled={actionLoading}
            >
              {actionLoading ? 'Saving...' : newRole === 'user' ? 'Revoke & Demote' : 'Update Role'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export default Admins;
