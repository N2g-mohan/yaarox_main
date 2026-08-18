import React, { useState, useEffect } from 'react';
import api from '../api/axiosInstance';
import StatsCard from '../components/StatsCard';
import { Users, FileText, Video, ShieldAlert, Eye, UserCheck, AlertTriangle, TrendingUp } from 'lucide-react';
import { AreaChart, Area, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid } from 'recharts';

export const Dashboard = () => {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    fetchStats();
  }, []);

  const fetchStats = async () => {
    try {
      setLoading(true);
      const res = await api.get('/admin/dashboard/stats');
      if (res.data.success) {
        setStats(res.data.stats);
      }
    } catch (err) {
      console.error('Failed to load dashboard stats:', err);
      setError('Could not load real-time backend statistics.');
    } finally {
      setLoading(false);
    }
  };

  if (loading) {
    return (
      <div style={{ padding: '3rem', textAlign: 'center', color: 'var(--text-secondary)' }}>
        Loading real-time production analytics...
      </div>
    );
  }

  if (error) {
    return (
      <div className="card" style={{ borderLeft: '4px solid var(--accent-danger)' }}>
        <p style={{ color: 'var(--accent-danger)' }}>{error}</p>
        <button className="btn btn-secondary btn-sm" onClick={fetchStats} style={{ marginTop: '1rem' }}>
          Retry Fetching Stats
        </button>
      </div>
    );
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '2rem' }}>
      {/* Top Stat Cards Grid */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '1.25rem' }}>
        <StatsCard
          title="Total Users"
          value={stats?.totalUsers || 0}
          icon={Users}
          change={stats?.newUsersLast7Days}
          changeText="new in last 7 days"
          color="var(--accent-primary)"
        />
        <StatsCard
          title="Total Posts"
          value={stats?.totalPosts || 0}
          icon={FileText}
          change={stats?.newPostsLast7Days}
          changeText="posts in 7 days"
          color="var(--accent-info)"
        />
        <StatsCard
          title="Total Reels"
          value={stats?.totalReels || 0}
          icon={Video}
          change={stats?.newReelsLast7Days}
          changeText="reels in 7 days"
          color="var(--accent-secondary)"
        />
        <StatsCard
          title="Total Views"
          value={stats?.totalViews || 0}
          icon={Eye}
          changeText="across posts & reels"
          color="var(--accent-success)"
        />
        <StatsCard
          title="Pending Reports"
          value={stats?.pendingReports || 0}
          icon={ShieldAlert}
          changeText="requires moderation"
          color="var(--accent-warning)"
        />
      </div>

      {/* User Account Breakdown & Moderation Overview */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(300px, 1fr))', gap: '1.5rem' }}>
        {/* User Account Status */}
        <div className="card">
          <h3 style={{ fontSize: '1rem', fontWeight: 600, color: 'var(--text-primary)', marginBottom: '1.25rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
            <UserCheck size={18} color="var(--accent-success)" /> Account Status Overview
          </h3>
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '0.75rem', borderRadius: 'var(--radius-md)', backgroundColor: 'var(--bg-input)' }}>
              <span style={{ fontSize: '0.875rem', color: 'var(--text-secondary)' }}>Active Users</span>
              <strong style={{ color: 'var(--accent-success)', fontSize: '1.1rem' }}>{stats?.activeUsers || 0}</strong>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '0.75rem', borderRadius: 'var(--radius-md)', backgroundColor: 'var(--bg-input)' }}>
              <span style={{ fontSize: '0.875rem', color: 'var(--text-secondary)' }}>Suspended Accounts</span>
              <strong style={{ color: 'var(--accent-warning)', fontSize: '1.1rem' }}>{stats?.suspendedUsers || 0}</strong>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '0.75rem', borderRadius: 'var(--radius-md)', backgroundColor: 'var(--bg-input)' }}>
              <span style={{ fontSize: '0.875rem', color: 'var(--text-secondary)' }}>Banned Accounts</span>
              <strong style={{ color: 'var(--accent-danger)', fontSize: '1.1rem' }}>{stats?.bannedUsers || 0}</strong>
            </div>
          </div>
        </div>

        {/* Quick Action Info */}
        <div className="card">
          <h3 style={{ fontSize: '1rem', fontWeight: 600, color: 'var(--text-primary)', marginBottom: '1.25rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
            <AlertTriangle size={18} color="var(--accent-warning)" /> Moderation Quick Status
          </h3>
          <div style={{ fontSize: '0.875rem', color: 'var(--text-secondary)', lineHeight: 1.6 }}>
            <p style={{ marginBottom: '0.75rem' }}>
              Currently, there are <strong style={{ color: '#fff' }}>{stats?.pendingReports || 0} pending reports</strong> in the queue awaiting review.
            </p>
            <p>
              Super Admins and Moderators can inspect flagged content, issue account warnings, or suspend users directly from the moderation tabs.
            </p>
          </div>
        </div>
      </div>

      {/* Analytics Chart */}
      {stats?.dailySeries && stats.dailySeries.length > 0 && (
        <div className="card">
          <h3 style={{ fontSize: '1rem', fontWeight: 600, color: 'var(--text-primary)', marginBottom: '1.5rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
            <TrendingUp size={18} color="var(--accent-primary)" /> Daily Analytics Activity Trend
          </h3>
          <div style={{ width: '100%', height: 320 }}>
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={stats.dailySeries}>
                <defs>
                  <linearGradient id="colorViews" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="var(--accent-primary)" stopOpacity={0.4}/>
                    <stop offset="95%" stopColor="var(--accent-primary)" stopOpacity={0}/>
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" stroke="var(--border-color)" />
                <XAxis dataKey="date" stroke="var(--text-muted)" fontSize={12} />
                <YAxis stroke="var(--text-muted)" fontSize={12} />
                <Tooltip
                  contentStyle={{ backgroundColor: 'var(--bg-card)', borderColor: 'var(--border-color)', color: 'var(--text-primary)' }}
                />
                <Area type="monotone" dataKey="views" stroke="var(--accent-primary)" fillOpacity={1} fill="url(#colorViews)" />
              </AreaChart>
            </ResponsiveContainer>
          </div>
        </div>
      )}
    </div>
  );
};

export default Dashboard;
