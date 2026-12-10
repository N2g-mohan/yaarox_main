import mongoose from 'mongoose';
import fs from 'fs/promises';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import User from '../models/User.js';
import { uploadsDir } from './multer.js';
import { canUserViewContent } from '../utils/contentAccess.js';
import { resolveSafeLocalMediaPath } from '../utils/mediaAccess.js';
import { canViewProfileCategory } from '../utils/profileAccess.js';

const findMediaOwner = async (mediaUrl) => {
  if (mongoose.connection.readyState !== 1) {
    throw new Error('Media authorization unavailable');
  }

  const [post, reel] = await Promise.all([
    Post.findOne({ 'media.url': mediaUrl }).select('visibility userId'),
    Reel.findOne({ $or: [{ videoUrl: mediaUrl }, { thumbnailUrl: mediaUrl }] }).select('visibility userId'),
  ]);
  return post ? { record: post, category: 'posts' } :
    reel ? { record: reel, category: 'reels' } : null;
};

export const serveLocalMedia = async (req, res) => {
  const mediaUrl = `/uploads${req.path}`;
  const mediaPath = await resolveSafeLocalMediaPath(mediaUrl, uploadsDir);
  if (!mediaPath) return res.status(404).json({ error: 'Media not found' });

  try {
    await fs.access(mediaPath);
    const mediaOwner = await findMediaOwner(mediaUrl);
    if (mediaOwner) {
      const { record, category } = mediaOwner;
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
      }) && canViewProfileCategory(owner, viewerId, category);

      if (!allowed) return res.status(403).json({ error: 'You are not allowed to access this media' });
    }

    return res.sendFile(mediaPath);
  } catch (error) {
    console.error('Local media delivery unavailable:', error.message);
    return res.status(503).json({ error: 'Media temporarily unavailable' });
  }
};