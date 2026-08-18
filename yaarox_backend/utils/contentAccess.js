export const normalizeVisibility = (initialValue) => {
  const normalized = String(initialValue ?? '').trim().toLowerCase();
  if (!normalized) return 'public';
  if (normalized.includes('private')) return 'private';
  if (
    normalized.includes('follower') ||
    normalized.includes('follow') ||
    normalized.includes('friend') ||
    normalized.includes('close')
  ) {
    return 'followers';
  }
  return 'public';
};

export const canUserViewContent = ({ visibility, audience, ownerId, viewerId, viewerFollowingIds = [] }) => {
  const effectiveVisibility = normalizeVisibility(visibility ?? audience);
  const ownerIdString = ownerId?.toString?.() || ownerId;
  const viewerIdString = viewerId?.toString?.() || viewerId;

  if (effectiveVisibility === 'public') {
    return true;
  }

  if (viewerIdString && ownerIdString && viewerIdString === ownerIdString) {
    return true;
  }

  if (effectiveVisibility === 'private') {
    return false;
  }

  if (!viewerIdString) {
    return false;
  }

  return (viewerFollowingIds || []).some((id) => id?.toString?.() === ownerIdString);
};
