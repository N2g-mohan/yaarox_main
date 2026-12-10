import User from '../models/User.js';

export const PROFILE_ACCESS_CATEGORIES = [
  'posts',
  'reels',
  'savedPosts',
  'savedReels',
  'tagged',
  'followers',
  'following',
];

const normalizeId = (value) => String(value?._id ?? value ?? '');

export const canViewProfileCategory = (owner, viewerId, category) => {
  if (!owner) return false;
  const ownerId = normalizeId(owner?._id ?? owner?.id ?? owner);
  const normalizedViewerId = normalizeId(viewerId);
  if (!ownerId) return false;
  if (ownerId === normalizedViewerId) return true;

  const permissions = (owner?.followerPermissions ?? []).find(
    (entry) => normalizeId(entry.userId) === normalizedViewerId,
  )?.permissions ?? [];
  const isFollower = Array.isArray(owner.followersList)
    ? owner.followersList.some((id) => normalizeId(id) === normalizedViewerId)
    : permissions.length > 0;

  if (category === 'savedPosts' || category === 'savedReels') {
    return isFollower && permissions.includes(category);
  }
  if (owner?.isPrivate !== true) return true;

  return isFollower && permissions.includes(category);
};

export const getProfileCategoryAccess = (owner, viewerId) => ({
  canViewPosts: canViewProfileCategory(owner, viewerId, 'posts'),
  canViewReels: canViewProfileCategory(owner, viewerId, 'reels'),
  canViewSavedPosts: canViewProfileCategory(owner, viewerId, 'savedPosts'),
  canViewSavedReels: canViewProfileCategory(owner, viewerId, 'savedReels'),
  canViewTagged: canViewProfileCategory(owner, viewerId, 'tagged'),
  canViewFollowers: canViewProfileCategory(owner, viewerId, 'followers'),
  canViewFollowing: canViewProfileCategory(owner, viewerId, 'following'),
});

export const canViewProfileContent = async (ownerId, viewerId, category) => {
  const ownerIdString = normalizeId(ownerId);
  if (ownerIdString && ownerIdString === normalizeId(viewerId)) return true;
  const owner = await User.findById(ownerIdString)
    .select('isPrivate followerPermissions');
  return canViewProfileCategory(owner, viewerId, category);
};
