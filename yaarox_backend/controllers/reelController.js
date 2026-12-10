import mongoose from 'mongoose';
import Reel from '../models/Reel.js';
import User from '../models/User.js';
import ShareEvent from '../models/ShareEvent.js';
import { sendError, sendSuccess } from '../utils/response.js';
import { findUserById as findMemoryUserById } from '../utils/memoryDB.js';
import { buildReelPayloadData } from '../utils/reelPayload.js';
import { buildUserContentCountUpdate } from '../utils/userContentCounts.js';
import { applySaveCountDelta, applyShareCountDelta, applyCommentCountDelta } from '../utils/contentCounters.js';
import { normalizeVisibility, canUserViewContent } from '../utils/contentAccess.js';
import { createNotification } from '../services/notificationService.js';
import fs from 'fs/promises';

import ReelViewAnalytics from '../models/ReelViewAnalytics.js';
import DailyAnalytics from '../models/DailyAnalytics.js';
import { evaluateViewEligibility, getCooldownMs, getViewerIdentity } from '../utils/viewCounting.js';
import { mediaStorage } from '../services/mediaStorage.js';
import { feedConfig } from '../config/feed.js';
import { INTEREST_CATEGORIES } from '../utils/interestCategories.js';
import {
  buildFeedCursorFilter,
  buildFeedPage,
  buildFeedVisibilityFilter,
  decodeFeedCursor,
  feedSort,
  InvalidFeedCursorError,
  isFeedQueryTimeout,
  parseFeedLimit,
} from '../utils/feedPagination.js';
import { buildProtectedMediaUrl, isLocalMediaUrl } from '../utils/mediaAccess.js';
import {
  canViewProfileCategory,
  canViewProfileContent,
} from '../utils/profileAccess.js';

let memoryReels = [];
let memoryCounter = 1;

const isMongoAvailable = () => mongoose.connection.readyState === 1;

const createMemoryReel = (payload) => {
  // Try to attach cached user info when running in memory-only mode
  const attachedUser = payload.userId ? findMemoryUserById(payload.userId) : null;
  const reel = {
    _id: String(memoryCounter++),
    ...payload,
    userId: attachedUser
      ? { _id: String(attachedUser.id || attachedUser._id || payload.userId), username: attachedUser.username, profilePicture: attachedUser.profilePicture }
      : payload.userId,
    likes: 0,
    likedBy: [],
    comments: [],
    shares: 0,
    saves: 0,
    views: 0,
    viewHistory: [],
    reportCount: 0,
    createdAt: new Date(),
    updatedAt: new Date(),
  };
  memoryReels = [reel, ...memoryReels];
  return reel;
};

const listMemoryReels = () => memoryReels.slice().sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

const getMemoryReelById = (id) => memoryReels.find((reel) => reel._id.toString() === id.toString());

const updateMemoryReel = (reel) => {
  memoryReels = memoryReels.map((item) => (item._id.toString() === reel._id.toString() ? { ...item, ...reel, updatedAt: new Date() } : item));
  return memoryReels.find((item) => item._id.toString() === reel._id.toString());
};

const deleteMemoryReel = (id) => {
  memoryReels = memoryReels.filter((reel) => reel._id.toString() !== id.toString());
  return true;
};

const saveReelRecord = async (payload) => {
  if (!isMongoAvailable()) {
    return createMemoryReel(payload);
  }

  return Reel.create(payload);
};

const findReelRecords = async (filter = {}, options = {}) => {
  if (!isMongoAvailable()) {
    return listMemoryReels().filter((reel) => {
      if (!filter || Object.keys(filter).length === 0) return true;
      return Object.entries(filter).every(([key, initialValue]) => {
        if (key === 'userId') {
          return reel.userId?.toString() === initialValue.toString();
        }
        return reel[key] === initialValue;
      });
    });
  }

  const query = Reel.find(filter)
    .sort(feedSort)
    .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
    .populate('likedBy', 'username')
    .populate('comments.userId', 'username profilePicture');

  if (options.limit) query.limit(options.limit);
  if (options.maxTimeMS) query.maxTimeMS(options.maxTimeMS);
  return query;
};

const findReelRecordById = async (id) => {
  if (!isMongoAvailable()) {
    return getMemoryReelById(id);
  }

  return Reel.findById(id)
    .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
    .populate('likedBy', 'username')
    .populate('comments.userId', 'username profilePicture');
};

const replaceReelRecord = async (reel) => {
  if (!isMongoAvailable()) {
    return updateMemoryReel(reel);
  }

  return reel.save();
};

const removeReelRecord = async (id) => {
  if (!isMongoAvailable()) {
    return deleteMemoryReel(id);
  }

  return Reel.findByIdAndDelete(id);
};

const normalizeImageUrl = (url) => {
  if (!url) return null;
  if (typeof url === 'string' && url.includes('localhost:5000')) {
    return url.replace('http://localhost:5000', '');
  }
  if (typeof url === 'string' && (url.includes('/uploads/') || url.includes('\\uploads\\'))) {
    return url.replace(/.*uploads[\\/]/, '/uploads/').replace(/\\/g, '/');
  }
  return url;
};

const buildLocalUploadUrl = (filePath) => {
  if (!filePath) return null;
  const normalized = filePath.replace(/\\/g, '/');
  const match = normalized.match(/.*(\/uploads\/.*)$/);
  return match ? match[1] : normalized;
};

