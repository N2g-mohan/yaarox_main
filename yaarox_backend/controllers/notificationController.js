import mongoose from 'mongoose';
import Notification from '../models/Notification.js';
import User from '../models/User.js';
import {
  attachNotificationStream,
  createNotification,
  allowedInAppNotificationTypes,
  publishUnreadCount,
  publishNotificationUpdate,
  retryPendingPushNotifications,
} from '../services/notificationService.js';

export { createNotification };

const userIdFor = (req) => req.user.id || req.user._id;

const sendUnreadCount = async (userId) => {
  const user = await User.findById(userId).select('notificationPreferences');
  const unreadCount = await Notification.countDocuments({
    userId,
    isRead: false,
    type: { $in: allowedInAppNotificationTypes(user?.notificationPreferences) },
  });
  publishUnreadCount(userId, unreadCount);
  return unreadCount;
};

export const getNotifications = async (req, res) => {
  try {
    const userId = userIdFor(req);
    const page = Math.max(1, Number.parseInt(req.query.page, 10) || 1);
    const limit = Math.min(50, Math.max(1, Number.parseInt(req.query.limit, 10) || 20));
    const user = await User.findById(userId).select('notificationPreferences');
    const allowedTypes = allowedInAppNotificationTypes(user?.notificationPreferences);
    const filter = { userId, type: { $in: allowedTypes } };
    if (req.query.unread === 'true') filter.isRead = false;
    if (req.query.before) {
      const before = new Date(String(req.query.before));
      if (Number.isNaN(before.getTime())) {
        return res.status(400).json({ success: false, error: 'Invalid before timestamp' });
      }
      const beforeId = String(req.query.beforeId || '');
      if (beforeId) {
        if (!mongoose.isValidObjectId(beforeId)) {
          return res.status(400).json({ success: false, error: 'Invalid notification cursor' });
        }
        filter.$or = [
          { createdAt: { $lt: before } },
          { createdAt: before, _id: { $lt: beforeId } },
        ];
      } else {
        filter.createdAt = { $lt: before };
      }
    }
    if (req.query.type) {
      const type = String(req.query.type).trim().toUpperCase();
      if (!/^[A-Z_]{1,40}$/.test(type)) {
        return res.status(400).json({ success: false, error: 'Invalid notification type' });
      }
      filter.type = allowedTypes.includes(type) ? type : { $in: [] };
    }

    const notifications = await Notification.find(filter)
      .populate('fromUserId', 'username fullName profilePicture accountStatus')
      .sort({ createdAt: -1, _id: -1 })
      .skip(req.query.before ? 0 : (page - 1) * limit)
      .limit(limit + 1)
      .lean();
    const hasMore = notifications.length > limit;
    if (hasMore) notifications.pop();

    res.status(200).json({
      success: true,
      notifications: notifications.map((notification) => ({
        ...notification,
        fromUserId: notification.fromUserId || {
          username: 'YaaroX',
          fullName: 'YaaroX',
          profilePicture: null,
          isDeactivated: true,
        },
      })),
      pagination: {
        page,
        limit,
        hasMore,
        nextBefore: hasMore && notifications.length
          ? {
              createdAt: notifications[notifications.length - 1].createdAt,
              id: notifications[notifications.length - 1]._id,
            }
          : null,
      },
    });
  } catch (error) {
    console.error('Get notifications error:', error.message);
    res.status(500).json({ success: false, error: 'Error fetching notifications' });
  }
};

export const markNotificationAsRead = async (req, res) => {
  try {
    const notification = await Notification.findOneAndUpdate(
      { _id: req.params.notificationId, userId: userIdFor(req) },
      { $set: { isRead: req.body?.isRead !== false } },
      { new: true },
    );
    if (!notification) return res.status(404).json({ success: false, error: 'Notification not found' });

    publishNotificationUpdate(userIdFor(req), {
      event: 'notification_updated',
      notificationId: notification._id.toString(),
      isRead: notification.isRead,
    });
    const unreadCount = await sendUnreadCount(userIdFor(req));
    return res.status(200).json({ success: true, notification, unreadCount });
  } catch (error) {
    console.error('Mark notification read error:', error.message);
    return res.status(500).json({ success: false, error: 'Error updating notification' });
  }
};

