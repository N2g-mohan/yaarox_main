import React, { useState, useEffect } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Modal from '../components/Modal';
import { Trophy, Plus, Edit, Trash2, Award, Zap, Coins } from 'lucide-react';

export const Challenges = () => {
  const [challenges, setChallenges] = useState([]);
  const [loading, setLoading] = useState(true);

  const [selectedChallenge, setSelectedChallenge] = useState(null);
  const [modalOpen, setModalOpen] = useState(false);
  const [isEditing, setIsEditing] = useState(false);

  const [formData, setFormData] = useState({
    slug: '',
    category: 'daily',
    title: '',
    description: '',
    icon: 'auto_awesome_rounded',
    type: 'challenge',
    targetProgress: 1,
    xpReward: 100,
    coinReward: 50,
    rewardText: '',
    isActive: true,
  });

  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  useEffect(() => {
    fetchChallenges();
  }, []);

  const fetchChallenges = async () => {
    try {
      setLoading(true);
      const res = await api.get('/admin/challenges');
      if (res.data.success) {
        setChallenges(res.data.challenges);
      }
    } catch (err) {
      console.error('Failed to fetch challenges:', err);
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async (e) => {
    e.preventDefault();
    setActionLoading(true);
    try {
      if (isEditing && selectedChallenge) {
        const res = await api.put(`/admin/challenges/${selectedChallenge._id}`, formData);
        if (res.data.success) {
          setMessage({ type: 'success', text: 'Challenge template updated successfully' });
        }
      } else {
        const res = await api.post('/admin/challenges', formData);
        if (res.data.success) {
          setMessage({ type: 'success', text: 'New challenge template created' });
        }
      }
      setModalOpen(false);
      fetchChallenges();
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Operation failed' });
    } finally {
      setActionLoading(false);
    }
  };

  const handleDelete = async (id) => {
    if (!window.confirm('Delete this challenge template?')) return;
    try {
      const res = await api.delete(`/admin/challenges/${id}`);
      if (res.data.success) {
        fetchChallenges();
      }
    } catch (err) {
      console.error('Delete challenge error:', err);
    }
  };

  const openCreateModal = () => {
    setIsEditing(false);
    setSelectedChallenge(null);
    setFormData({
      slug: '',
      category: 'daily',
      title: '',
      description: '',
      icon: 'auto_awesome_rounded',
      type: 'challenge',
      targetProgress: 1,
      xpReward: 100,
      coinReward: 50,
      rewardText: '',
      isActive: true,
    });
    setModalOpen(true);
  };

  const openEditModal = (ch) => {
    setIsEditing(true);
    setSelectedChallenge(ch);
    setFormData({
      slug: ch.slug,
      category: ch.category,
      title: ch.title,
      description: ch.description || '',
      icon: ch.icon || 'auto_awesome_rounded',
      type: ch.type || 'challenge',
      targetProgress: ch.targetProgress || 1,
      xpReward: ch.xpReward || 0,
      coinReward: ch.coinReward || 0,
      rewardText: ch.rewardText || '',
      isActive: ch.isActive ?? true,
    });
    setModalOpen(true);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && (
        <div className={`toast toast-${message.type}`}>
          <span>{message.text}</span>
          <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}>Close</button>
        </div>
      )}

      {/* Header Bar */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <div>
          <h2 style={{ fontSize: '1.1rem', fontWeight: 600, color: 'var(--text-primary)' }}>Challenge Templates</h2>
          <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)' }}>Gamification system tasks, rewards & levels</p>
        </div>
        <button className="btn btn-primary" onClick={openCreateModal}>
          <Plus size={16} /> Create Challenge Template
        </button>
      </div>

      {/* Grid of Challenge Cards */}
      {loading ? (
        <div style={{ padding: '2rem', textAlign: 'center', color: 'var(--text-muted)' }}>
          Loading challenge templates...
        </div>
      ) : (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: '1.25rem' }}>
          {challenges.map((ch) => (
            <div key={ch._id} className="card" style={{ display: 'flex', flexDirection: 'column', justifyContent: 'space-between', gap: '1rem' }}>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '0.75rem' }}>
                  <Badge variant={ch.category}>{ch.category}</Badge>
                  <Badge variant={ch.isActive ? 'active' : 'banned'}>{ch.isActive ? 'Active' : 'Inactive'}</Badge>
                </div>

                <h3 style={{ fontSize: '1.05rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                  <Trophy size={18} color="var(--accent-warning)" /> {ch.title}
                </h3>
                <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.4rem' }}>
                  {ch.description || 'No description'}
                </p>
              </div>

              <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                <div style={{ display: 'flex', gap: '0.75rem', fontSize: '0.8rem', fontWeight: 600 }}>
                  <span style={{ color: 'var(--accent-primary)', display: 'flex', alignItems: 'center', gap: '0.2rem' }}>
                    <Zap size={14} /> {ch.xpReward} XP
                  </span>
                  <span style={{ color: 'var(--accent-warning)', display: 'flex', alignItems: 'center', gap: '0.2rem' }}>
                    <Coins size={14} /> {ch.coinReward} Coins
                  </span>
                </div>

                <div style={{ display: 'flex', gap: '0.4rem' }}>
                  <button className="btn btn-secondary btn-icon" onClick={() => openEditModal(ch)} title="Edit Challenge">
                    <Edit size={16} />
                  </button>
                  <button className="btn btn-danger btn-icon" onClick={() => handleDelete(ch._id)} title="Delete Challenge">
                    <Trash2 size={16} />
                  </button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Modal Form */}
      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={isEditing ? 'Edit Challenge Template' : 'Create Challenge Template'}
      >
        <form onSubmit={handleSave}>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Unique Slug</label>
              <input
                type="text"
                className="input-field"
                value={formData.slug}
                onChange={(e) => setFormData({ ...formData, slug: e.target.value })}
                required
                disabled={isEditing}
              />
            </div>

            <div className="form-group">
              <label className="form-label">Category</label>
              <select
                className="select-field"
                value={formData.category}
                onChange={(e) => setFormData({ ...formData, category: e.target.value })}
              >
                <option value="daily">Daily</option>
                <option value="weekly">Weekly</option>
                <option value="monthly">Monthly</option>
                <option value="side">Side Task</option>
                <option value="gamepass">Game Pass</option>
                <option value="mega">Mega Challenge</option>
              </select>
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">Title</label>
            <input
              type="text"
              className="input-field"
              value={formData.title}
              onChange={(e) => setFormData({ ...formData, title: e.target.value })}
              required
            />
          </div>

          <div className="form-group">
            <label className="form-label">Description</label>
            <textarea
              className="textarea-field"
              rows={2}
              value={formData.description}
              onChange={(e) => setFormData({ ...formData, description: e.target.value })}
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Target Goal</label>
              <input
                type="number"
                className="input-field"
                value={formData.targetProgress}
                onChange={(e) => setFormData({ ...formData, targetProgress: parseInt(e.target.value, 10) })}
              />
            </div>
            <div className="form-group">
              <label className="form-label">XP Reward</label>
              <input
                type="number"
                className="input-field"
                value={formData.xpReward}
                onChange={(e) => setFormData({ ...formData, xpReward: parseInt(e.target.value, 10) })}
              />
            </div>
            <div className="form-group">
              <label className="form-label">Coins Reward</label>
              <input
                type="number"
                className="input-field"
                value={formData.coinReward}
                onChange={(e) => setFormData({ ...formData, coinReward: parseInt(e.target.value, 10) })}
              />
            </div>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.5rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>Cancel</button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Saving...' : 'Save Challenge'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
};

export default Challenges;
