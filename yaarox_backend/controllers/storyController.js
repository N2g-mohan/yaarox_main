import mongoose from 'mongoose';
import Story from '../models/Story.js';
import User from '../models/User.js';
import { mediaConfig } from '../config/media.js';
import { mediaStorage } from '../services/mediaStorage.js';
import { isCloudinaryConfigured } from '../services/cloudinaryService.js';
import { createNotification } from '../services/notificationService.js';

const normalizeStory = (story) => {
  const value = story?.toObject ? story.toObject() : { ...story };
  if (value.userId?.profilePicture && value.userId.profilePicture.startsWith('/')) {
    value.userId.profilePicture = value.userId.profilePicture.replace(/\\/g, '/');
  }
  if (Array.isArray(value.replies)) {
    value.replies = value.replies.filter(
      (reply) => reply.isAuthorDeactivated !== true && reply.userId != null,
    );
    value.replies.forEach((reply) => {
      delete reply.isAuthorDeactivated;
    });
  }
  delete value.isAuthorDeactivated;
  delete value.deactivatedLikes;
  delete value.deactivatedDislikes;
  return value;
};

const isVideo = (file) => file?.mimetype?.startsWith('video/') === true;

const parseExpiryHours = (value) => {
  const hours = Number(value ?? 24);
  if (!Number.isInteger(hours) || hours < 1 || hours > 168) return null;
  return hours;
};

export const createStory = async (req, res) => {
  try {
    const userId = req.user?.id;
    const file = req.file;
    if (!userId) return res.status(401).json({ error: 'Authentication required' });
    if (!file) return res.status(400).json({ error: 'Story photo or video is required' });
    if (!file.buffer) return res.status(400).json({ error: 'Invalid story media' });
    const expiresInHours = parseExpiryHours(req.body?.expiresInHours);
    if (expiresInHours == null) {
      return res.status(400).json({ error: 'Expiry must be a whole number between 1 and 168 hours' });
    }
    if (mediaConfig.storageProvider !== 'cloudinary' || !isCloudinaryConfigured) {
      return res.status(503).json({
        error: 'Story storage is not configured. Set MEDIA_STORAGE_PROVIDER=cloudinary and Cloudinary credentials.',
      });
    }

    const mediaType = isVideo(file) ? 'video' : 'image';
    if (mediaType === 'image' && file.size > mediaConfig.imageMaxSizeMb * 1024 * 1024) {
      return res.status(413).json({ error: `Image exceeds ${mediaConfig.imageMaxSizeMb}MB` });
    }

    const stored = await mediaStorage.upload(null, {
      storageKey: `stories/${userId}/${Date.now()}`,
      resourceType: mediaType,
      folder: 'yaarox/stories',
      file,
    });

    const story = await Story.create({
      userId,
      mediaUrl: stored.url,
      mediaType,
      storageProvider: stored.provider,
      storageKey: stored.storageKey,
      publicId: stored.publicId || '',
      thumbnailUrl: stored.thumbnailUrl || null,
      expiresInHours,
      expiresAt: new Date(Date.now() + expiresInHours * 60 * 60 * 1000),
    });

    const populated = await story.populate('userId', 'username fullName profilePicture');
    return res.status(201).json({ success: true, story: normalizeStory(populated) });
  } catch (error) {
    console.error('Create story error:', error.message);
    return res.status(500).json({ error: 'Unable to upload story' });
  }
};

export const getStories = async (req, res) => {
  try {
    const userId = req.user?.id;
    if (!userId) return res.status(401).json({ error: 'Authentication required' });

    const user = await User.findById(userId).select('followingList');
    const visibleUserIds = [userId, ...(user?.followingList || [])];
    const stories = await Story.find({
      userId: { $in: visibleUserIds },
      expiresAt: { $gt: new Date() },
      isAuthorDeactivated: { $ne: true },
    })
      .populate('userId', 'username fullName profilePicture')
      .populate('replies.userId', 'username fullName profilePicture')
      .sort({ createdAt: 1 });

    const normalizedStories = stories.map((story) => {
      const value = normalizeStory(story);
      value.isLiked = story.likedBy.some((id) => id.toString() === userId);
      value.isDisliked = story.dislikedBy.some((id) => id.toString() === userId);
      return value;
    });
    return res.status(200).json({ success: true, stories: normalizedStories });
  } catch (error) {
    console.error('Get stories error:', error.message);
    return res.status(500).json({ error: 'Unable to load stories' });
  }
};

