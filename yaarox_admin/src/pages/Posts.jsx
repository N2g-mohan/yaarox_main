import React, { useState, useEffect, useCallback } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Pagination from '../components/Pagination';
import Modal from '../components/Modal';
import { Search, Trash2, Eye, Heart, MessageSquare, Share2, Filter } from 'lucide-react';
import { getImageUrl, getInitials } from '../utils/imageUrl';

export const Posts = () => {
  const [posts, setPosts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [page, setPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [total, setTotal] = useState(0);

  const [search, setSearch] = useState('');
  const [deletedFilter, setDeletedFilter] = useState('');

  const [selectedPost, setSelectedPost] = useState(null);
  const [deleteModalOpen, setDeleteModalOpen] = useState(false);
  const [previewModalOpen, setPreviewModalOpen] = useState(false);
  const [previewTab, setPreviewTab] = useState('content'); // 'content' | 'likes' | 'comments'

  const [deleteReason, setDeleteReason] = useState('');
  const [hardDelete, setHardDelete] = useState(false);
  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  const fetchPosts = useCallback(async () => {
    try {
      setLoading(true);
      const params = {
        page,
        limit: 10,
        search,
        isDeleted: deletedFilter,
      };

      const res = await api.get('/admin/posts', { params });
      if (res.data.success) {
        setPosts(res.data.posts);
        setTotalPages(res.data.pagination.totalPages);
        setTotal(res.data.pagination.total);
      }
    } catch (err) {
      console.error('Failed to fetch posts:', err);
    } finally {
      setLoading(false);
    }
  }, [page, search, deletedFilter]);

  useEffect(() => {
    fetchPosts();
  }, [fetchPosts]);

  const handleDeletePost = async (e) => {
    e.preventDefault();
    if (!selectedPost) return;

    setActionLoading(true);
    try {
      const res = await api.delete(`/admin/posts/${selectedPost._id}`, {
        data: {
          reason: deleteReason,
          hardDelete,
        },
      });

      if (res.data.success) {
        setMessage({ type: 'success', text: res.data.message });
        setDeleteModalOpen(false);
        fetchPosts();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to delete post' });
    } finally {
      setActionLoading(false);
    }
  };

  const openDeleteModal = (post) => {
    setSelectedPost(post);
    setDeleteReason('Violates community standards');
    setHardDelete(false);
    setDeleteModalOpen(true);
  };

  const openPreviewModal = (post) => {
    setSelectedPost(post);
    setPreviewTab('content');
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

      {/* Control Bar */}
      <div className="card" style={{ display: 'flex', flexWrap: 'wrap', gap: '1rem', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ position: 'relative', minWidth: '280px', flex: 1 }}>
          <Search size={18} style={{ position: 'absolute', left: '0.9rem', top: '50%', transform: 'translateY(-50%)', color: 'var(--text-muted)' }} />
          <input
            type="text"
            className="input-field"
            style={{ paddingLeft: '2.5rem' }}
            placeholder="Search posts by caption, category, hashtags..."
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1); }}
          />
        </div>

        <div style={{ display: 'flex', gap: '0.75rem', alignItems: 'center' }}>
          <Filter size={16} style={{ color: 'var(--text-muted)' }} />
          <select
            className="select-field"
            style={{ width: '150px' }}
            value={deletedFilter}
            onChange={(e) => { setDeletedFilter(e.target.value); setPage(1); }}
          >
            <option value="">All Statuses</option>
            <option value="false">Active Posts</option>
            <option value="true">Deleted Posts</option>
          </select>
        </div>
      </div>

      {/* Posts Table */}
      <div className="table-container">
        <table className="data-table">
          <thead>
            <tr>
              <th>Author</th>
              <th>Media</th>
              <th>Caption & Category</th>
              <th>Visibility</th>
              <th>Engagement</th>
              <th>Views</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan="8" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  Loading posts...
                </td>
              </tr>
            ) : posts.length === 0 ? (
              <tr>
                <td colSpan="8" style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)' }}>
                  No posts found matching your search.
                </td>
              </tr>
            ) : (
              posts.map((post) => (
                <tr key={post._id} style={{ opacity: post.isDeleted ? 0.6 : 1 }}>
                  <td>
                    <div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>
                      @{post.userId?.username || 'Unknown'}
                    </div>
                    <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                      {new Date(post.createdAt).toLocaleDateString()}
                    </div>
                  </td>
                  <td>
                    {post.media && post.media.length > 0 ? (
                      <div
                        onClick={() => openPreviewModal(post)}
                        style={{
                          width: '44px',
                          height: '44px',
                          borderRadius: 'var(--radius-md)',
                          overflow: 'hidden',
                          cursor: 'pointer',
                          border: '1px solid var(--border-color)',
                        }}
                      >
                        <img
                          src={getImageUrl(post.media[0].url)}
                          alt=""
                          style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                          onError={(e) => { e.target.parentElement.innerHTML = '<span style="font-size:0.7rem;color:var(--text-muted);padding:4px">No preview</span>'; }}
                        />
                      </div>
                    ) : (
                      <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>Text only</span>
                    )}
                  </td>
                  <td style={{ maxWidth: '280px' }}>
                    <div style={{ fontSize: '0.85rem', color: 'var(--text-primary)', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {post.caption || 'No caption'}
                    </div>
                    {post.category && (
                      <span style={{ fontSize: '0.725rem', color: 'var(--accent-primary)' }}>
                        #{post.category}
                      </span>
                    )}
                  </td>
                  <td>
                    <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)' }}>{post.visibility || 'public'}</span>
                  </td>
                  <td style={{ fontSize: '0.8rem', color: 'var(--text-secondary)' }}>
                    <div style={{ display: 'flex', gap: '0.6rem', alignItems: 'center' }}>
                      <span style={{ display: 'flex', alignItems: 'center', gap: '0.2rem' }}><Heart size={13} color="var(--accent-danger)" /> {post.likes || 0}</span>
                      <span style={{ display: 'flex', alignItems: 'center', gap: '0.2rem' }}><MessageSquare size={13} color="var(--accent-info)" /> {post.commentsCount || 0}</span>
                    </div>
                  </td>
                  <td style={{ fontSize: '0.85rem', fontWeight: 600 }}>
                    {post.views || 0}
                  </td>
                  <td>
                    <Badge variant={post.isDeleted ? 'deleted' : 'active'}>
                      {post.isDeleted ? 'Deleted' : 'Active'}
                    </Badge>
                  </td>
                  <td>
                    <div style={{ display: 'flex', gap: '0.4rem' }}>
                      <button
                        className="btn btn-secondary btn-icon"
                        title="Preview Post"
                        onClick={() => openPreviewModal(post)}
                      >
                        <Eye size={16} />
                      </button>

                      {!post.isDeleted && (
                        <button
                          className="btn btn-danger btn-icon"
                          title="Moderate / Delete Post"
                          onClick={() => openDeleteModal(post)}
                        >
                          <Trash2 size={16} />
                        </button>
                      )}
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

      {/* Delete / Moderation Modal */}
      <Modal
        isOpen={deleteModalOpen}
        onClose={() => setDeleteModalOpen(false)}
        title="Moderate Post Content"
      >
        <form onSubmit={handleDeletePost}>
          <p style={{ fontSize: '0.875rem', color: 'var(--text-secondary)', marginBottom: '1rem' }}>
            Are you sure you want to remove post <strong style={{ color: '#fff' }}>{selectedPost?._id}</strong> by @{selectedPost?.userId?.username}?
          </p>

          <div className="form-group">
            <label className="form-label">Reason for Removal</label>
            <input
              type="text"
              className="input-field"
              value={deleteReason}
              onChange={(e) => setDeleteReason(e.target.value)}
              placeholder="Inappropriate content, spam, harassment..."
              required
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', marginBottom: '1.5rem' }}>
            <input
              type="checkbox"
              id="hardDelete"
              checked={hardDelete}
              onChange={(e) => setHardDelete(e.target.checked)}
            />
            <label htmlFor="hardDelete" style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
              Permanently purge from database (Hard delete)
            </label>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setDeleteModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-danger" disabled={actionLoading}>
              {actionLoading ? 'Deleting...' : 'Confirm Delete'}
            </button>
          </div>
        </form>
      </Modal>

      {/* Preview Modal with Likes & Comments details */}
      <Modal
        isOpen={previewModalOpen}
        onClose={() => setPreviewModalOpen(false)}
        title={`Post details by @${selectedPost?.userId?.username || 'user'}`}
        maxWidth="680px"
      >
        {selectedPost && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            {/* Modal Navigation Tabs */}
            <div style={{ display: 'flex', gap: '0.5rem', borderBottom: '1px solid var(--border-color)', paddingBottom: '0.5rem' }}>
              <button
                className={`btn btn-sm ${previewTab === 'content' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('content')}
              >
                Media & Caption
              </button>
              <button
                className={`btn btn-sm ${previewTab === 'likes' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('likes')}
                style={{ display: 'flex', alignItems: 'center', gap: '0.35rem' }}
              >
                <Heart size={14} color={previewTab === 'likes' ? '#fff' : 'var(--accent-danger)'} />
                Likes ({selectedPost.likedBy?.length || selectedPost.likes || 0})
              </button>
              <button
                className={`btn btn-sm ${previewTab === 'comments' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setPreviewTab('comments')}
                style={{ display: 'flex', alignItems: 'center', gap: '0.35rem' }}
              >
                <MessageSquare size={14} color={previewTab === 'comments' ? '#fff' : 'var(--accent-info)'} />
                Comments ({selectedPost.comments?.length || selectedPost.commentsCount || 0})
              </button>
            </div>

            {/* TAB 1: CONTENT */}
            {previewTab === 'content' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
                {selectedPost.media && selectedPost.media.length > 0 && (
                  <div style={{ width: '100%', maxHeight: '360px', borderRadius: 'var(--radius-md)', overflow: 'hidden', backgroundColor: '#000', textAlign: 'center' }}>
                    <img
                      src={getImageUrl(selectedPost.media[0].url)}
                      alt=""
                      style={{ maxHeight: '360px', maxWidth: '100%', objectFit: 'contain' }}
                      onError={(e) => { e.target.alt = 'Image not found'; }}
                    />
                  </div>
                )}
                <div style={{ backgroundColor: 'var(--bg-input)', padding: '0.85rem', borderRadius: 'var(--radius-md)' }}>
                  <p style={{ fontSize: '0.925rem', color: 'var(--text-primary)', lineHeight: 1.5, margin: 0 }}>
                    {selectedPost.caption || 'No caption provided.'}
                  </p>
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '1.25rem', fontSize: '0.85rem', color: 'var(--text-secondary)', borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem' }}>
                  <span>❤️ Likes: <strong>{selectedPost.likes || selectedPost.likedBy?.length || 0}</strong></span>
                  <span>💬 Comments: <strong>{selectedPost.commentsCount || selectedPost.comments?.length || 0}</strong></span>
                  <span>🔁 Shares: <strong>{selectedPost.shareCount || 0}</strong></span>
                  <span>👁️ Views: <strong>{selectedPost.views || 0}</strong></span>
                </div>
              </div>
            )}

            {/* TAB 2: LIKES */}
            {previewTab === 'likes' && (
              <div style={{ maxHeight: '360px', overflowY: 'auto', display: 'flex', flexDirection: 'column', gap: '0.5rem' }}>
                {!selectedPost.likedBy || selectedPost.likedBy.length === 0 ? (
                  <p style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)', fontSize: '0.85rem' }}>
                    No likes on this post yet.
                  </p>
                ) : (
                  selectedPost.likedBy.map((userObj, idx) => {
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
                {!selectedPost.comments || selectedPost.comments.length === 0 ? (
                  <p style={{ textAlign: 'center', padding: '2rem', color: 'var(--text-muted)', fontSize: '0.85rem' }}>
                    No comments on this post yet.
                  </p>
                ) : (
                  selectedPost.comments.map((c, idx) => {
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

export default Posts;
