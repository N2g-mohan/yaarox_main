export const DEACTIVATION_REASONS = Object.freeze({
  need_break: 'I need a break from YaaroX.',
  privacy_concerns: 'Privacy concerns.',
  too_many_notifications: 'Too many notifications.',
  account_security: 'I am concerned about my account security.',
  not_useful: 'I am not finding YaaroX useful.',
  new_account: 'I want to create a new account.',
  other: 'Other.',
});

export const DEACTIVATION_COOLDOWN_MS = 3 * 24 * 60 * 60 * 1000;

export const validateDeactivationReason = ({ reason, customReason = '' }) => {
  if (!Object.prototype.hasOwnProperty.call(DEACTIVATION_REASONS, reason)) {
    return { error: 'Select a valid deactivation reason.' };
  }

  const normalizedCustomReason = typeof customReason === 'string'
    ? customReason.trim()
    : '';
  if (reason === 'other' && !normalizedCustomReason) {
    return { error: 'Enter your reason to continue.' };
  }
  if (normalizedCustomReason.length > 500) {
    return { error: 'Reason must be 500 characters or fewer.' };
  }

  return {
    reason,
    customReason: reason === 'other' ? normalizedCustomReason : '',
  };
};

export const getCooldownRemainingMs = (allowedAt, now = new Date()) => {
  if (!allowedAt) return 0;
  return Math.max(0, new Date(allowedAt).getTime() - now.getTime());
};