const parseFieldinitialValue = (initialValue) => {
  if (initialValue === undefined || initialValue === null) return initialValue;

  if (typeof initialValue === 'string') {
    const trimmed = initialValue.trim();
    if (!trimmed) return '';

    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        return JSON.parse(trimmed);
      } catch {
        return trimmed;
      }
    }

    if (trimmed === 'true') return true;
    if (trimmed === 'false') return false;
    if (!Number.isNaN(Number(trimmed)) && trimmed !== '') {
      return Number(trimmed);
    }

    if (trimmed.includes(',')) {
      return trimmed.split(',').map((item) => item.trim()).filter(Boolean);
    }

    return trimmed;
  }

  return initialValue;
};

const resolveMentionUserIds = async (mentions = []) => {
  const uniqueNames = [...new Set((mentions || [])
    .map((mention) => String(mention || '').trim())
    .filter(Boolean))];

  if (!uniqueNames.length) return [];

  const users = await User.find({ username: { $in: uniqueNames } }).select('_id username');
  return users.map((user) => user._id);
};

const normalizeReel = (reel) => {
  if (!reel) return reel;

  const reelObj = typeof reel.toObject === 'function' ? reel.toObject() : { ...reel };

  if (reelObj.videoUrl) {
    reelObj.videoUrl = normalizeImageUrl(reelObj.videoUrl);
  }

  if (reelObj.thumbnailUrl) {
    reelObj.thumbnailUrl = normalizeImageUrl(reelObj.thumbnailUrl);
    reelObj.thumbnail = reelObj.thumbnailUrl;
  }

  if (normalizeVisibility(reelObj.visibility) !== 'public') {
    if (isLocalMediaUrl(reelObj.videoUrl)) {
      reelObj.videoUrl = buildProtectedMediaUrl('reel', reelObj._id, 'video');
    }
    if (isLocalMediaUrl(reelObj.thumbnailUrl)) {
      reelObj.thumbnailUrl = buildProtectedMediaUrl('reel', reelObj._id, 'thumbnail');
      reelObj.thumbnail = reelObj.thumbnailUrl;
    }
  }

  if (reelObj.userId && reelObj.userId.profilePicture) {
    reelObj.userId.profilePicture = normalizeImageUrl(reelObj.userId.profilePicture);
  }

  if (Array.isArray(reelObj.comments)) {
    reelObj.comments = reelObj.comments.filter(
      (comment) =>
        comment.isAuthorDeactivated !== true && comment.userId != null,
    );
    reelObj.comments.forEach((comment) => {
      delete comment.isAuthorDeactivated;
    });
    reelObj.commentsCount = reelObj.comments.length;
  }
  delete reelObj.isAuthorDeactivated;
  delete reelObj.deactivatedLikes;

  if (!reelObj.description && reelObj.caption) {
    reelObj.description = reelObj.caption;
  }

  return reelObj;
};

const buildReelPayload = async (req, status = 'published') => {
  const userId = req.user?.id;
  const body = req.body || {};

  const selectedAudio = parseFieldinitialValue(body.selectedAudio ?? body.audioName ?? '');
  const textLayers = parseFieldinitialValue(body.textLayers ?? []);
  const stickerLayers = parseFieldinitialValue(body.stickerLayers ?? []);
  const selectedFilter = parseFieldinitialValue(body.selectedFilter ?? '');
  const coverFrame = parseFieldinitialValue(body.coverFrame ?? null);
  const originalAudioVolume = parseFieldinitialValue(body.originalAudioVolume ?? 1);
  const musicVolume = parseFieldinitialValue(body.musicVolume ?? 0.8);
  const speed = parseFieldinitialValue(body.speed ?? 1);
  const fadeIn = parseFieldinitialValue(body.fadeIn ?? false);
  const fadeOut = parseFieldinitialValue(body.fadeOut ?? false);

  const scheduledAt = body.scheduledAt ? new Date(body.scheduledAt) : null;
  const editMetadata = parseFieldinitialValue(body.editMetadata ?? {});
  const visibility = normalizeVisibility(body.visibility ?? body.privacy);

  // Get video file from multer
  const videoFile = req.files?.video?.[0] || req.file || null;
  const thumbnailFile = req.files?.thumbnail?.[0] || null;

  if (!videoFile) {
    throw new Error('Video file is required for reel upload');
  }

  if (!videoFile.buffer) {
    throw new Error('Invalid video file: missing upload data');
  }

  let videoUrl = null;
  let thumbnailUrl = null;

  const storedVideo = await mediaStorage.upload(null, {
    storageKey: `reels/${userId}/${Date.now()}-video`,
    resourceType: 'video',
    folder: 'yaarox/reels',
    publicMedia: visibility === 'public' && status === 'published',
    file: videoFile,
  });
  videoUrl = storedVideo.url;
  thumbnailUrl = storedVideo.thumbnailUrl || thumbnailUrl;

  if (thumbnailFile && thumbnailFile.buffer) {
    const storedThumbnail = await mediaStorage.upload(null, {
      storageKey: `reels/${userId}/${Date.now()}-thumbnail`,
      resourceType: 'image',
      folder: 'yaarox/reels',
      publicMedia: visibility === 'public' && status === 'published',
      file: thumbnailFile,
    });
    thumbnailUrl = storedThumbnail.url || thumbnailUrl;
  }

  const normalizedPayload = buildReelPayloadData({
    userId,
    body,
    status,
    videoUrl,
    thumbnailUrl,
  });

  return {
    ...normalizedPayload,
    visibility: normalizeVisibility(body.visibility ?? body.privacy ?? normalizedPayload.visibility ?? normalizedPayload.audience),
    allowComments: body.allowComments !== undefined ? Boolean(parseFieldinitialValue(body.allowComments)) : true,
    allowLikes: body.allowLikes !== undefined ? Boolean(parseFieldinitialValue(body.allowLikes)) : true,
    allowShare: body.allowShare !== undefined ? Boolean(parseFieldinitialValue(body.allowShare)) : true,
    selectedAudio: String(selectedAudio || ''),
    textLayers: Array.isArray(textLayers) ? textLayers : (textLayers ? [textLayers] : []),
    stickerLayers: Array.isArray(stickerLayers) ? stickerLayers : (stickerLayers ? [stickerLayers] : []),
    selectedFilter: String(selectedFilter || ''),
    coverFrame,
    originalAudioVolume: Number(originalAudioVolume || 1),
    musicVolume: Number(musicVolume || 0.8),
    speed: Number(speed || 1),
    fadeIn: Boolean(fadeIn),
    fadeOut: Boolean(fadeOut),
    scheduledAt: scheduledAt && !Number.isNaN(scheduledAt.getTime()) ? scheduledAt : null,
    editMetadata: editMetadata && typeof editMetadata === 'object' ? editMetadata : {},
  };
};

