import UserFeedback from '../models/UserFeedback.js';
import { mediaConfig } from '../config/media.js';
import { mediaStorage } from '../services/mediaStorage.js';
import { isCloudinaryConfigured } from '../services/cloudinaryService.js';

export const getAdminFeedback = async (req, res) => {
  try {
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 20));
    const type = req.query.type?.toString();
    const status = req.query.status?.toString();
    const filter = {
      ...(type && ['bug', 'feedback', 'feature_request'].includes(type) ? { type } : {}),
      ...(status && ['open', 'reviewing', 'resolved'].includes(status) ? { status } : {}),
    };
    const [items, total] = await Promise.all([
      UserFeedback.find(filter)
        .populate('userId', 'username fullName email profilePicture role')
        .sort({ createdAt: -1 })
        .skip((page - 1) * limit)
        .limit(limit),
      UserFeedback.countDocuments(filter),
    ]);
    return res.status(200).json({
      success: true,
      feedback: items,
      pagination: { page, limit, total, totalPages: Math.ceil(total / limit) || 1 },
    });
  } catch (error) {
    console.error('Get admin feedback error:', error.message);
    return res.status(500).json({ error: 'Unable to load feedback' });
  }
};

export const updateAdminFeedback = async (req, res) => {
  try {
    const status = req.body?.status?.toString();
    const reply = req.body?.adminReply?.toString()?.trim() ?? '';

    if (!['open', 'reviewing', 'resolved'].includes(status)) {
      return res.status(400).json({ error: 'Invalid feedback status' });
    }

    if (reply.length > 5000) {
      return res.status(400).json({ error: 'Admin reply exceeds the maximum allowed length' });
    }

    const feedback = await UserFeedback.findByIdAndUpdate(
      req.params.feedbackId,
      { status, adminReply: reply },
      { new: true },
    ).populate('userId', 'username fullName email profilePicture role');

    if (!feedback) return res.status(404).json({ error: 'Feedback not found' });
    return res.status(200).json({ success: true, feedback });
  } catch (error) {
    console.error('Update admin feedback error:', error.message);
    return res.status(500).json({ error: 'Unable to update feedback' });
  }
};

export const createFeedback = async (req, res) => {
  try {
    const userId = req.user?.id;
    const type = req.body?.type?.toString();
    const message = req.body?.message?.toString().trim();
    if (!userId) return res.status(401).json({ error: 'Authentication required' });
    if (!['bug', 'feedback', 'feature_request'].includes(type)) {
      return res.status(400).json({ error: 'Invalid feedback type' });
    }
    if (!message || message.length > 5000) {
      return res.status(400).json({ error: 'Please enter details up to 5000 characters' });
    }

    let screenshotUrl = null;
    let screenshotPublicId = '';
    if (req.file) {
      if (mediaConfig.storageProvider !== 'cloudinary' || !isCloudinaryConfigured) {
        return res.status(503).json({ error: 'Screenshot storage is not configured' });
      }
      const uploaded = await mediaStorage.upload(null, {
        storageKey: `feedback/${userId}/${Date.now()}`,
        resourceType: 'image',
        folder: 'yaarox/feedback',
        file: req.file,
      });
      screenshotUrl = uploaded.url;
      screenshotPublicId = uploaded.publicId || '';
    }

    const feedback = await UserFeedback.create({
      userId,
      type,
      message,
      screenshotUrl,
      screenshotPublicId,
    });
    return res.status(201).json({ success: true, feedback });
  } catch (error) {
    console.error('Create feedback error:', error.message);
    return res.status(500).json({ error: 'Unable to submit feedback' });
  }
};