export const addStoryReply = async (req, res) => {
  try {
    const userId = req.user?.id;
    const storyId = req.params.storyId;
    const text = req.body?.text?.toString().trim();
    if (!mongoose.isValidObjectId(storyId)) {
      return res.status(400).json({ error: 'Invalid story id' });
    }
    if (!text || text.length > 500) {
      return res.status(400).json({ error: 'Reply must be between 1 and 500 characters' });
    }

    const story = await Story.findOne({
      _id: storyId,
      expiresAt: { $gt: new Date() },
      isAuthorDeactivated: { $ne: true },
    });
    if (!story) return res.status(404).json({ error: 'Story not found or expired' });

    story.replies.push({ userId, text });
    await story.save();
    const reply = story.replies[story.replies.length - 1];
    await createNotification({
      userId: story.userId,
      fromUserId: userId,
      type: 'STORY_REPLY',
      storyId: story._id,
      message: 'Someone replied to your story.',
      idempotencyKey: `story-reply:${reply._id}`,
    });
    await reply.populate('userId', 'username fullName profilePicture');
    return res.status(201).json({ success: true, reply });
  } catch (error) {
    console.error('Add story reply error:', error.message);
    return res.status(500).json({ error: 'Unable to send story reply' });
  }
};

export const reactToStory = async (req, res) => {
  try {
    const userId = req.user?.id;
    const storyId = req.params.storyId;
    const action = req.body?.action?.toString();
    if (!mongoose.isValidObjectId(storyId)) {
      return res.status(400).json({ error: 'Invalid story id' });
    }
    if (!['like', 'dislike'].includes(action)) {
      return res.status(400).json({ error: 'Action must be like or dislike' });
    }

    const story = await Story.findOne({
      _id: storyId,
      expiresAt: { $gt: new Date() },
      isAuthorDeactivated: { $ne: true },
    });
    if (!story) return res.status(404).json({ error: 'Story not found or expired' });

    const liked = story.likedBy.some((id) => id.toString() === userId);
    const disliked = story.dislikedBy.some((id) => id.toString() === userId);
    if (action === 'like') {
      if (liked) {
        story.likedBy.pull(userId);
        story.likes = Math.max(0, story.likes - 1);
      } else {
        story.likedBy.addToSet(userId);
        story.likes += 1;
        if (disliked) {
          story.dislikedBy.pull(userId);
          story.dislikes = Math.max(0, story.dislikes - 1);
        }
      }
    } else if (disliked) {
      story.dislikedBy.pull(userId);
      story.dislikes = Math.max(0, story.dislikes - 1);
    } else {
      story.dislikedBy.addToSet(userId);
      story.dislikes += 1;
      if (liked) {
        story.likedBy.pull(userId);
        story.likes = Math.max(0, story.likes - 1);
      }
    }
    await story.save();
    if (action === 'like' && !liked) {
      await createNotification({
        userId: story.userId,
        fromUserId: userId,
        type: 'STORY_REACTION',
        storyId: story._id,
        message: 'Someone reacted to your story.',
        idempotencyKey: `story-reaction:${story._id}:${userId}:${story.updatedAt?.getTime?.() || Date.now()}`,
      });
    }
    return res.status(200).json({
      success: true,
      likes: story.likes,
      dislikes: story.dislikes,
      isLiked: story.likedBy.some((id) => id.toString() === userId),
      isDisliked: story.dislikedBy.some((id) => id.toString() === userId),
    });
  } catch (error) {
    console.error('React to story error:', error.message);
    return res.status(500).json({ error: 'Unable to update story reaction' });
  }
};

export const shareStory = async (req, res) => {
  try {
    const storyId = req.params.storyId;
    if (!mongoose.isValidObjectId(storyId)) {
      return res.status(400).json({ error: 'Invalid story id' });
    }
    const story = await Story.findOneAndUpdate(
      {
        _id: storyId,
        expiresAt: { $gt: new Date() },
        isAuthorDeactivated: { $ne: true },
      },
      { $inc: { shares: 1 } },
      { new: true },
    );
    if (!story) return res.status(404).json({ error: 'Story not found or expired' });
    return res.status(200).json({ success: true, shares: story.shares });
  } catch (error) {
    console.error('Share story error:', error.message);
    return res.status(500).json({ error: 'Unable to share story' });
  }
};

export const deleteStory = async (req, res) => {
  try {
    const userId = req.user?.id;
    const storyId = req.params.storyId;
    if (!mongoose.isValidObjectId(storyId)) {
      return res.status(400).json({ error: 'Invalid story id' });
    }

    const story = await Story.findOne({
      _id: storyId,
      userId,
      isAuthorDeactivated: { $ne: true },
    });
    if (!story) return res.status(404).json({ error: 'Story not found' });

    await Story.deleteOne({ _id: storyId });
    await mediaStorage.delete({
      provider: story.storageProvider,
      storageKey: story.publicId || story.storageKey,
      resourceType: story.mediaType,
    });

    return res.status(200).json({ success: true });
  } catch (error) {
    console.error('Delete story error:', error.message);
    return res.status(500).json({ error: 'Unable to delete story' });
  }
};

export const cleanupExpiredStories = async () => {
  const expiredStories = await Story.find({ expiresAt: { $lte: new Date() } }).select(
    'storageProvider storageKey publicId mediaType',
  );

  for (const story of expiredStories) {
    await mediaStorage.delete({
      provider: story.storageProvider,
      storageKey: story.publicId || story.storageKey,
      resourceType: story.mediaType,
    });
  }

  if (expiredStories.length > 0) {
    await Story.deleteMany({
      _id: { $in: expiredStories.map((story) => story._id) },
    });
  }
};