const populateReel = async (reel) => {
  if (!reel) return reel;
  if (!isMongoAvailable()) {
    return reel;
  }

  return Reel.findById(reel._id)
    .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
    .populate('likedBy', 'username')
    .populate('comments.userId', 'username profilePicture');
};


export const createReel = async (req, res) => {
  try {
    const payload = await buildReelPayload(req, 'published');
    const mentionUserIds = await resolveMentionUserIds(payload.mentions || []);
    const reelPayload = { ...payload, mentions: mentionUserIds };
    const reel = await saveReelRecord(reelPayload);
    if (payload.userId) {
      await User.findByIdAndUpdate(payload.userId, buildUserContentCountUpdate({ postsDelta: 0, reelsDelta: 1 }), { new: true });
    }
    for (const mentionedUserId of mentionUserIds) {
      await createNotification({
        userId: mentionedUserId,
        fromUserId: payload.userId,
        type: 'POST_MENTION',
        reelId: reel._id,
        message: 'You were mentioned in a reel.',
        idempotencyKey: `reel-mention:${reel._id}:${mentionedUserId}`,
      });
    }
    const populatedReel = await populateReel(reel);
    const normalizedReel = normalizeReel(populatedReel.toObject ? populatedReel.toObject() : populatedReel);

    return sendSuccess(res, 'Reel uploaded successfully.', normalizedReel, 201, { reel: normalizedReel });
  } catch (error) {
    console.error('Create reel error:', error.message);
    
    // Handle specific error messages
    if (error.message?.includes('Video file is required')) {
      return sendError(res, 'Video file is required for reel upload', 400);
    }
    if (error.message?.includes('Cloudinary')) {
      return sendError(res, 'Failed to upload video. Please try again.', 500);
    }
    
    return sendError(res, error.message || 'Error creating reel', 400);
  }
};

export const uploadReel = async (req, res) => {
  return createReel(req, res);
};

export const createDraftReel = async (req, res) => {
  try {
    const payload = await buildReelPayload(req, 'draft');
    const mentionUserIds = await resolveMentionUserIds(payload.mentions || []);
    const reelPayload = { ...payload, mentions: mentionUserIds };
    const reel = await saveReelRecord(reelPayload);
    const populatedReel = await populateReel(reel);
    const normalizedReel = normalizeReel(populatedReel.toObject ? populatedReel.toObject() : populatedReel);

    return sendSuccess(res, 'Reel draft saved successfully.', normalizedReel, 201, { reel: normalizedReel });
  } catch (error) {
    console.error('Create draft reel error:', error.message);
    
    // Handle specific error messages
    if (error.message?.includes('Video file is required')) {
      return sendError(res, 'Video file is required for draft reel', 400);
    }
    if (error.message?.includes('Cloudinary')) {
      return sendError(res, 'Failed to upload video. Please try again.', 500);
    }
    
    return sendError(res, error.message || 'Error saving draft', 400);
  }
};

export const publishReel = async (req, res) => {
  try {
    const payload = await buildReelPayload(req, 'published');
    const mentionUserIds = await resolveMentionUserIds(payload.mentions || []);
    const reelPayload = { ...payload, mentions: mentionUserIds };
    const reel = await saveReelRecord(reelPayload);
    if (payload.userId) {
      await User.findByIdAndUpdate(payload.userId, buildUserContentCountUpdate({ postsDelta: 0, reelsDelta: 1 }), { new: true });
    }
    for (const mentionedUserId of mentionUserIds) {
      await createNotification({
        userId: mentionedUserId,
        fromUserId: payload.userId,
        type: 'POST_MENTION',
        reelId: reel._id,
        message: 'You were mentioned in a reel.',
        idempotencyKey: `reel-mention:${reel._id}:${mentionedUserId}`,
      });
    }
    const populatedReel = await populateReel(reel);
    const normalizedReel = normalizeReel(populatedReel.toObject ? populatedReel.toObject() : populatedReel);

    return sendSuccess(res, 'Reel published successfully.', normalizedReel, 201, { reel: normalizedReel });
  } catch (error) {
    console.error('Publish reel error:', error.message);
    
    // Handle specific error messages
    if (error.message?.includes('Video file is required')) {
      return sendError(res, 'Video file is required for reel publish', 400);
    }
    if (error.message?.includes('Cloudinary')) {
      return sendError(res, 'Failed to upload video. Please try again.', 500);
    }
    
    return sendError(res, error.message || 'Error publishing reel', 400);
  }
};

