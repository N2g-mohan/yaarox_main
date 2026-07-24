import mongoose from 'mongoose';
import Reel from '../models/Reel.js';
import { sendError, sendSuccess } from '../utils/response.js';
import { findUserById as findMemoryUserById } from '../utils/memoryDB.js';
import {
  uploadImageToCloudinary,
  uploadVideoToCloudinary,
} from '../services/cloudinaryService.js';
import fs from 'fs/promises';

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

const findReelRecords = async (filter = {}) => {
  if (!isMongoAvailable()) {
    return listMemoryReels().filter((reel) => {
      if (!filter || Object.keys(filter).length === 0) return true;
      return Object.entries(filter).every(([key, value]) => {
        if (key === 'userId') {
          return reel.userId?.toString() === value.toString();
        }
        return reel[key] === value;
      });
    });
  }

  return Reel.find(filter)
    .sort({ createdAt: -1 })
    .populate('userId', 'username email profilePicture bio')
    .populate('likedBy', 'username')
    .populate('comments.userId', 'username profilePicture');
};

const findReelRecordById = async (id) => {
  if (!isMongoAvailable()) {
    return getMemoryReelById(id);
  }

  return Reel.findById(id)
    .populate('userId', 'username email profilePicture bio')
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
  return url;
};

const parseFieldValue = (value) => {
  if (value === undefined || value === null) return value;

  if (typeof value === 'string') {
    const trimmed = value.trim();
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

  return value;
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

  if (reelObj.userId && reelObj.userId.profilePicture) {
    reelObj.userId.profilePicture = normalizeImageUrl(reelObj.userId.profilePicture);
  }

  if (!reelObj.description && reelObj.caption) {
    reelObj.description = reelObj.caption;
  }

  return reelObj;
};

const buildReelPayload = async (req, status = 'published') => {
  const userId = req.user?.id;
  const body = req.body || {};

  const caption = parseFieldValue(body.caption ?? body.title ?? body.description ?? '');
  const description = parseFieldValue(body.description ?? body.caption ?? '');
  const location = parseFieldValue(body.location ?? '');
  const hashtags = parseFieldValue(body.hashtags ?? []);
  const mentions = parseFieldValue(body.mentions ?? []);
  const selectedAudio = parseFieldValue(body.selectedAudio ?? body.audioName ?? '');
  const textLayers = parseFieldValue(body.textLayers ?? []);
  const stickerLayers = parseFieldValue(body.stickerLayers ?? []);
  const selectedFilter = parseFieldValue(body.selectedFilter ?? '');
  const coverFrame = parseFieldValue(body.coverFrame ?? null);
  const audience = parseFieldValue(body.audience ?? body.privacy ?? 'Public');
  const allowComments = parseFieldValue(body.allowComments ?? true);
  const allowRemix = parseFieldValue(body.allowRemix ?? true);
  const hideLikes = parseFieldValue(body.hideLikes ?? false);
  const allowDownload = parseFieldValue(body.allowDownload ?? true);
  const allowDuet = parseFieldValue(body.allowDuet ?? true);
  const uploadHD = parseFieldValue(body.uploadHD ?? true);
  const muteOriginalAudio = parseFieldValue(body.muteOriginalAudio ?? false);
  const originalAudioVolume = parseFieldValue(body.originalAudioVolume ?? 1);
  const musicVolume = parseFieldValue(body.musicVolume ?? 0.8);
  const speed = parseFieldValue(body.speed ?? 1);
  const fadeIn = parseFieldValue(body.fadeIn ?? false);
  const fadeOut = parseFieldValue(body.fadeOut ?? false);

  const scheduledAt = body.scheduledAt ? new Date(body.scheduledAt) : null;
  const editMetadata = parseFieldValue(body.editMetadata ?? {});

  // Get video file from multer
  const videoFile = req.files?.video?.[0] || req.file || null;
  const thumbnailFile = req.files?.thumbnail?.[0] || null;

  if (!videoFile) {
    throw new Error('Video file is required for reel upload');
  }

  // Validate video file path
  if (!videoFile.path) {
    throw new Error('Invalid video file: missing file path');
  }

  const filePath = videoFile.path;
  let videoUrl = null;
  let thumbnailUrl = null;

  try {
    // Upload video to Cloudinary
    const uploadResult = await uploadVideoToCloudinary(filePath, {
      folder: 'yaarox/reels',
      public_id: `reel-${Date.now()}`,
    });

    if (!uploadResult || !uploadResult.secureUrl) {
      throw new Error('Cloudinary video upload returned invalid result');
    }

    videoUrl = uploadResult.secureUrl;
    thumbnailUrl = uploadResult.thumbnailUrl || uploadResult.secureUrl;

    // Try to upload thumbnail if provided
    if (thumbnailFile && thumbnailFile.path) {
      try {
        const thumbnailResult = await uploadImageToCloudinary(
          thumbnailFile.path,
          {
            folder: 'yaarox/reels/covers',
            public_id: `cover-${Date.now()}`,
          },
        );

        if (thumbnailResult && thumbnailResult.secureUrl) {
          thumbnailUrl = thumbnailResult.secureUrl;
        }
      } catch (thumbnailError) {
        console.warn(
          'Reel thumbnail upload failed, using video thumbnail:',
          thumbnailError.message,
        );
        // Continue without custom thumbnail - use video thumbnail
      }
    }
  } catch (cloudinaryError) {
    console.error('Cloudinary reel upload failed:', cloudinaryError.message);
    throw new Error('Reel upload failed: ' + (cloudinaryError.message || 'Cloudinary service error'));
  } finally {
    // Clean up local files
    await deleteLocalFile(videoFile?.path);
    await deleteLocalFile(thumbnailFile?.path);
  }

  return {
    userId,
    videoUrl,
    thumbnailUrl,
    caption: String(caption || description || ''),
    description: String(description || caption || ''),
    hashtags: Array.isArray(hashtags) ? hashtags : [hashtags].filter(Boolean),
    mentions: Array.isArray(mentions) ? mentions : [mentions].filter(Boolean),
    location: String(location || ''),
    selectedAudio: String(selectedAudio || ''),
    textLayers: Array.isArray(textLayers) ? textLayers : (textLayers ? [textLayers] : []),
    stickerLayers: Array.isArray(stickerLayers) ? stickerLayers : (stickerLayers ? [stickerLayers] : []),
    selectedFilter: String(selectedFilter || ''),
    coverFrame,
    audience: String(audience || 'Public'),
    allowComments: Boolean(allowComments),
    allowRemix: Boolean(allowRemix),
    status,
    hideLikes: Boolean(hideLikes),
    allowDownload: Boolean(allowDownload),
    allowDuet: Boolean(allowDuet),
    uploadHD: Boolean(uploadHD),

    muteOriginalAudio:
      Boolean(muteOriginalAudio),

    originalAudioVolume:
      Number(originalAudioVolume || 1),

    musicVolume:
      Number(musicVolume || 0.8),

    speed: Number(speed || 1),

    fadeIn: Boolean(fadeIn),
    fadeOut: Boolean(fadeOut),

    scheduledAt:
      scheduledAt &&
      !Number.isNaN(scheduledAt.getTime())
        ? scheduledAt
        : null,

    editMetadata:
      editMetadata &&
      typeof editMetadata === 'object'
        ? editMetadata
        : {},
  };
};

const populateReel = async (reel) => {
  if (!reel) return reel;
  if (!isMongoAvailable()) {
    return reel;
  }

  return Reel.findById(reel._id)
    .populate('userId', 'username email profilePicture bio')
    .populate('likedBy', 'username')
    .populate('comments.userId', 'username profilePicture');
};

const deleteLocalFile = async (filePath) => {
  if (!filePath) return;

  try {
    await fs.unlink(filePath);
  } catch (error) {
    if (error.code !== 'ENOENT') {
      console.error(
        'Temporary file cleanup failed:',
        error.message,
      );
    }
  }
};

export const createReel = async (req, res) => {
  try {
    const payload = await buildReelPayload(req, 'published');
    const reel = await saveReelRecord(payload);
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
    const reel = await saveReelRecord(payload);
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
    const reel = await saveReelRecord(payload);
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
    const reels = await findReelRecords();
    const normalizedReels = (Array.isArray(reels) ? reels : []).map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'Reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Get reels error:', error.message);
    return sendError(res, 'Error fetching reels', 500);
  }
};

