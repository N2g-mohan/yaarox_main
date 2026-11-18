import React from 'react';
import { NavLink } from 'react-router-dom';
import {
  LayoutDashboard,
  Crown,
  Users,
  BadgeCheck,
  FileText,
  Video,
  ShieldAlert,
  Trophy,
  History,
  Settings,
  LogOut,
  Zap,
  MessageSquareHeart,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';

export const Sidebar = () => {
  const { admin, logout, hasRole } = useAuth();

  const navItems = [
    { label: 'Dashboard', path: '/admin/dashboard', icon: LayoutDashboard },
    { label: 'Users', path: '/admin/users', icon: Users },
    { label: 'Verification Requests', path: '/admin/verification-requests', icon: BadgeCheck },
    { label: 'Admin & Staff', path: '/admin/admins', icon: Crown },
    { label: 'Posts Moderation', path: '/admin/posts', icon: FileText },
    { label: 'Reels Moderation', path: '/admin/reels', icon: Video },
    { label: 'Reports Queue', path: '/admin/reports', icon: ShieldAlert },
    { label: 'Support Studio', path: '/admin/feedback', icon: MessageSquareHeart },
    { label: 'Challenges', path: '/admin/challenges', icon: Trophy },
  ];

  if (hasRole('super_admin', 'admin')) {
    navItems.push({ label: 'Audit Logs', path: '/admin/audit-logs', icon: History });
  }

  navItems.push({ label: 'Settings', path: '/admin/settings', icon: Settings });

  return (
    <aside style={{
      width: '260px',
      backgroundColor: 'var(--bg-sidebar)',
      borderRight: '1px solid var(--border-color)',
      display: 'flex',
      flexDirection: 'column',
      minHeight: '100vh',
      position: 'fixed',
      top: 0,
      left: 0,
      bottom: 0,
      zIndex: 100,
    }}>
      {/* Brand Header */}
      <div style={{
        padding: '1.5rem',
        display: 'flex',
        alignItems: 'center',
        gap: '0.75rem',
        borderBottom: '1px solid var(--border-color)',
      }}>
        <div style={{
          width: '38px',
          height: '38px',
          borderRadius: 'var(--radius-md)',
          background: 'linear-gradient(135deg, var(--accent-primary), var(--accent-secondary))',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          color: '#fff',
          fontWeight: 'bold',
          boxShadow: 'var(--shadow-glow)',
        }}>
          <Zap size={22} />
        </div>
        <div>
          <h2 style={{ fontSize: '1.1rem', fontWeight: 700, color: '#fff', letterSpacing: '-0.02em' }}>
            Yaarox <span style={{ fontSize: '0.7rem', color: 'var(--accent-primary)', textTransform: 'uppercase', padding: '0.1rem 0.35rem', border: '1px solid var(--accent-primary)', borderRadius: '4px', marginLeft: '0.3rem' }}>Admin</span>
          </h2>
          <p style={{ fontSize: '0.725rem', color: 'var(--text-muted)' }}>Production Management</p>
        </div>
      </div>

      {/* Navigation */}
      <nav style={{ padding: '1.25rem 0.85rem', flex: 1, display: 'flex', flexDirection: 'column', gap: '0.35rem', overflowY: 'auto' }}>
        {navItems.map((item) => {
          const Icon = item.icon;
          return (
            <NavLink
              key={item.path}
              to={item.path}
              className={({ isActive }) => `nav-link ${isActive ? 'active' : ''}`}
              style={({ isActive }) => ({
                display: 'flex',
                alignItems: 'center',
                gap: '0.75rem',
                padding: '0.7rem 0.9rem',
                borderRadius: 'var(--radius-md)',
                fontSize: '0.875rem',
                fontWeight: isActive ? 600 : 500,
                color: isActive ? '#fff' : 'var(--text-secondary)',
                backgroundColor: isActive ? 'rgba(99, 102, 241, 0.15)' : 'transparent',
                borderLeft: isActive ? '3px solid var(--accent-primary)' : '3px solid transparent',
                textDecoration: 'none',
                transition: 'all 0.15s ease',
              })}
            >
              <Icon size={18} />
              <span>{item.label}</span>
            </NavLink>
          );
        })}
      </nav>

      {/* Admin User Footer */}
      <div style={{
        padding: '1.25rem 1rem',
        borderTop: '1px solid var(--border-color)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        backgroundColor: 'rgba(0, 0, 0, 0.2)',
      }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '0.75rem', overflow: 'hidden' }}>
          <div style={{
            width: '36px',
            height: '36px',
            borderRadius: '50%',
            backgroundColor: 'var(--accent-primary)',
            color: '#fff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            fontWeight: 700,
            fontSize: '0.9rem',
            flexShrink: 0,
          }}>
            {admin?.username?.substring(0, 2).toUpperCase() || 'AD'}
          </div>
          <div style={{ overflow: 'hidden' }}>
            <p style={{ fontSize: '0.825rem', fontWeight: 600, color: 'var(--text-primary)', textOverflow: 'ellipsis', overflow: 'hidden', whiteSpace: 'nowrap' }}>
              {admin?.username || 'Admin'}
            </p>
            <span className={`badge badge-${admin?.role || 'admin'}`} style={{ fontSize: '0.65rem', padding: '0.1rem 0.4rem' }}>
              {admin?.role || 'admin'}
            </span>
          </div>
        </div>

        <button
          onClick={logout}
          title="Logout"
          className="btn btn-secondary btn-icon"
          style={{ padding: '0.4rem', color: 'var(--accent-danger)' }}
        >
          <LogOut size={16} />
        </button>
      </div>
    </aside>
  );
};

export default Sidebar;