export const getAllReels = async (req, res) => {
  try {
    const limit = parseFeedLimit(req.query.limit);
    const cursor = req.query.cursor ? decodeFeedCursor(req.query.cursor) : null;
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());
    const visibilityFilter = buildFeedVisibilityFilter({ viewerId, followingIds: viewerFollowingIds });
    const requestedInterests = String(req.query.interests || '')
      .split(',')
      .map((item) => item.trim())
      .filter((item) => INTEREST_CATEGORIES.some(
        (category) => category.toLowerCase() === item.toLowerCase(),
      ));
    const categoryRegexes = requestedInterests.map((category) => (
      new RegExp(`^${category.replace(/[.*+?^${}()|[\\]\\]/g, '\\$&')}$`, 'i')
    ));
    const categoryFilter = categoryRegexes.length
      ? { category: { $in: categoryRegexes } }
      : null;
    const baseFilter = categoryFilter
      ? { $and: [visibilityFilter, categoryFilter] }
      : visibilityFilter;
    const queryFilter = cursor
      ? { $and: [baseFilter, buildFeedCursorFilter(cursor)] }
      : baseFilter;

    let reels = await findReelRecords(queryFilter, {
      limit: limit + 1,
      maxTimeMS: feedConfig.queryTimeoutMs,
    });
    if (!reels.length && requestedInterests.length && !cursor) {
      reels = await findReelRecords(visibilityFilter, {
        limit: limit + 1,
        maxTimeMS: feedConfig.queryTimeoutMs,
      });
    }
    const visibleReels = (Array.isArray(reels) ? reels : [])
      .filter((reel) => {
        const ownerId = reel.userId?._id || reel.userId;
        return canUserViewContent({
          visibility: reel.visibility,
          ownerId,
          viewerId,
          viewerFollowingIds,
        }) && canViewProfileCategory(reel.userId, viewerId, 'reels');
      });
    const page = buildFeedPage(visibleReels, limit);
    const normalizedReels = page.items.map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'Reels fetched successfully.', normalizedReels, 200, {
      reels: normalizedReels,
      nextCursor: page.nextCursor,
      hasMore: page.hasMore,
    });
  } catch (error) {
    if (error instanceof InvalidFeedCursorError || error.statusCode === 400) {
      return sendError(res, error.message, 400);
    }
    if (isFeedQueryTimeout(error)) {
      return sendError(res, 'Feed query timed out', 503);
    }
    console.error('Get reels error:', error.message);
    return sendError(res, 'Error fetching reels', 500);
  }
};

export const getUserReels = async (req, res) => {
  try {
    const rawUserId = req.user._id || req.user.id;
    const userObjectId = mongoose.Types.ObjectId.isValid(rawUserId)
      ? new mongoose.Types.ObjectId(rawUserId)
      : null;
    const userStringId = rawUserId?.toString();

    const query = userObjectId
      ? { $or: [{ userId: userObjectId }, { userId: userStringId }] }
      : { userId: userStringId };

    const reels = await Reel.find(query)
      .populate('userId', 'username email profilePicture bio isVerified verificationStatus verificationType isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedReels = reels.map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'User reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Get user reels error:', error.message);
    return sendError(res, 'Error fetching reels', 500);
  }
};

export const getUserReelsById = async (req, res) => {
  try {
    const { userId } = req.params;
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());

    const userObjectId = mongoose.Types.ObjectId.isValid(userId)
      ? new mongoose.Types.ObjectId(userId)
      : null;
    const userStringId = userId?.toString();

    const query = userObjectId
      ? { $or: [{ userId: userObjectId }, { userId: userStringId }] }
      : { userId: userStringId };

    const reels = await Reel.find(query)
      .populate('userId', 'username email profilePicture bio isVerified verificationStatus verificationType isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedReels = reels
      .filter((reel) => {
        const ownerId = reel.userId?._id || reel.userId;
        return canUserViewContent({
          visibility: reel.visibility,
          ownerId,
          viewerId,
          viewerFollowingIds,
        }) && canViewProfileCategory(reel.userId, viewerId, 'reels');
      })
      .map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'User reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Get user reels by ID error:', error.message);
    return sendError(res, 'Error fetching user reels', 500);
  }
};

export const getReel = async (req, res) => {
  try {
    const { reelId } = req.params;
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());

    const reel = await findReelRecordById(reelId);

    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    const ownerId = reel.userId?._id || reel.userId;
    const canView = canUserViewContent({
      visibility: reel.visibility,
      ownerId,
      viewerId,
      viewerFollowingIds,
    }) && canViewProfileCategory(reel.userId, viewerId, 'reels');

    if (!canView) {
      return sendError(res, 'You are not allowed to view this reel', 403);
    }

    const normalizedReel = normalizeReel(reel.toObject ? reel.toObject() : reel);

    return sendSuccess(res, 'Reel fetched successfully.', normalizedReel, 200, { reel: normalizedReel });
  } catch (error) {
    console.error('Get reel error:', error.message);
    return sendError(res, 'Error fetching reel', 500);
  }
};

