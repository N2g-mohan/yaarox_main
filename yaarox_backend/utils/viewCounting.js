const DEFAULT_COOLDOWN_MS = 30 * 60 * 1000;

export const getCooldownMs = () => {
  const parsed = Number(process.env.VIEW_COOLDOWN_MS ?? DEFAULT_COOLDOWN_MS);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : DEFAULT_COOLDOWN_MS;
};

export const getViewerIdentity = ({ userId, sessionId }) => {
  if (userId) {
    return `user:${userId}`;
  }

  if (sessionId) {
    return `session:${sessionId}`;
  }

  return 'session:anonymous';
};

export const evaluateViewEligibility = ({
  contentType,
  duration = 0,
  watchPercentage = 0,
  lastViewedAt,
  cooldownMs = getCooldownMs(),
}) => {
  if (!contentType) {
    return { shouldCount: false, reason: 'missing-content-type', isRepeat: false };
  }

  if (lastViewedAt) {
    const ageMs = Date.now() - new Date(lastViewedAt).getTime();
    if (ageMs < cooldownMs) {
      return { shouldCount: false, reason: 'cooldown-active', isRepeat: true };
    }
  }

  if (contentType === 'reel') {
    const metDuration = duration >= 2;
    const metPercentage = watchPercentage >= 25;
    if (!metDuration && !metPercentage) {
      return { shouldCount: false, reason: 'threshold-not-met', isRepeat: false };
    }

    return { shouldCount: true, reason: null, isRepeat: false };
  }

  if (contentType === 'post') {
    if (duration < 2) {
      return { shouldCount: false, reason: 'threshold-not-met', isRepeat: false };
    }

    return { shouldCount: true, reason: null, isRepeat: false };
  }

  return { shouldCount: false, reason: 'unsupported-content-type', isRepeat: false };
};
