import React from 'react';

export const Badge = ({ children, variant = 'active', className = '' }) => {
  return (
    <span className={`badge badge-${variant} ${className}`}>
      {children}
    </span>
  );
};

export default Badge;