export const markAllNotificationsAsRead = async (req, res) => {
  try {
    const userId = userIdFor(req);
    const result = await Notification.updateMany(
      { userId, isRead: false },
      { $set: { isRead: true } },
    );
    publishNotificationUpdate(userId, { event: 'notifications_read_all' });
    const unreadCount = await sendUnreadCount(userId);
    return res.status(200).json({ success: true, modifiedCount: result.modifiedCount, unreadCount });
  } catch (error) {
    console.error('Mark all notifications read error:', error.message);
    return res.status(500).json({ success: false, error: 'Error marking notifications as read' });
  }
};

export const deleteNotification = async (req, res) => {
  try {
    const userId = userIdFor(req);
    const notification = await Notification.findOneAndDelete({
      _id: req.params.notificationId,
      userId,
    });
    if (!notification) return res.status(404).json({ success: false, error: 'Notification not found' });

    publishNotificationUpdate(userId, {
      event: 'notification_deleted',
      notificationId: notification._id.toString(),
    });
    const unreadCount = await sendUnreadCount(userId);
    return res.status(200).json({
      success: true,
      message: 'Notification deleted successfully',
      unreadCount,
    });
  } catch (error) {
    console.error('Delete notification error:', error.message);
    return res.status(500).json({ success: false, error: 'Error deleting notification' });
  }
};

export const getUnreadCount = async (req, res) => {
  try {
    const user = await User.findById(userIdFor(req)).select('notificationPreferences');
    const unreadCount = await Notification.countDocuments({
      userId: userIdFor(req),
      isRead: false,
      type: { $in: allowedInAppNotificationTypes(user?.notificationPreferences) },
    });
    return res.status(200).json({ success: true, unreadCount });
  } catch (error) {
    console.error('Get unread count error:', error.message);
    return res.status(500).json({ success: false, error: 'Error fetching unread count' });
  }
};

export const getNotificationPreferences = async (req, res) => {
  try {
    const user = await User.findById(userIdFor(req)).select('notificationPreferences');
    if (!user) return res.status(404).json({ success: false, error: 'User not found' });
    return res.status(200).json({
      success: true,
      preferences: user.notificationPreferences,
    });
  } catch (error) {
    console.error('Get notification preferences error:', error.message);
    return res.status(500).json({ success: false, error: 'Error fetching notification preferences' });
  }
};

const preferenceCategories = ['follows', 'posts', 'reels', 'stories', 'groups', 'account', 'security', 'system'];
const isBooleanMap = (value) => value && typeof value === 'object' && !Array.isArray(value);

export const updateNotificationPreferences = async (req, res) => {
  try {
    const input = req.body || {};
    const update = {};
    for (const channel of ['inApp', 'push']) {
      if (input[channel] === undefined) continue;
      if (!isBooleanMap(input[channel])) {
        return res.status(400).json({ success: false, error: `${channel} must be an object` });
      }
      for (const [category, enabled] of Object.entries(input[channel])) {
        if (!preferenceCategories.includes(category) || typeof enabled !== 'boolean') {
          return res.status(400).json({ success: false, error: `Invalid ${channel} preference` });
        }
        if (category !== 'security') update[`notificationPreferences.${channel}.${category}`] = enabled;
      }
    }
    if (input.pushEnabled !== undefined) {
      if (typeof input.pushEnabled !== 'boolean') {
        return res.status(400).json({ success: false, error: 'pushEnabled must be a boolean' });
      }
      update['notificationPreferences.pushEnabled'] = input.pushEnabled;
    }
    for (const key of ['sound', 'vibration']) {
      if (input[key] !== undefined) {
        if (typeof input[key] !== 'boolean') {
          return res.status(400).json({ success: false, error: `${key} must be a boolean` });
        }
        update[`notificationPreferences.${key}`] = input[key];
      }
    }
    if (input.previewPrivacy !== undefined) {
      if (!['always', 'when_unlocked', 'never'].includes(input.previewPrivacy)) {
        return res.status(400).json({ success: false, error: 'Invalid preview privacy setting' });
      }
      update['notificationPreferences.previewPrivacy'] = input.previewPrivacy;
    }
    if (input.quietHours !== undefined) {
      const quietHours = input.quietHours;
      const validTime = (value) => typeof value === 'string' && /^(?:[01]\d|2[0-3]):[0-5]\d$/.test(value);
      if (
        !isBooleanMap(quietHours) ||
        typeof quietHours.enabled !== 'boolean' ||
        !validTime(quietHours.start) ||
        !validTime(quietHours.end) ||
        typeof quietHours.timeZone !== 'string' ||
        quietHours.timeZone.length > 100
      ) {
        return res.status(400).json({ success: false, error: 'Invalid quiet hours settings' });
      }
      const offset = quietHours.timeZone.match(/^UTC([+-])(\d{2}):(\d{2})$/);
      if (offset) {
        const hours = Number(offset[2]);
        const minutes = Number(offset[3]);
        if (hours > 14 || minutes > 59 || (hours === 14 && minutes !== 0)) {
          return res.status(400).json({ success: false, error: 'Invalid quiet hours time zone' });
        }
      } else {
        try {
          new Intl.DateTimeFormat('en-US', { timeZone: quietHours.timeZone });
        } catch {
          return res.status(400).json({ success: false, error: 'Invalid quiet hours time zone' });
        }
      }
      for (const key of ['enabled', 'start', 'end', 'timeZone']) {
        update[`notificationPreferences.quietHours.${key}`] = quietHours[key];
      }
    }
    update['notificationPreferences.inApp.security'] = true;
    update['notificationPreferences.push.security'] = true;

    const user = await User.findByIdAndUpdate(
      userIdFor(req),
      { $set: update },
      { new: true, runValidators: true },
    ).select('notificationPreferences');
    if (!user) return res.status(404).json({ success: false, error: 'User not found' });
    if (input.push !== undefined || input.pushEnabled !== undefined) {
      const recent = { userId: user._id, pushStatus: 'disabled', createdAt: { $gte: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000) } };
      await Notification.updateMany(recent, { $set: { pushStatus: 'pending' } });
      await retryPendingPushNotifications(50, user._id);
    }
    return res.status(200).json({ success: true, preferences: user.notificationPreferences });
  } catch (error) {
    console.error('Update notification preferences error:', error.message);
    return res.status(500).json({ success: false, error: 'Error saving notification preferences' });
  }
};