export const updateReel = async (req, res) => {
  try {
    const userId = req.user.id;
    const { reelId } = req.params;
    const body = req.body || {};

    const reel = await Reel.findById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    if (reel.userId.toString() !== userId) {
      return sendError(res, 'Unauthorized to update this reel', 403);
    }

    if (body.caption !== undefined) reel.caption = parseFieldinitialValue(body.caption);
    if (body.description !== undefined) reel.description = parseFieldinitialValue(body.description);
    if (body.location !== undefined) reel.location = parseFieldinitialValue(body.location);
    if (body.hashtags !== undefined) reel.hashtags = parseFieldinitialValue(body.hashtags);
    if (body.mentions !== undefined) reel.mentions = parseFieldinitialValue(body.mentions);
    if (body.selectedAudio !== undefined) reel.selectedAudio = parseFieldinitialValue(body.selectedAudio);
    if (body.textLayers !== undefined) reel.textLayers = parseFieldinitialValue(body.textLayers);
    if (body.stickerLayers !== undefined) reel.stickerLayers = parseFieldinitialValue(body.stickerLayers);
    if (body.selectedFilter !== undefined) reel.selectedFilter = parseFieldinitialValue(body.selectedFilter);
    if (body.coverFrame !== undefined) reel.coverFrame = parseFieldinitialValue(body.coverFrame);
    if (body.audience !== undefined) reel.audience = parseFieldinitialValue(body.audience);
    if (body.visibility !== undefined) reel.visibility = normalizeVisibility(parseFieldinitialValue(body.visibility));
    if (body.allowComments !== undefined) reel.allowComments = Boolean(parseFieldinitialValue(body.allowComments));
    if (body.allowLikes !== undefined) reel.allowLikes = Boolean(parseFieldinitialValue(body.allowLikes));
    if (body.allowShare !== undefined) reel.allowShare = Boolean(parseFieldinitialValue(body.allowShare));
    if (body.allowRemix !== undefined) reel.allowRemix = Boolean(parseFieldinitialValue(body.allowRemix));
    if (body.status !== undefined) reel.status = parseFieldinitialValue(body.status);

    const videoFile = req.files?.video?.[0];
    const thumbnailFile = req.files?.thumbnail?.[0];
    if (videoFile?.buffer) {
      const storedVideo = await mediaStorage.upload(null, {
        storageKey: `reels/${userId}/${Date.now()}-video`,
        resourceType: 'video',
        folder: 'yaarox/reels',
        file: videoFile,
      });
      reel.videoUrl = storedVideo.url || reel.videoUrl;
    }
    if (thumbnailFile?.buffer) {
        const storedThumbnail = await mediaStorage.upload(null, {
          storageKey: `reels/${userId}/${Date.now()}-thumbnail`,
        resourceType: 'image',
        folder: 'yaarox/reels',
        file: thumbnailFile,
        });
        reel.thumbnailUrl = storedThumbnail.url || reel.thumbnailUrl;
    }

    await replaceReelRecord(reel);

    const populated = await populateReel(reel);
    const normalizedReel = normalizeReel(populated.toObject ? populated.toObject() : populated);

    return sendSuccess(res, 'Reel updated successfully.', normalizedReel, 200, { reel: normalizedReel });
  } catch (error) {
    console.error('Update reel error:', error.message);
    return sendError(res, 'Error updating reel', 500);
  }
};

export const deleteReel = async (req, res) => {
  try {
    const userId = req.user.id;
    const { reelId } = req.params;

    const reel = await Reel.findById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    if (reel.userId.toString() !== userId) {
      return sendError(res, 'Unauthorized to delete this reel', 403);
    }

    await removeReelRecord(reelId);
    await User.findByIdAndUpdate(userId, buildUserContentCountUpdate({ postsDelta: 0, reelsDelta: -1 }), { new: true });

    return sendSuccess(res, 'Reel deleted successfully.', null, 200);
  } catch (error) {
    console.error('Delete reel error:', error.message);
    return sendError(res, 'Error deleting reel', 500);
  }
};