export const getUserReels = async (req, res) => {
  try {
    const userId = req.user.id;

    const reels = await Reel.find({ userId })
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedReels = reels.map((reel) => normalizeReel(reel.toObject()));

    return sendSuccess(res, 'User reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Get user reels error:', error.message);
    return sendError(res, 'Error fetching reels', 500);
  }
};

export const getUserReelsById = async (req, res) => {
  try {
    const { userId } = req.params;

    const reels = await Reel.find({ userId })
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedReels = reels.map((reel) => normalizeReel(reel.toObject()));

    return sendSuccess(res, 'User reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Get user reels by ID error:', error.message);
    return sendError(res, 'Error fetching user reels', 500);
  }
};

export const getReel = async (req, res) => {
  try {
    const { reelId } = req.params;

    const reel = await findReelRecordById(reelId);

    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    reel.views = (reel.views || 0) + 1;
    await replaceReelRecord(reel);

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

    if (body.caption !== undefined) reel.caption = parseFieldValue(body.caption);
    if (body.description !== undefined) reel.description = parseFieldValue(body.description);
    if (body.location !== undefined) reel.location = parseFieldValue(body.location);
    if (body.hashtags !== undefined) reel.hashtags = parseFieldValue(body.hashtags);
    if (body.mentions !== undefined) reel.mentions = parseFieldValue(body.mentions);
    if (body.selectedAudio !== undefined) reel.selectedAudio = parseFieldValue(body.selectedAudio);
    if (body.textLayers !== undefined) reel.textLayers = parseFieldValue(body.textLayers);
    if (body.stickerLayers !== undefined) reel.stickerLayers = parseFieldValue(body.stickerLayers);
    if (body.selectedFilter !== undefined) reel.selectedFilter = parseFieldValue(body.selectedFilter);
    if (body.coverFrame !== undefined) reel.coverFrame = parseFieldValue(body.coverFrame);
    if (body.audience !== undefined) reel.audience = parseFieldValue(body.audience);
    if (body.allowComments !== undefined) reel.allowComments = Boolean(parseFieldValue(body.allowComments));
    if (body.allowRemix !== undefined) reel.allowRemix = Boolean(parseFieldValue(body.allowRemix));
    if (body.status !== undefined) reel.status = parseFieldValue(body.status);

    if (req.file) {
      const filePath = req.file.path;
      try {
        const uploadResult = await uploadVideoToCloudinary(filePath, { folder: 'yaarox/reels' });
        reel.videoUrl = uploadResult.secureUrl;
        reel.thumbnailUrl = uploadResult.thumbnailUrl || uploadResult.secureUrl;
      } catch (cloudinaryError) {
        console.error('Cloudinary reel update failed:', cloudinaryError.message);
        throw new Error('Reel update failed. Please try again.');
      }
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

    reel.comments = reel.comments || [];
    reel.comments.push({ userId, comment, createdAt: Date.now() });

    reel = await replaceReelRecord(reel);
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
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    reel.shares = Number(reel.shares || 0) + 1;
    await replaceReelRecord(reel);

    return sendSuccess(res, 'Reel shared successfully.', { reelId }, 200);
  } catch (error) {
    console.error('Share reel error:', error.message);
    return sendError(res, 'Error sharing reel', 500);
  }
};

export const saveReel = async (req, res) => {
  try {
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    reel.saves = Number(reel.saves || 0) + 1;
    await replaceReelRecord(reel);

    return sendSuccess(res, 'Reel saved successfully.', { reelId }, 200);
  } catch (error) {
    console.error('Save reel error:', error.message);
    return sendError(res, 'Error saving reel', 500);
  }
};

export const recordReelView = async (req, res) => {
  try {
    const userId = req.user.id;
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;
    const duration = Number(body.duration || 0);

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    let reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    const existing = (reel.viewHistory || []).find((entry) => entry.userId && entry.userId.toString() === userId);
    if (!existing) {
      reel.views = (reel.views || 0) + 1;
      reel.viewHistory = reel.viewHistory || [];
      reel.viewHistory.push({ userId, duration, createdAt: Date.now() });
    } else {
      existing.duration = Math.max(existing.duration || 0, duration);
      existing.createdAt = Date.now();
    }

    reel = await reel.save();
    const populated = await populateReel(reel);
    const normalizedReel = normalizeReel(populated.toObject());

    return sendSuccess(res, 'View recorded successfully.', normalizedReel, 200, { reel: normalizedReel });
  } catch (error) {
    console.error('Record reel view error:', error.message);
    return sendError(res, 'Error recording reel view', 500);
  }
};

export const reportReel = async (req, res) => {
  try {
    const body = req.body || {};
    const reelId = req.params.reelId || body.reelId;

    if (!reelId) {
      return sendError(res, 'Reel ID is required', 400);
    }

    const reel = await findReelRecordById(reelId);
    if (!reel) {
      return sendError(res, 'Reel not found', 404);
    }

    reel.reportCount = Number(reel.reportCount || 0) + 1;
    await replaceReelRecord(reel);

    return sendSuccess(res, 'Reel reported successfully.', { reelId }, 200);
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

    const normalizedReels = (Array.isArray(reels) ? reels : []).map((reel) => normalizeReel(reel.toObject ? reel.toObject() : reel));

    return sendSuccess(res, 'Reels fetched successfully.', normalizedReels, 200, { reels: normalizedReels });
  } catch (error) {
    console.error('Search reels error:', error.message);
    return sendError(res, 'Error searching reels', 500);
  }
};
