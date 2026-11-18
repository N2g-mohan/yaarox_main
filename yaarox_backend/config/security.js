const isUnsafePlaceholder = (value) => {
  if (!value) return true;
  const normalized = String(value).toLowerCase();
  return normalized.includes('replace_with_') || normalized.includes('<') || normalized.includes('change_me');
};

export const validateProductionSecrets = (env = process.env) => {
  if (env.NODE_ENV !== 'production') return;

  if (isUnsafePlaceholder(env.JWT_SECRET)) {
    throw new Error('JWT_SECRET must be configured with a non-placeholder production secret.');
  }

  if (isUnsafePlaceholder(env.ADMIN_PASSWORD)) {
    throw new Error('ADMIN_PASSWORD must be configured with a non-placeholder production secret.');
  }
};