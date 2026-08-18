import React from 'react';
import { useAuth } from '../context/AuthContext';
import Badge from '../components/Badge';
import { ShieldCheck, Server, Key, User } from 'lucide-react';

export const Settings = () => {
  const { admin } = useAuth();

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '1.5rem', maxWidth: '800px' }}>
      {/* Profile Card */}
      <div className="card">
        <h3 style={{ fontSize: '1.1rem', fontWeight: 700, color: 'var(--text-primary)', marginBottom: '1.25rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
          <User size={20} color="var(--accent-primary)" /> Administrator Identity
        </h3>

        <div style={{ display: 'flex', alignItems: 'center', gap: '1.25rem', paddingBottom: '1.25rem', borderBottom: '1px solid var(--border-color)' }}>
          <div style={{
            width: '64px',
            height: '64px',
            borderRadius: '50%',
            backgroundColor: 'var(--accent-primary)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            fontWeight: 700,
            fontSize: '1.5rem',
            color: '#fff',
          }}>
            {admin?.username?.substring(0, 2).toUpperCase() || 'AD'}
          </div>

          <div>
            <h4 style={{ fontSize: '1.2rem', fontWeight: 700, color: 'var(--text-primary)' }}>{admin?.fullName || admin?.username}</h4>
            <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>@{admin?.username} • {admin?.email}</p>
            <div style={{ display: 'flex', gap: '0.5rem', marginTop: '0.5rem' }}>
              <Badge variant={admin?.role || 'admin'}>{admin?.role || 'admin'}</Badge>
              <Badge variant={admin?.status || 'active'}>{admin?.status || 'active'}</Badge>
            </div>
          </div>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '1rem', marginTop: '1.25rem', fontSize: '0.875rem' }}>
          <div>
            <span style={{ color: 'var(--text-muted)' }}>Admin ID:</span> <span style={{ fontFamily: 'monospace' }}>{admin?.id || admin?._id}</span>
          </div>
          <div>
            <span style={{ color: 'var(--text-muted)' }}>Role Scope:</span> <strong>{admin?.role}</strong>
          </div>
          <div>
            <span style={{ color: 'var(--text-muted)' }}>Verified Administrator:</span> <strong>{admin?.isVerified ? 'Yes' : 'No'}</strong>
          </div>
        </div>
      </div>

      {/* Backend & Environment Security Card */}
      <div className="card">
        <h3 style={{ fontSize: '1.1rem', fontWeight: 700, color: 'var(--text-primary)', marginBottom: '1.25rem', display: 'flex', alignItems: 'center', gap: '0.5rem' }}>
          <Server size={20} color="var(--accent-info)" /> System Architecture & Security
        </h3>

        <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem', fontSize: '0.875rem' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '0.75rem', backgroundColor: 'var(--bg-input)', borderRadius: 'var(--radius-md)' }}>
            <span style={{ color: 'var(--text-secondary)' }}>Backend Target URL:</span>
            <strong style={{ fontFamily: 'monospace', color: 'var(--accent-info)' }}>{import.meta.env.VITE_API_URL || 'http://localhost:5000/api'}</strong>
          </div>

          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '0.75rem', backgroundColor: 'var(--bg-input)', borderRadius: 'var(--radius-md)' }}>
            <span style={{ color: 'var(--text-secondary)' }}>Session Security:</span>
            <span style={{ color: 'var(--accent-success)', fontWeight: 600, display: 'flex', alignItems: 'center', gap: '0.3rem' }}>
              <ShieldCheck size={16} /> JWT Authorization Middleware Enforced
            </span>
          </div>

          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '0.75rem', backgroundColor: 'var(--bg-input)', borderRadius: 'var(--radius-md)' }}>
            <span style={{ color: 'var(--text-secondary)' }}>Audit Trail Logging:</span>
            <span style={{ color: 'var(--accent-success)', fontWeight: 600 }}>Active (Database Persisted)</span>
          </div>
        </div>
      </div>
    </div>
  );
};

export default Settings;
