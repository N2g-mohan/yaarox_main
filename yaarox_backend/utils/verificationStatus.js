export const VALID_VERIFICATION_STATUSES = ['none', 'pending', 'verified', 'rejected', 'revoked'];

export const normalizeVerificationStatus = (value) => {
  const normalized = String(value ?? 'none').trim().toLowerCase();
  return VALID_VERIFICATION_STATUSES.includes(normalized) ? normalized : 'none';
};

export const isVerifiedStatus = (value) => normalizeVerificationStatus(value) === 'verified';

export const canSubmitVerificationRequest = (value) => {
  const status = normalizeVerificationStatus(value);
  return !['pending', 'verified', 'revoked'].includes(status);
};
