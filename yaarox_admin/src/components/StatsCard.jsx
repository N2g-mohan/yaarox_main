import React from 'react';

export const StatsCard = ({ title, value, icon: Icon, change, changeText, color = 'var(--accent-primary)' }) => {
  return (
    <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: '0.75rem' }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <span style={{ fontSize: '0.825rem', fontWeight: 600, color: 'var(--text-secondary)', textTransform: 'uppercase', letterSpacing: '0.05em' }}>
          {title}
        </span>
        {Icon && (
          <div style={{
            padding: '0.5rem',
            borderRadius: 'var(--radius-md)',
            backgroundColor: `${color}20`,
            color: color,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}>
            <Icon size={20} />
          </div>
        )}
      </div>

      <div style={{ fontSize: '1.85rem', fontWeight: 700, color: 'var(--text-primary)', letterSpacing: '-0.02em' }}>
        {typeof value === 'number' ? value.toLocaleString() : value}
      </div>

      {changeText && (
        <div style={{ display: 'flex', alignItems: 'center', gap: '0.4rem', fontSize: '0.775rem' }}>
          {change !== undefined && (
            <span style={{
              fontWeight: 600,
              color: change >= 0 ? 'var(--accent-success)' : 'var(--accent-danger)',
            }}>
              {change >= 0 ? `+${change}` : change}
            </span>
          )}
          <span style={{ color: 'var(--text-muted)' }}>{changeText}</span>
        </div>
      )}
    </div>
  );
};

export default StatsCard;