export const likeReel = async (req, res) => {
  try {
    const userId = req.user.id;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    let reel = await Reel.findById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    if (!await canViewProfileContent(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }

    const isLiked = (reel.likedBy || []).some((id) => id.toString() === userId);
    if (isLiked) {
      reel.likedBy = (reel.likedBy || []).filter((id) => id.toString() !== userId);
      reel.likes = Math.max(0, Number(reel.likes || 0) - 1);
    } else {
      reel.likedBy = reel.likedBy || [];
      reel.likedBy.push(userId);
      reel.likes = Number(reel.likes || 0) + 1;
    }

    reel = await reel.save();
    if (!isLiked) {
      await createNotification({
        userId: reel.userId,
        fromUserId: userId,
        type: 'REEL_LIKE',
        reelId: reel._id,
        message: 'Someone liked your reel.',
        idempotencyKey: `reel-like:${reel._id}:${userId}:${reel.updatedAt?.getTime?.() || Date.now()}`,
      });
    }
    const populated = await populateReel(reel);
    const normalizedReel = normalizeReel(populated.toObject());

    return sendSuccess(res, 'Reel liked.', normalizedReel, 200, { reel: normalizedReel });
  } catch (error) {
    console.error('Like reel error:', error.message);
    return sendError(res, 'Error liking reel', 500);
  }
};

export const addComment = async (req, res) => {
  try {
    const userId = req.user.id;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;
    const comment = body.comment || body.text || '';

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    if (!comment) {
      return sendError(res, 'Comment is required', 400);
    }

    let reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    if (!canViewProfileCategory(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }
    if (!reel.allowComments) {
      return sendError(res, 'Comments are disabled for this reel', 403);
    }

    reel.comments = reel.comments || [];
    reel.comments.push({ userId, comment, createdAt: Date.now() });
    const newComment = reel.comments[reel.comments.length - 1];
    reel.commentsCount = applyCommentCountDelta(reel, 1).commentsCount;

    reel = await replaceReelRecord(reel);
    await createNotification({
      userId: reel.userId,
      fromUserId: userId,
      type: 'REEL_COMMENT',
      reelId: reel._id,
      commentId: newComment?._id,
      message: 'Someone commented on your reel.',
      idempotencyKey: `reel-comment:${newComment?._id || `${reel._id}:${userId}:${Date.now()}`}`,
    });
    const populated = await populateReel(reel);
    const normalizedReel = normalizeReel(populated.toObject ? populated.toObject() : populated);

    return sendSuccess(res, 'Comment added successfully.', normalizedReel, 201, { reel: normalizedReel });
  } catch (error) {
    console.error('Add comment error:', error.message);
    return sendError(res, 'Error adding comment', 500);
  }
};

export const shareReel = async (req, res) => {
  try {
    const userId = req.user?.id;
    const body = req.body || {};

    const reelId =
      req.params.reelId || body.reelId;

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    if (!reelId) {
      return sendError(
        res,
        'Reel ID is required',
        400
      );
    }

    const reel =
      await findReelRecordById(reelId);

    if (!reel) {
      return sendError(
        res,
        'Reel not found',
        404
      );
    }
    if (!canViewProfileCategory(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }

    if (!reel.allowShare) {
      return sendError(
        res,
        'Sharing is disabled for this reel',
        403
      );
    }

    // Check duplicate share.
    const existingShare =
      await ShareEvent.findOne({
        userId,
        contentId: reel._id,
        contentType: 'reel',
      }).lean();

    if (existingShare) {
      return sendSuccess(
        res,
        'Reel already shared.',
        {
          reelId,
          alreadyShared: true,
          shareCount: Number(reel.shares || 0),
        },
        200
      );
    }

    // Create per-user share proof.
    await ShareEvent.create({
      userId,
      contentId: reel._id,
      contentType: 'reel',
    });

    // Update aggregate counter.
    reel.shares =
      applyShareCountDelta(
        reel,
        1
      ).shareCount;

    await replaceReelRecord(reel);

    return sendSuccess(
      res,
      'Reel shared successfully.',
      {
        reelId,
        alreadyShared: false,
        shareCount: reel.shares,
      },
      200
    );
  } catch (error) {
    if (error?.code === 11000) {
      return sendSuccess(
        res,
        'Reel already shared.',
        {
          alreadyShared: true,
        },
        200
      );
    }

    console.error(
      'Share reel error:',
      error.message
    );

    return sendError(
      res,
      'Error sharing reel',
      500
    );
  }
};
export const saveReel = async (req, res) => {
  try {
    const userId = req.user.id;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    if (!canViewProfileCategory(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }

    const user = !isMongoAvailable()
      ? findMemoryUserById(userId)
      : await User.findById(userId);

    if (!user) {
      return sendError(res, 'User not found', 404);
    }

    const savedReels = user.savedReels || [];
    const isSaved = savedReels.some((id) => id.toString() === reelId.toString());

    if (isSaved) {
      user.savedReels = savedReels.filter((id) => id.toString() !== reelId.toString());
      reel.saves = applySaveCountDelta(reel, -1).saveCount;
    } else {
      user.savedReels = [...savedReels, reelId];
      reel.saves = applySaveCountDelta(reel, 1).saveCount;
    }

    if (isMongoAvailable()) {
      await Promise.all([user.save(), replaceReelRecord(reel)]);
    } else {
      replaceReelRecord(reel);
    }

    return sendSuccess(
      res,
      isSaved ? 'Reel unsaved successfully.' : 'Reel saved successfully.',
      { reelId, isSaved: !isSaved, saves: reel.saves },
      200,
    );
  } catch (error) {
    console.error('Save reel error:', error.message);
    return sendError(res, 'Error saving reel', 500);
  }
};

export const getSavedReels = async (req, res) => {
  try {
    const userId = req.user.id;
    const user = !isMongoAvailable()
      ? findMemoryUserById(userId)
      : await User.findById(userId).populate({
          path: 'savedReels',
          populate: [
            { path: 'userId', select: 'username email profilePicture bio' },
            { path: 'likedBy', select: 'username' },
            { path: 'comments.userId', select: 'username profilePicture' },
          ],
        });

    if (!user) {
      return sendError(res, 'User not found', 404);
    }

    const savedReels = !isMongoAvailable()
      ? (user.savedReels || []).map((reelId) => findReelRecordById(reelId)).filter(Boolean)
      : user.savedReels || [];

    const normalizedReels = savedReels.map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'Saved reels fetched successfully.', { reels: normalizedReels }, 200);
  } catch (error) {
    console.error('Get saved reels error:', error.message);
    return sendError(res, 'Error fetching saved reels', 500);
  }
};

export const getUserSavedReels = async (req, res) => {
  try {
    const viewerId = req.user?.id;
    const [owner, viewer] = await Promise.all([
      User.findById(req.params.userId).populate({
        path: 'savedReels',
        populate: [
          { path: 'userId', select: 'username email profilePicture bio isPrivate followerPermissions' },
          { path: 'likedBy', select: 'username' },
          { path: 'comments.userId', select: 'username profilePicture' },
        ],
      }),
      viewerId ? User.findById(viewerId).select('followingList') : null,
    ]);
    if (!owner) return sendError(res, 'User not found', 404);
    if (!canViewProfileCategory(owner, viewerId, 'savedReels')) {
      return sendError(res, 'Saved reels are not shared with this account', 403);
    }

    const reels = (owner.savedReels ?? []).filter((reel) => {
      const reelOwnerId = reel.userId?._id || reel.userId;
      return canViewProfileCategory(reel.userId, viewerId, 'reels') &&
        canUserViewContent({
          visibility: reel.visibility,
          ownerId: reelOwnerId,
          viewerId,
          viewerFollowingIds: (viewer?.followingList ?? []).map((id) => id.toString()),
        });
    }).map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'User saved reels fetched successfully.', reels, 200, {
      reels,
    });
  } catch (error) {
    console.error('Get user saved reels error:', error.message);
    return sendError(res, 'Error fetching saved reels', 500);
  }
};

export const recordReelView = async (req, res) => {
  try {
    const userId = req.user?.id || null;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;
    const duration = Number(body.duration || 0);
    const watchPercentage = Number(body.watchPercentage || 0);
    const completed = Boolean(body.completed || false);
    const replay = Boolean(body.replay || false);
    const sessionId = body.sessionId?.toString() || '';
    const source = body.source?.toString() || 'feed';

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    let reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    if (!canViewProfileCategory(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }

    const cooldownMs = getCooldownMs();
    const viewerIdentity = getViewerIdentity({ userId, sessionId });
    const recentView = await ReelViewAnalytics.findOne({
      reelId,
      $or: [
        ...(userId ? [{ userId }] : []),
        ...(sessionId ? [{ sessionId }] : []),
      ],
      createdAt: { $gte: new Date(Date.now() - cooldownMs) },
    }).sort({ createdAt: -1 });
    const eligibility = evaluateViewEligibility({
      contentType: 'reel',
      duration,
      watchPercentage,
      lastViewedAt: recentView?.createdAt,
      cooldownMs,
    });

    if (!eligibility.shouldCount || recentView) {
      const normalizedReel = normalizeReel(reel);
      normalizedReel.analytics = buildContentAnalyticsSummary(
        {
          totalViews: reel.views || 0,
          uniqueViews: reel.uniqueViews || 0,
          likes: reel.likes,
          comments: reel.commentsCount,
          shares: reel.shares,
          saves: reel.saves,
          totalWatchTime: reel.totalWatchTime || 0,
          averageWatchTime: reel.averageWatchTime || 0,
          completionRate: reel.completionRate || 0,
          rewatchCount: reel.rewatchCount || 0,
        },
        { contentType: 'reel', createdAt: reel.createdAt }
      );
      return sendSuccess(res, 'View ignored due to threshold or cooldown.', normalizedReel, 200, { reel: normalizedReel, analytics: normalizedReel.analytics, ignored: true, reason: recentView ? 'cooldown-active' : eligibility.reason });
    }

    const existing = (reel.viewHistory || []).find((entry) => {
      if (entry.userId) {
        return entry.userId.toString() === userId;
      }
      return entry.identity === viewerIdentity;
    });
    const isNewUniqueView = !existing;
    reel.views = (reel.views || 0) + 1;
    if (isNewUniqueView) {
      reel.uniqueViews = (reel.uniqueViews || 0) + 1;
      reel.firstViewedAt = reel.firstViewedAt || new Date();
      reel.viewHistory = reel.viewHistory || [];
      reel.viewHistory.push({ userId, identity: viewerIdentity, duration, createdAt: Date.now() });
    } else {
      reel.repeatViews = (reel.repeatViews || 0) + 1;
      existing.duration = Math.max(existing.duration || 0, duration);
      existing.createdAt = Date.now();
    }

    reel.totalWatchTime = (reel.totalWatchTime || 0) + Math.max(0, duration);
    reel.averageWatchTime = reel.totalWatchTime / Math.max(1, reel.views || 1);
    reel.lastViewedAt = new Date();
    reel.completionRate = reel.views > 0 ? Math.min(1, (reel.completionRate || 0) + (completed ? 0.01 : 0)) : 0;
    reel.rewatchCount = replay ? (reel.rewatchCount || 0) + 1 : reel.rewatchCount || 0;

    await ReelViewAnalytics.findOneAndUpdate(
      { reelId, userId, sessionId: sessionId || { $exists: true } },
      {
        $setOnInsert: {
          reelId,
          userId,
          sessionId,
          source,
          createdAt: new Date(),
          firstViewedAt: new Date(),
        },
        $set: {
          watchDuration: Math.max(0, duration),
          watchPercentage,
          completed,
          replay,
          lastViewedAt: new Date(),
          source,
        },
      },
      { upsert: true, new: true }
    );

    const dateKey = new Date().toISOString().slice(0, 10);
    await DailyAnalytics.findOneAndUpdate(
      { date: dateKey, ownerId: reel.userId, contentType: 'reel' },
      {
        $inc: {
          views: 1,
          uniqueViews: isNewUniqueView ? 1 : 0,
          likes: 0,
          comments: 0,
          shares: 0,
          saves: 0,
          watchTime: Math.max(0, duration),
        },
        $setOnInsert: { date: dateKey, ownerId: reel.userId, contentType: 'reel' },
      },
      { upsert: true, new: true }
    );

    reel = await replaceReelRecord(reel);
    const populated = await populateReel(reel);
    const normalizedReel = normalizeReel(populated.toObject ? populated.toObject() : populated);

    normalizedReel.analytics = buildContentAnalyticsSummary(
      {
        totalViews: reel.views,
        uniqueViews: reel.uniqueViews,
        likes: reel.likes,
        comments: reel.commentsCount,
        shares: reel.shares,
        saves: reel.saves,
        totalWatchTime: reel.totalWatchTime,
        averageWatchTime: reel.averageWatchTime,
        completionRate: reel.completionRate,
        rewatchCount: reel.rewatchCount,
      },
      { contentType: 'reel', createdAt: reel.createdAt }
    );

    return sendSuccess(res, 'View recorded successfully.', normalizedReel, 200, { reel: normalizedReel, analytics: normalizedReel.analytics });
  } catch (error) {
    console.error('Record reel view error:', error.message);
    return sendError(res, 'Error recording reel view', 500);
  }
};

export const toggleReelPreference = async (req, res) => {
  try {
    const userId = req.user?.id;
    const { action } = req.body || {};
    const reelId = req.params.reelId || req.body.reelId;

    if (!userId) {
      return sendError(res, 'Authentication required', 401);
    }

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }
    if (!canViewProfileCategory(reel.userId, userId, 'reels')) {
      return sendError(res, 'This profile has not shared its reels with you', 403);
    }

    const state = resolvePreferenceState({
      currentInterested: (reel.interestedBy || []).some((id) => id.toString() === userId),
      currentNotInterested: (reel.notInterestedBy || []).some((id) => id.toString() === userId),
      action,
    });

    const interestedBy = (reel.interestedBy || []).map((id) => id.toString());
    const notInterestedBy = (reel.notInterestedBy || []).map((id) => id.toString());
    const nextInterested = new Set(interestedBy);
    const nextNotInterested = new Set(notInterestedBy);

    if (state.interested) {
      nextInterested.add(userId);
      nextNotInterested.delete(userId);
    } else if (state.notInterested) {
      nextNotInterested.add(userId);
      nextInterested.delete(userId);
    } else {
      nextInterested.delete(userId);
      nextNotInterested.delete(userId);
    }

    reel.interestedBy = Array.from(nextInterested);
    reel.notInterestedBy = Array.from(nextNotInterested);
    await replaceReelRecord(reel);

    return sendSuccess(res, 'Reel preference updated.', { reelId }, 200);
  } catch (error) {
    console.error('Toggle reel preference error:', error.message);
    return sendError(res, 'Error updating reel preference', 500);
  }
};

export const reportReel = async (req, res) => {
  try {
    const userId = req.user?.id;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId || body.contentId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    const normalized = normalizeReportPayload({
      contentType: 'reel',
      contentId: reelId,
      reason: body.reason,
      details: body.details,
    });

    reel.reportCount = Number(reel.reportCount || 0) + 1;
    await replaceReelRecord(reel);

    const report = await Report.create({
      contentType: normalized.contentType,
      contentId: normalized.contentId,
      reporterUserId: userId || null,
      reason: normalized.reason,
      details: normalized.details,
    });

    return sendSuccess(res, 'Reel reported successfully.', { reelId, report }, 200);
  } catch (error) {
    console.error('Report reel error:', error.message);
    return sendError(res, 'Error reporting reel', 500);
  }
};

export const searchReels = async (req, res) => {
  try {
    const { query } = req.query;

    if (!query || query.length < 2) {
      return sendError(res, 'Query must be at least 2 characters', 400);
    }

    const reels = isMongoAvailable()
      ? await Reel.find({
          $or: [
            { caption: { $regex: query, $options: 'i' } },
            { description: { $regex: query, $options: 'i' } },
            { hashtags: { $regex: query, $options: 'i' } },
          ],
        })
          .populate('userId', 'username email profilePicture bio')
          .populate('likedBy', 'username')
          .populate('comments.userId', 'username profilePicture')
          .limit(30)
          .sort({ createdAt: -1 })
      : listMemoryReels().filter((reel) => {
          const haystack = `${reel.caption || ''} ${reel.description || ''} ${Array.isArray(reel.hashtags) ? reel.hashtags.join(' ') : ''}`.toLowerCase();
          return haystack.includes(query.toLowerCase());
        }).slice(0, 30);

    const normalizedReels = (Array.isArray(reels) ? reels : [])
      .filter((reel) => canViewProfileCategory(reel.userId, req.user?.id, 'reels'))
      .map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'Reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Search reels error:', error.message);
    return sendError(res, 'Error searching reels', 500);
  }
};