export const registerNotificationDevice = async (req, res) => {
  const { token, platform } = req.body || {};
  if (typeof token !== 'string' || token.length < 20 || token.length > 4096) {
    return res.status(400).json({ success: false, error: 'Invalid push token' });
  }
  if (!['android', 'ios', 'web'].includes(platform)) {
    return res.status(400).json({ success: false, error: 'Invalid device platform' });
  }

  try {
    const userId = userIdFor(req);
    await User.updateMany(
      { 'notificationDevices.token': token },
      { $pull: { notificationDevices: { token } } },
    );
    const user = await User.findByIdAndUpdate(
      userId,
      {
        $push: {
          notificationDevices: {
            $each: [{ token, platform, updatedAt: new Date() }],
            $slice: -10,
          },
        },
      },
      { new: true },
    ).select('_id notificationPreferences notificationDevices');
    if (!user) return res.status(404).json({ success: false, error: 'User not found' });

    const pending = await Notification.countDocuments({
      userId,
      pushStatus: 'pending',
      createdAt: { $gte: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000) },
    });
    if (pending) await retryPendingPushNotifications(Math.min(pending, 50), userId);
    return res.status(200).json({
      success: true,
      registered: true,
      deviceCount: user.notificationDevices.length,
    });
  } catch (error) {
    console.error('Register notification device error:', error.message);
    return res.status(500).json({ success: false, error: 'Unable to register push token' });
  }
};

export const removeNotificationDevice = async (req, res) => {
  const { token } = req.body || {};
  if (typeof token !== 'string' || token.length < 20 || token.length > 4096) {
    return res.status(400).json({ success: false, error: 'Invalid push token' });
  }
  try {
    await User.updateOne(
      { _id: userIdFor(req) },
      { $pull: { notificationDevices: { token } } },
    );
    return res.status(200).json({ success: true });
  } catch (error) {
    console.error('Remove notification device error:', error.message);
    return res.status(500).json({ success: false, error: 'Unable to remove push token' });
  }
};

export const streamNotifications = (req, res) => {
  const userId = userIdFor(req);
  if (!mongoose.isValidObjectId(userId)) {
    return res.status(401).json({ success: false, error: 'Authentication required' });
  }

  res.status(200);
  res.setTimeout(0);
  res.set({
    'Content-Type': 'text/event-stream',
    'Cache-Control': 'no-cache, no-transform',
    Connection: 'keep-alive',
    'X-Accel-Buffering': 'no',
  });
  res.flushHeaders();
  res.write(`data: ${JSON.stringify({ event: 'connected' })}\n\n`);
  const remove = attachNotificationStream(userId, res);
  const heartbeat = setInterval(() => {
    if (!res.writableEnded) res.write(': keep-alive\n\n');
  }, 25000);
  res.on('close', () => {
    clearInterval(heartbeat);
    remove();
  });
};
