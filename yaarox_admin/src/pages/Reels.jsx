import React, { useState, useEffect, useCallback } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import Modal from '../components/Modal';
import { Search, Trash2, Eye, Play, Heart, MessageSquare, Video } from 'lucide-react';
import { getImageUrl, getInitials } from '../utils/imageUrl';

export const Reels = () => {
  const [reels, setReels] = useState([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);

  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('');

  const [selectedReel, setSelectedReel] = useState(null);
  const [deleteModalOpen, setDeleteModalOpen] = useState(false);
  const [previewModalOpen, setPreviewModalOpen] = useState(false);
  const [previewTab, setPreviewTab] = useState('video'); // 'video' | 'likes' | 'comments'

  const [deleteReason, setDeleteReason] = useState('');
  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  const fetchReels = useCallback(async () => {
    try {
      setLoading(true);
      const params = {
        page,
        limit: 10,
        search,
        status: statusFilter,
      };

      const res = await api.get('/admin/reels', { params });
      if (res.data.success) {
        setReels(res.data.reels);
        setTotalPages(res.data.pagination.totalPages);
        setTotal(res.data.pagination.total);
      }
    } catch (err) {
      console.error('Failed to fetch reels:', err);
    } finally {
      setLoading(false);
    }
  }, [page, search, statusFilter]);

  useEffect(() => {
    fetchReels();
  }, [fetchReels]);

  const handleDeleteReel = async (e) => {
    e.preventDefault();
    if (!selectedReel) return;

    setActionLoading(true);
    try {
      const res = await api.delete(`/admin/reels/${selectedReel._id}`, {
        data: { reason: deleteReason },
      });

      if (res.data.success) {
        setMessage({ type: 'success', text: res.data.message });
        setDeleteModalOpen(false);
        fetchReels();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to delete reel' });
    } finally {
      setActionLoading(false);
    }
  };

  const openDeleteModal = (reel) => {
    setSelectedReel(reel);
    setDeleteReason('Violates video content policies');
    setDeleteModalOpen(true);
  };

  const openPreviewModal = (reel) => {
    setSelectedReel(reel);
    setPreviewTab('video');
    setPreviewModalOpen(true);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && (
        <div className={`toast toast-${message.type}`}>
          <span>{message.text}</span>
          <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}>Close</button>
        </div>
      )}

      {/* Search & Filters */}
      <div className="card" style={{ display: 'flex', flexWrap: 'wrap', gap: '1rem', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ position: 'relative', minWidth: '280px', flex: 1 }}>
          <Search size={18} style={{ position: 'absolute', left: '0.9rem', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            type="text"
            className="input-field"
            style={{ paddingLeft: '2.5rem' }}
            placeholder="Search reels by caption or category..."
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1); }}
          />
        </div>

        <select
          className="select-field"
          style={{ width: '150px' }}
          value={statusFilter}
          onChange={(e) => { setStatusFilter(e.target.value); setPage(1); }}
        >
          <option value="">All Statuses</option>
          <option value="published">Published</option>
          <option value="draft">Draft</option>
        </select>
      </div>

      {/* Reels Table */}
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>Creator</th>
              <th>Thumbnail</th>
              <th>Caption & Category</th>
              <th>Engagement</th>
              <th>Watch Time / Views</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan="7" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  Fetching reels list...
                </td>
              </tr>
            ) : reels.length === 0 ? (
              <tr>
                <td colSpan="7" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  No reels found.
                </td>
              </tr>
            ) : (
              reels.map((reel) => (
                <tr key={reel._id}>
                  <td>
                    <div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>
                      @{reel.userId?.username || 'Unknown'}
                    </div>
                    <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                      {new Date(reel.createdAt).toLocaleDateString()}
                    </div>
                  </td>
                  <td>
                    <div
                      onClick={() => openPreviewModal(reel)}
                      style={{
                        width: '44px',
                        height: '60px',
                        borderRadius: 'var(--radius-sm)',
                        backgroundColor: '#000',
                        overflow: 'hidden',
                        cursor: 'pointer',
                        position: 'relative',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      {getImageUrl(reel.thumbnailUrl) ? (
                        <img src={getImageUrl(reel.thumbnailUrl)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display = 'none'; }} />
                      ) : (
                        <Video size={18} color="var(--accent-secondary)" />
                      )}
                      <Play size={14} color="#fff" style={{ position: 'absolute', dropShadow: '0 2px 4px rgba(0,0,0,0.8)' }} />
                    </div>
                  </td>
                  <td style={{ maxWidth: '280px' }}>
                    <div style={{ fontSize: '0.85rem', color: 'var(--text-primary)', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {reel.caption || 'No caption'}
                    </div>
                    {reel.category && (
                      <span style={{ fontSize: '0.725rem', color: 'var(--accent-secondary)' }}>
                        #{reel.category}
                      </span>
                    )}
                  </td>
                  <td style={{ fontSize: '0.8rem', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'flex', gap: '0.6rem' }}>
                      <span><Heart size={13} color="var(--accent-danger)" /> {reel.likes || 0}</span>
                      <span><MessageSquare size={13} color="var(--accent-info)" /> {reel.commentsCount || 0}</span>
                    </div>
                  </td>
                  <td style={{ fontSize: '0.85rem' }}>
                    <strong>{reel.views || 0} views</strong>
                    <div style={{ fontSize: '0.725rem', color: 'var(--text-muted)' }}>
                      Avg watch: {Math.round(reel.averageWatchTime || 0)}s
                    </div>
                  </td>
                  <td>
                    <Badge variant={reel.status || 'published'}>
                      {reel.status || 'published'}
                    </Badge>
                  </td>
                  <td>
                    <div style={{ display: 'flex', gap: '0.4rem' }}>
                      <button
                        className="btn btn-secondary btn-icon"
                        title="Play / Inspect Reel"
                        onClick={() => openPreviewModal(reel)}
                      >
                        <Eye size={16} />
                      </button>

                      <button
                        className="btn btn-danger btn-icon"
                        title="Delete Reel"
                        onClick={() => openDeleteModal(reel)}
                      >
                        <Trash2 size={16} />
                      </button>
                    </div>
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

      {/* Delete Reel Modal */}
      <Modal
        isOpen={deleteModalOpen}
        onClose={() => setDeleteModalOpen(false)}
        title="Delete Reel"
      >
        <form onSubmit={handleDeleteReel}>
          <p style={{ fontSize: '0.875rem', color: 'var(--text-secondary)', marginBottom: '1rem' }}>
            Delete reel <strong style={{ color: '#fff' }}>{selectedReel?._id}</strong> by @{selectedReel?.userId?.username}?
          </p>

          <div className="form-group">
            <label className="form-label">Moderation Reason</label>
            <input
              type="text"
              className="input-field"
              value={deleteReason}
              onChange={(e) => setDeleteReason(e.target.value)}
              required
            />
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setDeleteModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-danger" disabled={actionLoading}>
              {actionLoading ? 'Deleting...' : 'Confirm Delete'}
            </button>
          </div>
        </form>
      </Modal>

      {/* Video Preview Modal with Likes & Comments */}
      <Modal
        isOpen={previewModalOpen}
        onClose={() => setPreviewModalOpen(false)}
        title={`Reel by @${selectedReel?.userId?.username || 'user'}`}
        maxWidth="560px"
      >
        {selectedReel && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            {/* Modal Navigation Tabs */}
            <div style={{ display: 'flex', gap: '0.5rem', borderBottom: '1px solid var(--border-color)', paddingBottom: '0.5rem' }}>
              <button
                className={`btn btn-sm ${previewTab === 'video' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('video')}
              >
                Video Player
              </button>
              <button
                className={`btn btn-sm ${previewTab === 'likes' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('likes')}
                style={{ display: 'flex', alignItems: 'center', gap: '0.35rem' }}
              >
                <Heart size={14} color={previewTab === 'likes' ? '#fff' : 'var(--accent-danger)'} />
                Likes ({selectedReel.likedBy?.length || selectedReel.likes || 0})
              </button>
              <button
                className={`btn btn-sm ${previewTab === 'comments' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('comments')}
                style={{ display: 'flex', alignItems: 'center', gap: '0.35rem' }}
              >
                <MessageSquare size={14} color={previewTab === 'comments' ? '#fff' : 'var(--accent-info)'} />
                Comments ({selectedReel.comments?.length || selectedReel.commentsCount || 0})
              </button>
            </div>

            {/* TAB 1: VIDEO */}
            {previewTab === 'video' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem', alignItems: 'center' }}>
                <div style={{ width: '100%', maxHeight: '380px', borderRadius: 'var(--radius-md)', overflow: 'hidden', backgroundColor: '#000' }}>
                  <video
                    src={getImageUrl(selectedReel.videoUrl)}
                    controls
                    autoPlay
                    style={{ width: '100%', maxHeight: '380px', objectFit: 'contain' }}
                  />
                </div>
                <div style={{ width: '100%', backgroundColor: 'var(--bg-input)', padding: '0.85rem', borderRadius: 'var(--radius-md)' }}>
                  <p style={{ fontSize: '0.9rem', color: 'var(--text-primary)', margin: 0 }}>
                    {selectedReel.caption || 'No caption'}
                  </p>
                </div>
                <div style={{ display: 'flex', gap: '1.25rem', fontSize: '0.85rem', color: 'var(--text-secondary)', borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem', width: '100%' }}>
                  <span>❤️ Likes: <strong>{selectedReel.likes || selectedReel.likedBy?.length || 0}</strong></span>
                  <span>💬 Comments: <strong>{selectedReel.commentsCount || selectedReel.comments?.length || 0}</strong></span>
                  <span>👁️ Views: <strong>{selectedReel.views || 0}</strong></span>
                </div>
              </div>
            )}

            {/* TAB 2: LIKES */}
            {previewTab === 'likes' && (
              <div style={{ maxHeight: '360px', overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '0.5rem' }}>
                {!selectedReel.likedBy || selectedReel.likedBy.length === 0 ? (
                  <p style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)', fontSize: '0.85rem' }}>
                    No likes on this reel yet.
                  </p>
                ) : (
                  selectedReel.likedBy.map((userObj, idx) => {
                    const u = typeof userObj === 'object' ? userObj : { _id: userObj, username: 'User' };
                    return (
                      <div
                        key={u._id || idx}
                        style={{
                          display: 'flex', alignItems: 'center', gap: '0.75rem',
                          padding: '0.6rem 0.85rem', background: 'var(--bg-input)',
                          borderRadius: 'var(--radius-md)', border: '1px solid var(--border-color)',
                        }}
                      >
                        <div style={{
                          width: '34px', height: '34px', borderRadius: '50%',
                          background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
                          color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center',
                          fontWeight: 700, fontSize: '0.8rem', overflow: 'hidden', flexShrink: 0,
                        }}>
                          {getImageUrl(u.profilePicture) ? (
                            <img src={getImageUrl(u.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display = 'none'; }} />
                          ) : (
                            getInitials(u.username)
                          )}
                        </div>
                        <div style={{ flex: 1 }}>
                          <div style={{ fontWeight: 600, fontSize: '0.875rem', color: 'var(--text-primary)' }}>
                            @{u.username || 'unknown'}
                          </div>
                          <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                            {u.fullName || u.email || 'Yaarox User'}
                          </div>
                        </div>
                      </div>
                    );
                  })
                )}
              </div>
            )}

            {/* TAB 3: COMMENTS */}
            {previewTab === 'comments' && (
              <div style={{ maxHeight: '360px', overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '0.65rem' }}>
                {!selectedReel.comments || selectedReel.comments.length === 0 ? (
                  <p style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)', fontSize: '0.85rem' }}>
                    No comments on this reel yet.
                  </p>
                ) : (
                  selectedReel.comments.map((c, idx) => {
                    const author = typeof c.userId === 'object' && c.userId !== null ? c.userId : { username: 'User' };
                    return (
                      <div
                        key={c._id || idx}
                        style={{
                          display: 'flex', gap: '0.75rem',
                          padding: '0.75rem', background: 'var(--bg-input)',
                          borderRadius: 'var(--radius-md)', border: '1px solid var(--border-color)',
                        }}
                      >
                        <div style={{
                          width: '34px', height: '34px', borderRadius: '50%',
                          background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
                          color: '#fff', display: 'flex', alignItems: 'center', justifyContent: 'center',
                          fontWeight: 700, fontSize: '0.8rem', overflow: 'hidden', flexShrink: 0,
                        }}>
                          {getImageUrl(author.profilePicture) ? (
                            <img src={getImageUrl(author.profilePicture)} alt="" style={{ width: '100%', height: '100%', objectFit: 'cover' }} onError={(e) => { e.target.style.display = 'none'; }} />
                          ) : (
                            getInitials(author.username)
                          )}
                        </div>
                        <div style={{ flex: 1 }}>
                          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                            <span style={{ fontWeight: 600, fontSize: '0.85rem', color: 'var(--text-primary)' }}>
                              @{author.username || 'User'}
                            </span>
                            <span style={{ fontSize: '0.725rem', color: 'var(--text-muted)' }}>
                              {c.createdAt ? new Date(c.createdAt).toLocaleString() : ''}
                            </span>
                          </div>
                          <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)', marginTop: '0.25rem', margin: 0, whiteSpace: 'pre-wrap' }}>
                            {c.comment || c.text || ''}
                          </p>
                        </div>
                      </div>
                    );
                  })
                )}
              </div>
            )}
          </div>
        )}
      </Modal>
    </div>
  );
};

export default Reels;
