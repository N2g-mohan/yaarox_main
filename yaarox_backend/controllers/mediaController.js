import mongoose from 'mongoose';
import fs from 'fs/promises';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import User from '../models/User.js';
import { uploadsDir } from '../middlewares/multer.js';
import { canUserViewContent } from '../utils/contentAccess.js';
import { resolveSafeLocalMediaPath } from '../utils/mediaAccess.js';
import { canViewProfileCategory } from '../utils/profileAccess.js';

const getMediaRecord = async (contentType, contentId) => {
  if (contentType === 'post') return Post.findById(contentId);
  if (contentType === 'reel') return Reel.findById(contentId);
  return null;
};

const getAssetUrl = (record, contentType, asset) => {
  if (contentType === 'reel') {
    if (asset === 'video') return record.videoUrl;
    if (asset === 'thumbnail') return record.thumbnailUrl;
    return null;
  }

  const match = /^image-(\d+)$/.exec(asset);
  const index = match ? Number(match[1]) : -1;
  return index >= 0 ? record.media?.[index]?.url : null;
};

export const serveProtectedMedia = async (req, res) => {
  try {
    const { contentType, contentId, asset } = req.params;
    if (!['post', 'reel'].includes(contentType) || !mongoose.Types.ObjectId.isValid(contentId)) {
      return res.status(404).json({ error: 'Media not found' });
    }

    const record = await getMediaRecord(contentType, contentId);
    if (!record) return res.status(404).json({ error: 'Media not found' });

    const viewerId = req.user?.id || req.user?._id;
    const [viewer, owner] = await Promise.all([
      viewerId ? User.findById(viewerId).select('followingList') : null,
      User.findById(record.userId).select('isPrivate followerPermissions'),
    ]);
    const allowed = canUserViewContent({
      visibility: record.visibility,
      ownerId: record.userId,
      viewerId,
      viewerFollowingIds: (viewer?.followingList || []).map((id) => id.toString()),
    }) && canViewProfileCategory(
      owner,
      viewerId,
      contentType === 'post' ? 'posts' : 'reels',
    );

    if (!allowed) return res.status(403).json({ error: 'You are not allowed to access this media' });

    const mediaUrl = getAssetUrl(record, contentType, asset);
    const mediaPath = await resolveSafeLocalMediaPath(mediaUrl, uploadsDir);
    if (!mediaPath) return res.status(404).json({ error: 'Media not found' });
    await fs.access(mediaPath);

    return res.sendFile(mediaPath);
  } catch (error) {
    console.error('Protected media error:', error.message);
    return res.status(404).json({ error: 'Media not found' });
  }
};