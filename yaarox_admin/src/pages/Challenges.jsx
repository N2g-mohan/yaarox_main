import React, { useState, useEffect } from 'react';
import api from '../api/axiosInstance';
import Badge from '../components/Badge';
import Modal from '../components/Modal';
import {
  Trophy,
  Plus,
  Edit,
  Trash2,
  Zap,
  Coins,
  Flame,
  CheckCircle,
  XCircle,
  Eye,
  Award,
  Target,
  Layers,
  Sparkles,
} from 'lucide-react';

const CATEGORIES = [
  { id: 'all', name: 'All Categories' },
  { id: 'tech_coding', name: 'Tech & Coding' },
  { id: 'reels_video', name: 'Reels & Video' },
  { id: 'quiz_knowledge', name: 'Quiz & Knowledge' },
  { id: 'social', name: 'Social' },
  { id: 'battle', name: 'Battle' },
  { id: 'team', name: 'Team' },
  { id: 'learn', name: 'Learn' },
  { id: 'daily', name: 'Daily' },
];

const TASK_TYPES = [
  { value: 'CREATE_POST', label: 'Create Post' },
  { value: 'CREATE_REEL', label: 'Create Reel' },
  { value: 'LIKE_CONTENT', label: 'Like Posts/Reels' },
  { value: 'COMMENT_CONTENT', label: 'Comment on Content' },
  { value: 'SHARE_CONTENT', label: 'Share Content' },
  { value: 'SAVE_CONTENT', label: 'Save Post' },
  { value: 'FOLLOW_USERS', label: 'Follow Users' },
  { value: 'GAIN_FOLLOWERS', label: 'Gain Followers' },
  { value: 'PROFILE_NAME', label: 'Update Profile Name' },
  { value: 'PROFILE_BIO', label: 'Update Bio' },
  { value: 'PROFILE_PHOTO', label: 'Upload Avatar' },
  { value: 'DAILY_CHECKIN', label: 'Daily Check-in' },
  { value: 'STREAK', label: 'Maintain Streak' },
  { value: 'QUIZ_COMPLETE', label: 'Complete Quiz' },
  { value: 'QUIZ_SCORE', label: 'Score High on Quiz' },
  { value: 'LEARNING_COMPLETE', label: 'Complete Course' },
  { value: 'BATTLE_PARTICIPATION', label: 'Join Battle' },
  { value: 'BATTLE_WIN', label: 'Win Battle' },
  { value: 'TEAM_JOIN', label: 'Join Team' },
  { value: 'TEAM_CONTRIBUTION', label: 'Team Contribution' },
];

export const Challenges = () => {
  const [activeTab, setActiveTab] = useState('templates'); // 'templates' | 'missions' | 'winners'

  // Templates state
  const [challenges, setChallenges] = useState([]);
  const [loading, setLoading] = useState(true);
  const [selectedCategory, setSelectedCategory] = useState('all');
  const [modalOpen, setModalOpen] = useState(false);
  const [isEditing, setIsEditing] = useState(false);
  const [selectedChallenge, setSelectedChallenge] = useState(null);

  // Template form
  const [formData, setFormData] = useState({
    title: '',
    category: 'tech_coding',
    description: '',
    difficulty: 'easy',
    type: 'fixed',
    status: 'draft',
    duration: 7,
    durationUnit: 'days',
    taskMode: 'single',
    totalRoxReward: 100,
    totalXpReward: 50,
    isFeatured: false,
    image: '',
  });

  // Admin Controlled Missions state
  const [missions, setMissions] = useState([]);
  const [missionsLoading, setMissionsLoading] = useState(false);
  const [missionModalOpen, setMissionModalOpen] = useState(false);
  const [inspectMission, setInspectMission] = useState(null);
  const [missionFormData, setMissionFormData] = useState({
    title: '',
    category: 'tech_coding',
    description: '',
    difficulty: 'easy',
    duration: 7,
    durationUnit: 'days',
    tasks: [
      {
        type: 'CREATE_POST',
        title: 'Create an introductory post',
        description: 'Publish your first post to engage with friends',
        target: 1,
        unit: 'posts',
        roxReward: 50,
        xpReward: 25,
        isRequired: true,
        order: 1,
      },
    ],
  });

  // Winners Selection state
  const [winnerChallengeId, setWinnerChallengeId] = useState('');
  const [winnerType, setWinnerType] = useState('standard');
  const [winnerResult, setWinnerResult] = useState(null);
  const [winnerLoading, setWinnerLoading] = useState(false);

  const [actionLoading, setActionLoading] = useState(false);
  const [message, setMessage] = useState({ type: '', text: '' });

  useEffect(() => {
    if (activeTab === 'templates') {
      fetchChallenges();
    } else if (activeTab === 'missions') {
      fetchMissions();
    }
  }, [activeTab]);

  // Fetch challenge templates
  const fetchChallenges = async () => {
    try {
      setLoading(true);
      const res = await api.get('/admin/challenges');
      if (res.data.success) {
        setChallenges(res.data.challenges || []);
      }
    } catch (err) {
      console.error('Failed to fetch challenges:', err);
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to fetch challenges' });
    } finally {
      setLoading(false);
    }
  };

  // Fetch admin missions
  const fetchMissions = async () => {
    try {
      setMissionsLoading(true);
      const res = await api.get('/admin/challenge-missions');
      if (res.data.success) {
        const list = res.data.data?.challenges || res.data.challenges || [];
        setMissions(list);
      }
    } catch (err) {
      console.error('Failed to fetch admin missions:', err);
    } finally {
      setMissionsLoading(false);
    }
  };

  // Save challenge template
  const handleSaveTemplate = async (e) => {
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
          setMessage({ type: 'success', text: 'New challenge template created successfully' });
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

  // Delete challenge template
  const handleDelete = async (id) => {
    if (!window.confirm('Delete this challenge template permanently?')) return;
    try {
      const res = await api.delete(`/admin/challenges/${id}`);
      if (res.data.success) {
        setMessage({ type: 'success', text: 'Challenge deleted successfully' });
        fetchChallenges();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Delete failed' });
    }
  };

  const openCreateModal = () => {
    setIsEditing(false);
    setSelectedChallenge(null);
    setFormData({
      title: '',
      category: selectedCategory === 'all' ? 'tech_coding' : selectedCategory,
      description: '',
      difficulty: 'easy',
      type: 'fixed',
      status: 'draft',
      duration: 7,
      durationUnit: 'days',
      taskMode: 'single',
      totalRoxReward: 100,
      totalXpReward: 50,
      isFeatured: false,
      image: '',
    });
    setModalOpen(true);
  };

  const openEditModal = (ch) => {
    setIsEditing(true);
    setSelectedChallenge(ch);
    setFormData({
      title: ch.title || '',
      category: ch.category || 'tech_coding',
      description: ch.description || '',
      difficulty: ch.difficulty || 'easy',
      type: ch.type || 'fixed',
      status: ch.status || 'draft',
      duration: ch.duration || 1,
      durationUnit: ch.durationUnit || 'days',
      taskMode: ch.taskMode || 'single',
      totalRoxReward: ch.totalRoxReward || ch.tokenReward || 0,
      totalXpReward: ch.totalXpReward || ch.xpReward || 0,
      isFeatured: ch.isFeatured || false,
      image: ch.image || '',
    });
    setModalOpen(true);
  };

  // Create Admin Mission
  const handleSaveMission = async (e) => {
    e.preventDefault();
    setActionLoading(true);
    try {
      const res = await api.post('/admin/challenge-missions', missionFormData);
      if (res.data.success) {
        setMessage({ type: 'success', text: 'Admin Mission created successfully with configured tasks!' });
        setMissionModalOpen(false);
        fetchMissions();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to create mission' });
    } finally {
      setActionLoading(false);
    }
  };

  // Publish / Unpublish Mission
  const handleTogglePublish = async (mission) => {
    const isPublished = mission.status === 'published' || mission.status === 'active';
    const endpoint = isPublished
      ? `/admin/challenge-missions/${mission._id}/unpublish`
      : `/admin/challenge-missions/${mission._id}/publish`;

    try {
      setActionLoading(true);
      const res = await api.patch(endpoint);
      if (res.data.success) {
        setMessage({
          type: 'success',
          text: `Mission ${isPublished ? 'unpublished (moved to draft)' : 'published live'} successfully!`,
        });
        fetchMissions();
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Status change failed' });
    } finally {
      setActionLoading(false);
    }
  };

  // Inspect Mission details with tasks
  const handleInspectMission = async (mission) => {
    try {
      setActionLoading(true);
      const res = await api.get(`/admin/challenge-missions/${mission._id}`);
      if (res.data.success) {
        setInspectMission(res.data.data);
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to fetch mission details' });
    } finally {
      setActionLoading(false);
    }
  };

  // Dynamic task array in mission creation
  const handleAddTask = () => {
    const nextOrder = missionFormData.tasks.length + 1;
    setMissionFormData({
      ...missionFormData,
      tasks: [
        ...missionFormData.tasks,
        {
          type: 'LIKE_CONTENT',
          title: `Task #${nextOrder}`,
          description: '',
          target: 5,
          unit: 'likes',
          roxReward: 20,
          xpReward: 10,
          isRequired: true,
          order: nextOrder,
        },
      ],
    });
  };

  const handleRemoveTask = (index) => {
    const updated = missionFormData.tasks.filter((_, i) => i !== index);
    const reindexed = updated.map((t, i) => ({ ...t, order: i + 1 }));
    setMissionFormData({ ...missionFormData, tasks: reindexed });
  };

  const handleTaskChange = (index, field, value) => {
    const updated = [...missionFormData.tasks];
    updated[index] = { ...updated[index], [field]: value };
    setMissionFormData({ ...missionFormData, tasks: updated });
  };

  // Winner Selection Engine
  const handleSelectWinner = async () => {
    if (!winnerChallengeId) {
      setMessage({ type: 'error', text: 'Please select a challenge first' });
      return;
    }

    let endpoint = '';
    switch (winnerType) {
      case 'standard':
        endpoint = `/challenges/${winnerChallengeId}/winner/select`;
        break;
      case 'weekly':
        endpoint = `/challenges/${winnerChallengeId}/weekly/winner/select`;
        break;
      case 'monthly':
        endpoint = `/challenges/${winnerChallengeId}/monthly/winner/select`;
        break;
      case 'highest-streak':
        endpoint = `/challenges/${winnerChallengeId}/highest-streak/winner/select`;
        break;
      case 'luckiest':
        endpoint = `/challenges/${winnerChallengeId}/luckiest/winner/select`;
        break;
      case 'top-creator':
        endpoint = `/challenges/${winnerChallengeId}/top-creator/winner/select`;
        break;
      default:
        endpoint = `/challenges/${winnerChallengeId}/winner/select`;
    }

    try {
      setWinnerLoading(true);
      setWinnerResult(null);
      const res = await api.post(endpoint);
      if (res.data.success) {
        setWinnerResult(res.data.data || res.data.winner || res.data);
        setMessage({ type: 'success', text: res.data.message || 'Winner selected and rewards awarded successfully!' });
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Winner selection failed' });
    } finally {
      setWinnerLoading(false);
    }
  };

  const handleFetchCurrentWinner = async () => {
    if (!winnerChallengeId) {
      setMessage({ type: 'error', text: 'Please select a challenge first' });
      return;
    }

    let endpoint = '';
    switch (winnerType) {
      case 'standard':
        endpoint = `/challenges/${winnerChallengeId}/winner`;
        break;
      case 'weekly':
        endpoint = `/challenges/${winnerChallengeId}/weekly/winner`;
        break;
      case 'monthly':
        endpoint = `/challenges/${winnerChallengeId}/monthly/winner`;
        break;
      case 'highest-streak':
        endpoint = `/challenges/${winnerChallengeId}/highest-streak/winner`;
        break;
      case 'luckiest':
        endpoint = `/challenges/${winnerChallengeId}/luckiest/winner`;
        break;
      case 'top-creator':
        endpoint = `/challenges/${winnerChallengeId}/top-creator/winner`;
        break;
      default:
        endpoint = `/challenges/${winnerChallengeId}/winner`;
    }

    try {
      setWinnerLoading(true);
      setWinnerResult(null);
      const res = await api.get(endpoint);
      if (res.data.success) {
        setWinnerResult(res.data.data || res.data.winner || res.data);
      }
    } catch (err) {
      setMessage({ type: 'error', text: err.response?.data?.message || 'Failed to fetch existing winner' });
    } finally {
      setWinnerLoading(false);
    }
  };

  const filteredChallenges =
    selectedCategory === 'all' ? challenges : challenges.filter((c) => c.category === selectedCategory);

  const getCategoryColor = (cat) => {
    switch (cat) {
      case 'tech_coding':
        return '#7C4DFF';
      case 'reels_video':
        return '#FF4081';
      case 'quiz_knowledge':
        return '#9C27B0';
      case 'social':
        return '#FF9800';
      case 'battle':
        return '#FF5252';
      case 'team':
        return '#26C6DA';
      case 'learn':
        return '#69F0AE';
      case 'daily':
        return '#FF9100';
      default:
        return '#7C4DFF';
    }
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem' }}>
      {message.text && (
        <div className={`toast toast-${message.type}`} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <span>{message.text}</span>
          <button className="btn btn-secondary btn-sm" onClick={() => setMessage({ type: '', text: '' })}>
            Close
          </button>
        </div>
      )}

      {/* Header Bar */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '1rem' }}>
        <div>
          <h2 style={{ fontSize: '1.35rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.6rem' }}>
            <Trophy color="#FFD700" size={24} /> Challenges Control Center
          </h2>
          <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
            Authoritative Management for Templates, Multi-Task Missions & Official Winner Auditing
          </p>
        </div>

        <div style={{ display: 'flex', gap: '0.75rem' }}>
          {activeTab === 'templates' && (
            <button className="btn btn-primary" onClick={openCreateModal} style={{ display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
              <Plus size={16} /> Create Template
            </button>
          )}
          {activeTab === 'missions' && (
            <button
              className="btn btn-primary"
              onClick={() => setMissionModalOpen(true)}
              style={{ display: 'flex', alignItems: 'center', gap: '0.5rem' }}
            >
              <Plus size={16} /> Create Admin Mission
            </button>
          )}
        </div>
      </div>

      {/* Navigation Tabs */}
      <div style={{ display: 'flex', gap: '0.5rem', borderBottom: '1px solid var(--border-color)', paddingBottom: '0.5rem' }}>
        <button
          onClick={() => setActiveTab('templates')}
          className="btn"
          style={{
            backgroundColor: activeTab === 'templates' ? 'var(--accent-primary)' : 'transparent',
            color: activeTab === 'templates' ? '#fff' : 'var(--text-secondary)',
            fontWeight: 600,
            display: 'flex',
            alignItems: 'center',
            gap: '0.5rem',
            padding: '0.5rem 1rem',
            borderRadius: '8px',
          }}
        >
          <Layers size={16} /> Catalog & Templates ({challenges.length})
        </button>

        <button
          onClick={() => setActiveTab('missions')}
          className="btn"
          style={{
            backgroundColor: activeTab === 'missions' ? 'var(--accent-primary)' : 'transparent',
            color: activeTab === 'missions' ? '#fff' : 'var(--text-secondary)',
            fontWeight: 600,
            display: 'flex',
            alignItems: 'center',
            gap: '0.5rem',
            padding: '0.5rem 1rem',
            borderRadius: '8px',
          }}
        >
          <Target size={16} /> Admin Missions ({missions.length})
        </button>

        <button
          onClick={() => setActiveTab('winners')}
          className="btn"
          style={{
            backgroundColor: activeTab === 'winners' ? 'var(--accent-primary)' : 'transparent',
            color: activeTab === 'winners' ? '#fff' : 'var(--text-secondary)',
            fontWeight: 600,
            display: 'flex',
            alignItems: 'center',
            gap: '0.5rem',
            padding: '0.5rem 1rem',
            borderRadius: '8px',
          }}
        >
          <Award size={16} /> Winner Selection Engine
        </button>
      </div>

      {/* TAB 1: CHALLENGE TEMPLATES CATALOG */}
      {activeTab === 'templates' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
          {/* Category Filter Chips */}
          <div style={{ display: 'flex', gap: '0.5rem', overflowX: 'auto', paddingBottom: '0.25rem' }}>
            {CATEGORIES.map((cat) => {
              const isSelected = selectedCategory === cat.id;
              return (
                <button
                  key={cat.id}
                  onClick={() => setSelectedCategory(cat.id)}
                  className="btn"
                  style={{
                    backgroundColor: isSelected ? 'var(--accent-primary)' : 'var(--surface-color)',
                    color: isSelected ? '#fff' : 'var(--text-secondary)',
                    border: isSelected ? 'none' : '1px solid var(--border-color)',
                    fontSize: '0.8rem',
                    fontWeight: isSelected ? 700 : 500,
                    borderRadius: '20px',
                    padding: '0.4rem 0.9rem',
                    whiteSpace: 'nowrap',
                    cursor: 'pointer',
                  }}
                >
                  {cat.name}
                </button>
              );
            })}
          </div>

          {/* Templates Grid */}
          {loading ? (
            <div style={{ padding: '3rem', textAlign: 'center', color: 'var(--text-muted)' }}>
              Loading challenge templates from backend...
            </div>
          ) : filteredChallenges.length === 0 ? (
            <div style={{ padding: '3rem', textAlign: 'center', color: 'var(--text-muted)' }}>
              No challenge templates found in this category. Click <strong>"Create Template"</strong> to add one.
            </div>
          ) : (
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: '1.25rem' }}>
              {filteredChallenges.map((ch) => {
                const catColor = getCategoryColor(ch.category);
                return (
                  <div
                    key={ch._id}
                    className="card"
                    style={{
                      display: 'flex',
                      flexDirection: 'column',
                      justifyContent: 'space-between',
                      gap: '1rem',
                      borderTop: `3px solid ${catColor}`,
                    }}
                  >
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '0.75rem' }}>
                        <span
                          style={{
                            backgroundColor: `${catColor}20`,
                            color: catColor,
                            padding: '0.25rem 0.6rem',
                            borderRadius: '6px',
                            fontSize: '0.75rem',
                            fontWeight: 700,
                            textTransform: 'uppercase',
                          }}
                        >
                          {ch.category?.replace('_', ' ')}
                        </span>
                        <div style={{ display: 'flex', gap: '0.4rem', alignItems: 'center' }}>
                          {ch.isFeatured && (
                            <span style={{ fontSize: '0.75rem', color: '#FFD54F', display: 'flex', alignItems: 'center', gap: '2px', fontWeight: 700 }}>
                              <Flame size={13} /> Featured
                            </span>
                          )}
                          <Badge variant={ch.status === 'published' || ch.status === 'active' ? 'active' : 'banned'}>
                            {ch.status || 'draft'}
                          </Badge>
                        </div>
                      </div>

                      <h3 style={{ fontSize: '1.05rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
                        <Trophy size={18} color="#FFD700" /> {ch.title}
                      </h3>
                      <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.4rem', lineHeight: '1.4' }}>
                        {ch.description || 'No description provided'}
                      </p>

                      <div style={{ display: 'flex', gap: '0.6rem', marginTop: '0.6rem', fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                        <span>⏱ {ch.duration} {ch.durationUnit || 'days'}</span>
                        <span>•</span>
                        <span>Mode: {ch.taskMode || 'single'}</span>
                        <span>•</span>
                        <span>Type: {ch.type || 'fixed'}</span>
                      </div>
                    </div>

                    <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                      <div style={{ display: 'flex', gap: '0.75rem', fontSize: '0.8rem', fontWeight: 600 }}>
                        <span style={{ color: '#FFD700', display: 'flex', alignItems: 'center', gap: '0.2rem' }}>
                          <Coins size={14} /> {ch.totalRoxReward ?? ch.tokenReward ?? 0} ROX
                        </span>
                        <span style={{ color: '#9C27B0', display: 'flex', alignItems: 'center', gap: '0.2rem' }}>
                          <Zap size={14} /> {ch.totalXpReward ?? ch.xpReward ?? 0} XP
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
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* TAB 2: ADMIN CONTROLLED MISSIONS */}
      {activeTab === 'missions' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
              Create multi-task missions with structured verification rules. Changes update live in the User App once published.
            </p>
          </div>

          {missionsLoading ? (
            <div style={{ padding: '3rem', textAlign: 'center', color: 'var(--text-muted)' }}>
              Loading admin missions...
            </div>
          ) : missions.length === 0 ? (
            <div style={{ padding: '3rem', textAlign: 'center', color: 'var(--text-muted)' }}>
              No admin-controlled missions found. Click <strong>"Create Admin Mission"</strong> to launch one with tasks.
            </div>
          ) : (
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(360px, 1fr))', gap: '1.25rem' }}>
              {missions.map((m) => {
                const catColor = getCategoryColor(m.category);
                const isPub = m.status === 'published' || m.status === 'active';
                return (
                  <div
                    key={m._id}
                    className="card"
                    style={{
                      display: 'flex',
                      flexDirection: 'column',
                      justifyContent: 'space-between',
                      gap: '1rem',
                      borderLeft: `4px solid ${catColor}`,
                    }}
                  >
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '0.5rem' }}>
                        <span
                          style={{
                            backgroundColor: `${catColor}20`,
                            color: catColor,
                            padding: '0.2rem 0.5rem',
                            borderRadius: '4px',
                            fontSize: '0.75rem',
                            fontWeight: 700,
                          }}
                        >
                          {m.category?.toUpperCase()}
                        </span>
                        <Badge variant={isPub ? 'active' : 'banned'}>{m.status}</Badge>
                      </div>

                      <h3 style={{ fontSize: '1.1rem', fontWeight: 700, color: 'var(--text-primary)' }}>{m.title}</h3>
                      <p style={{ fontSize: '0.825rem', color: 'var(--text-secondary)', marginTop: '0.3rem' }}>
                        {m.description || 'Admin created mission with tasks'}
                      </p>

                      <div style={{ display: 'flex', gap: '0.75rem', marginTop: '0.75rem', fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                        <span>⏱ {m.duration} {m.durationUnit || 'days'}</span>
                        <span>•</span>
                        <span>Difficulty: {m.difficulty}</span>
                      </div>
                    </div>

                    <div style={{ borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                      <div style={{ display: 'flex', gap: '0.6rem', fontSize: '0.8rem', fontWeight: 600 }}>
                        <span style={{ color: '#FFD700' }}>🪙 {m.totalRoxReward || 0} ROX</span>
                        <span style={{ color: '#9C27B0' }}>⚡ {m.totalXpReward || 0} XP</span>
                      </div>

                      <div style={{ display: 'flex', gap: '0.5rem' }}>
                        <button
                          className="btn btn-secondary btn-sm"
                          onClick={() => handleInspectMission(m)}
                          title="View Tasks & Details"
                          style={{ display: 'flex', alignItems: 'center', gap: '0.25rem' }}
                        >
                          <Eye size={14} /> Tasks
                        </button>
                        <button
                          className={`btn btn-sm ${isPub ? 'btn-danger' : 'btn-primary'}`}
                          onClick={() => handleTogglePublish(m)}
                          disabled={actionLoading}
                          style={{ display: 'flex', alignItems: 'center', gap: '0.25rem' }}
                        >
                          {isPub ? <XCircle size={14} /> : <CheckCircle size={14} />}
                          {isPub ? 'Unpublish' : 'Publish'}
                        </button>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* TAB 3: WINNER SELECTION ENGINE */}
      {activeTab === 'winners' && (
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1.5rem' }}>
          {/* Controls Card */}
          <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            <h3 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-primary)', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
              <Award color="#FFD700" size={20} /> Authoritative Winner Selection
            </h3>
            <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
              Trigger the backend deterministic winner selection algorithm. Rewards (ROX & XP) and badges are credited immediately.
            </p>

            <div className="form-group">
              <label className="form-label">Select Challenge *</label>
              <select
                className="select-field"
                value={winnerChallengeId}
                onChange={(e) => setWinnerChallengeId(e.target.value)}
              >
                <option value="">-- Choose Challenge --</option>
                {challenges.map((c) => (
                  <option key={c._id} value={c._id}>
                    {c.title} ({c.category})
                  </option>
                ))}
              </select>
            </div>

            <div className="form-group">
              <label className="form-label">Winner Selection Mode</label>
              <select
                className="select-field"
                value={winnerType}
                onChange={(e) => setWinnerType(e.target.value)}
              >
                <option value="standard">Standard Challenge Winner</option>
                <option value="weekly">Weekly Champion</option>
                <option value="monthly">Monthly Master</option>
                <option value="highest-streak">Highest Streak Challenger</option>
                <option value="luckiest">Luckiest Challenger</option>
                <option value="top-creator">Top Creator Challenger</option>
              </select>
            </div>

            <div style={{ display: 'flex', gap: '0.75rem', marginTop: '0.5rem' }}>
              <button
                className="btn btn-secondary"
                onClick={handleFetchCurrentWinner}
                disabled={winnerLoading || !winnerChallengeId}
                style={{ flex: 1 }}
              >
                {winnerLoading ? 'Checking...' : 'Check Existing Winner'}
              </button>

              <button
                className="btn btn-primary"
                onClick={handleSelectWinner}
                disabled={winnerLoading || !winnerChallengeId}
                style={{ flex: 1, display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '0.5rem' }}
              >
                <Sparkles size={16} /> {winnerLoading ? 'Selecting...' : 'Select & Award Winner'}
              </button>
            </div>
          </div>

          {/* Winner Display Card */}
          <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            <h3 style={{ fontSize: '1.15rem', fontWeight: 700, color: 'var(--text-primary)' }}>
              🏆 Winner Audit Record
            </h3>

            {winnerResult ? (
              <div
                style={{
                  backgroundColor: 'var(--surface-color)',
                  borderRadius: '12px',
                  padding: '1.25rem',
                  border: '1px solid #FFD700',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '0.75rem',
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <span style={{ color: '#FFD700', fontWeight: 700, fontSize: '0.9rem' }}>
                    👑 OFFICIAL WINNER
                  </span>
                  <Badge variant="active">VERIFIED</Badge>
                </div>

                <div style={{ fontSize: '1.2rem', fontWeight: 700, color: 'var(--text-primary)' }}>
                  {winnerResult.winner?.username ||
                    winnerResult.user?.username ||
                    winnerResult.username ||
                    winnerResult.winnerUserId ||
                    'Winner Record'}
                </div>

                <div style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                  User ID: <code>{winnerResult.winnerUserId || winnerResult.userId || winnerResult.winner?._id || 'N/A'}</code>
                </div>

                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0.5rem', marginTop: '0.5rem' }}>
                  <div style={{ backgroundColor: 'rgba(255,215,0,0.1)', padding: '0.5rem', borderRadius: '6px' }}>
                    <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>ROX Reward Awarded</div>
                    <div style={{ fontSize: '1rem', fontWeight: 700, color: '#FFD700' }}>
                      🪙 {winnerResult.roxReward || winnerResult.reward?.rox || winnerResult.tokenReward || 0}
                    </div>
                  </div>
                  <div style={{ backgroundColor: 'rgba(156,39,176,0.1)', padding: '0.5rem', borderRadius: '6px' }}>
                    <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>XP Awarded</div>
                    <div style={{ fontSize: '1rem', fontWeight: 700, color: '#9C27B0' }}>
                      ⚡ {winnerResult.xpReward || winnerResult.reward?.xp || 0}
                    </div>
                  </div>
                </div>

                {winnerResult.selectionCriteria && (
                  <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)', marginTop: '0.25rem' }}>
                    Criteria: <strong>{winnerResult.selectionCriteria}</strong>
                  </div>
                )}
              </div>
            ) : (
              <div style={{ padding: '2rem', textAlign: 'center', color: 'var(--text-muted)' }}>
                Select a challenge and click <strong>"Check Existing Winner"</strong> or <strong>"Select & Award Winner"</strong> to view authoritative backend records.
              </div>
            )}
          </div>
        </div>
      )}

      {/* MODAL: CREATE / EDIT CHALLENGE TEMPLATE */}
      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={isEditing ? 'Edit Challenge Template' : 'Create Challenge Template'}
        maxWidth="600px"
      >
        <form onSubmit={handleSaveTemplate} style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
          <div className="form-group">
            <label className="form-label">Challenge Title *</label>
            <input
              type="text"
              className="input-field"
              value={formData.title}
              onChange={(e) => setFormData({ ...formData, title: e.target.value })}
              placeholder="e.g. Master the Camera & Post"
              required
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Category *</label>
              <select
                className="select-field"
                value={formData.category}
                onChange={(e) => setFormData({ ...formData, category: e.target.value })}
              >
                {CATEGORIES.filter((c) => c.id !== 'all').map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </div>

            <div className="form-group">
              <label className="form-label">Difficulty</label>
              <select
                className="select-field"
                value={formData.difficulty}
                onChange={(e) => setFormData({ ...formData, difficulty: e.target.value })}
              >
                <option value="easy">Easy</option>
                <option value="medium">Medium</option>
                <option value="hard">Hard</option>
                <option value="expert">Expert</option>
              </select>
            </div>
          </div>

          <div className="form-group">
            <label className="form-label">Description</label>
            <textarea
              className="textarea-field"
              rows={3}
              value={formData.description}
              onChange={(e) => setFormData({ ...formData, description: e.target.value })}
              placeholder="Challenge instructions and guidelines for users..."
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Duration</label>
              <input
                type="number"
                min="1"
                className="input-field"
                value={formData.duration}
                onChange={(e) => setFormData({ ...formData, duration: parseInt(e.target.value, 10) || 1 })}
              />
            </div>

            <div className="form-group">
              <label className="form-label">Duration Unit</label>
              <select
                className="select-field"
                value={formData.durationUnit}
                onChange={(e) => setFormData({ ...formData, durationUnit: e.target.value })}
              >
                <option value="hours">Hours</option>
                <option value="days">Days</option>
                <option value="weeks">Weeks</option>
                <option value="monthly">Monthly</option>
              </select>
            </div>

            <div className="form-group">
              <label className="form-label">Status</label>
              <select
                className="select-field"
                value={formData.status}
                onChange={(e) => setFormData({ ...formData, status: e.target.value })}
              >
                <option value="draft">Draft</option>
                <option value="published">Published</option>
                <option value="active">Active</option>
                <option value="archived">Archived</option>
              </select>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Total ROX Reward 🪙</label>
              <input
                type="number"
                min="0"
                className="input-field"
                value={formData.totalRoxReward}
                onChange={(e) => setFormData({ ...formData, totalRoxReward: parseInt(e.target.value, 10) || 0 })}
              />
            </div>

            <div className="form-group">
              <label className="form-label">Total XP Reward ⚡</label>
              <input
                type="number"
                min="0"
                className="input-field"
                value={formData.totalXpReward}
                onChange={(e) => setFormData({ ...formData, totalXpReward: parseInt(e.target.value, 10) || 0 })}
              />
            </div>
          </div>

          <div className="form-group">
            <label style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', cursor: 'pointer', color: 'var(--text-primary)' }}>
              <input
                type="checkbox"
                checked={formData.isFeatured}
                onChange={(e) => setFormData({ ...formData, isFeatured: e.target.checked })}
              />
              Feature this challenge on top banner 🔥
            </label>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Saving...' : 'Save Template'}
            </button>
          </div>
        </form>
      </Modal>

      {/* MODAL: CREATE ADMIN CONTROLLED MISSION WITH DYNAMIC TASKS */}
      <Modal
        isOpen={missionModalOpen}
        onClose={() => setMissionModalOpen(false)}
        title="Create Admin-Controlled Mission with Tasks"
        maxWidth="720px"
      >
        <form onSubmit={handleSaveMission} style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
          <div className="form-group">
            <label className="form-label">Mission Title *</label>
            <input
              type="text"
              className="input-field"
              value={missionFormData.title}
              onChange={(e) => setMissionFormData({ ...missionFormData, title: e.target.value })}
              placeholder="e.g. 7-Day Social Rockstar"
              required
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr 1fr', gap: '1rem' }}>
            <div className="form-group">
              <label className="form-label">Category</label>
              <select
                className="select-field"
                value={missionFormData.category}
                onChange={(e) => setMissionFormData({ ...missionFormData, category: e.target.value })}
              >
                {CATEGORIES.filter((c) => c.id !== 'all').map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </div>

            <div className="form-group">
              <label className="form-label">Duration</label>
              <input
                type="number"
                min="1"
                className="input-field"
                value={missionFormData.duration}
                onChange={(e) => setMissionFormData({ ...missionFormData, duration: parseInt(e.target.value, 10) || 1 })}
              />
            </div>

            <div className="form-group">
              <label className="form-label">Unit</label>
              <select
                className="select-field"
                value={missionFormData.durationUnit}
                onChange={(e) => setMissionFormData({ ...missionFormData, durationUnit: e.target.value })}
              >
                <option value="days">Days</option>
                <option value="hours">Hours</option>
                <option value="weeks">Weeks</option>
              </select>
            </div>
          </div>

          {/* Dynamic Tasks Builder */}
          <div style={{ marginTop: '0.5rem', borderTop: '1px solid var(--border-color)', paddingTop: '0.75rem' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '0.75rem' }}>
              <h4 style={{ fontSize: '0.95rem', fontWeight: 700, color: 'var(--text-primary)' }}>
                Mission Tasks ({missionFormData.tasks.length})
              </h4>
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                onClick={handleAddTask}
                style={{ display: 'flex', alignItems: 'center', gap: '0.3rem' }}
              >
                <Plus size={14} /> Add Task
              </button>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '0.75rem', maxHeight: '300px', overflowY: 'auto' }}>
              {missionFormData.tasks.map((task, idx) => (
                <div
                  key={idx}
                  style={{
                    backgroundColor: 'var(--surface-color)',
                    padding: '0.75rem',
                    borderRadius: '8px',
                    border: '1px solid var(--border-color)',
                    display: 'flex',
                    flexDirection: 'column',
                    gap: '0.5rem',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span style={{ fontSize: '0.8rem', fontWeight: 700, color: 'var(--accent-primary)' }}>
                      Task #{task.order}
                    </span>
                    {missionFormData.tasks.length > 1 && (
                      <button
                        type="button"
                        className="btn btn-danger btn-icon btn-sm"
                        onClick={() => handleRemoveTask(idx)}
                      >
                        <Trash2 size={13} />
                      </button>
                    )}
                  </div>

                  <div style={{ display: 'grid', gridTemplateColumns: '1.2fr 1fr 0.6fr', gap: '0.5rem' }}>
                    <input
                      type="text"
                      className="input-field"
                      placeholder="Task Title *"
                      value={task.title}
                      onChange={(e) => handleTaskChange(idx, 'title', e.target.value)}
                      required
                    />

                    <select
                      className="select-field"
                      value={task.type}
                      onChange={(e) => handleTaskChange(idx, 'type', e.target.value)}
                    >
                      {TASK_TYPES.map((t) => (
                        <option key={t.value} value={t.value}>
                          {t.label}
                        </option>
                      ))}
                    </select>

                    <input
                      type="number"
                      min="1"
                      className="input-field"
                      placeholder="Target"
                      value={task.target}
                      onChange={(e) => handleTaskChange(idx, 'target', parseInt(e.target.value, 10) || 1)}
                    />
                  </div>

                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0.5rem' }}>
                    <input
                      type="number"
                      min="0"
                      className="input-field"
                      placeholder="ROX Reward"
                      value={task.roxReward}
                      onChange={(e) => handleTaskChange(idx, 'roxReward', parseInt(e.target.value, 10) || 0)}
                    />
                    <input
                      type="number"
                      min="0"
                      className="input-field"
                      placeholder="XP Reward"
                      value={task.xpReward}
                      onChange={(e) => handleTaskChange(idx, 'xpReward', parseInt(e.target.value, 10) || 0)}
                    />
                  </div>
                </div>
              ))}
            </div>
          </div>

          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1rem' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setMissionModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={actionLoading}>
              {actionLoading ? 'Creating...' : 'Create Mission'}
            </button>
          </div>
        </form>
      </Modal>

      {/* MODAL: INSPECT MISSION DETAILS & TASK BREAKDOWN */}
      <Modal
        isOpen={!!inspectMission}
        onClose={() => setInspectMission(null)}
        title={inspectMission?.challenge?.title || 'Mission Details'}
        maxWidth="600px"
      >
        {inspectMission && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <span style={{ fontSize: '0.85rem', color: 'var(--text-muted)' }}>
                Category: <strong>{inspectMission.challenge?.category}</strong>
              </span>
              <Badge variant={inspectMission.challenge?.status === 'published' ? 'active' : 'banned'}>
                {inspectMission.challenge?.status}
              </Badge>
            </div>

            <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
              {inspectMission.challenge?.description || 'No description provided'}
            </p>

            <h4 style={{ fontSize: '0.95rem', fontWeight: 700, color: 'var(--text-primary)', marginTop: '0.5rem' }}>
              Tasks in this Mission ({inspectMission.tasks?.length || 0})
            </h4>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '0.5rem', maxHeight: '250px', overflowY: 'auto' }}>
              {inspectMission.tasks?.map((t, idx) => (
                <div
                  key={t._id || idx}
                  style={{
                    backgroundColor: 'var(--surface-color)',
                    padding: '0.75rem',
                    borderRadius: '8px',
                    border: '1px solid var(--border-color)',
                    display: 'flex',
                    justifyContent: 'space-between',
                    alignItems: 'center',
                  }}
                >
                  <div>
                    <div style={{ fontWeight: 600, fontSize: '0.85rem', color: 'var(--text-primary)' }}>
                      #{t.order} {t.title}
                    </div>
                    <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                      Type: <code>{t.type}</code> • Target: {t.target} {t.unit || 'units'}
                    </div>
                  </div>
                  <div style={{ textAlign: 'right', fontSize: '0.8rem', fontWeight: 600 }}>
                    <div style={{ color: '#FFD700' }}>+{t.roxReward || 0} ROX</div>
                    <div style={{ color: '#9C27B0' }}>+{t.xpReward || 0} XP</div>
                  </div>
                </div>
              ))}
            </div>

            <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: '1rem' }}>
              <button className="btn btn-secondary" onClick={() => setInspectMission(null)}>
                Close
              </button>
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
};

export default Challenges;
