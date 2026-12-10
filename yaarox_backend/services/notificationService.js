import mongoose from 'mongoose';
import Notification, { NOTIFICATION_TYPES } from '../models/Notification.js';
import User from '../models/User.js';

const LEGACY_TYPES = Object.freeze({
  like: 'POST_LIKE',
  comment: 'POST_COMMENT',
  follow: 'FOLLOW',
  share: 'POST_SHARE',
  mention: 'POST_MENTION',
});

const CATEGORY_BY_TYPE = Object.freeze({
  FOLLOW: 'follows',
  FOLLOW_REQUEST: 'follows',
  FOLLOW_ACCEPTED: 'follows',
  POST_LIKE: 'posts',
  POST_COMMENT: 'posts',
  COMMENT_REPLY: 'posts',
  POST_MENTION: 'posts',
  POST_SHARE: 'posts',
  REEL_LIKE: 'reels',
  REEL_COMMENT: 'reels',
  STORY_MENTION: 'stories',
  STORY_REPLY: 'stories',
  STORY_REACTION: 'stories',
  GROUP_INVITATION: 'groups',
  GROUP_JOIN_APPROVED: 'groups',
  GROUP_MENTION: 'groups',
  GROUP_ROLE_CHANGED: 'groups',
  ACCOUNT_VERIFIED: 'account',
  SECURITY_ALERT: 'security',
  SYSTEM_ANNOUNCEMENT: 'system',
});

const TYPE_TITLES = Object.freeze({
  FOLLOW: 'New follower',
  FOLLOW_REQUEST: 'Follow request',
  FOLLOW_ACCEPTED: 'Follow request accepted',
  POST_LIKE: 'Post liked',
  POST_COMMENT: 'New comment',
  COMMENT_REPLY: 'New reply',
  POST_MENTION: 'Post mention',
  POST_SHARE: 'Post shared',
  REEL_LIKE: 'Reel liked',
  REEL_COMMENT: 'New reel comment',
  STORY_MENTION: 'Story mention',
  STORY_REPLY: 'Story reply',
  STORY_REACTION: 'Story reaction',
  GROUP_INVITATION: 'Group invitation',
  GROUP_JOIN_APPROVED: 'Group request approved',
  GROUP_MENTION: 'Group mention',
  GROUP_ROLE_CHANGED: 'Group role changed',
  ACCOUNT_VERIFIED: 'Account verified',
  SECURITY_ALERT: 'Security alert',
  SYSTEM_ANNOUNCEMENT: 'YaaroX announcement',
});

const streamsByUser = new Map();
let firebaseMessaging;
let firebaseInitializationAttempted = false;

export const normalizeNotificationType = (type) => {
  const normalized = String(type || '').trim();
  return LEGACY_TYPES[normalized] || normalized.toUpperCase();
};

export const isInAppNotificationEnabled = (type, preferences) => {
  const normalizedType = normalizeNotificationType(type);
  if (normalizedType === 'SECURITY_ALERT') return true;
  const category = CATEGORY_BY_TYPE[normalizedType];
  return Boolean(category) && preferences?.inApp?.[category] !== false;
};

export const allowedInAppNotificationTypes = (preferences) => {
  const allowed = NOTIFICATION_TYPES.filter((type) =>
    isInAppNotificationEnabled(type, preferences),
  );
  for (const [legacyType, canonicalType] of Object.entries(LEGACY_TYPES)) {
    if (allowed.includes(canonicalType)) allowed.push(legacyType);
  }
  return allowed;
};

const toId = (value) => value?._id?.toString?.() ?? value?.toString?.() ?? null;

const writeToUserStreams = (userId, event) => {
  const streams = streamsByUser.get(String(userId));
  if (!streams) return;
  for (const response of streams) {
    if (!response.writableEnded) response.write(`data: ${JSON.stringify(event)}\n\n`);
  }
};

export const attachNotificationStream = (userId, response) => {
  const key = String(userId);
  const streams = streamsByUser.get(key) || new Set();
  streams.add(response);
  streamsByUser.set(key, streams);
  const remove = () => {
    streams.delete(response);
    if (streams.size === 0) streamsByUser.delete(key);
  };
  response.on('close', remove);
  response.on('error', remove);
  return remove;
};

export const publishUnreadCount = (userId, unreadCount) => {
  writeToUserStreams(userId, { event: 'unread_count', unreadCount });
};

export const publishNotificationUpdate = (userId, payload) => {
  writeToUserStreams(userId, payload);
};

const getFirebaseMessaging = async () => {
  if (firebaseInitializationAttempted) return firebaseMessaging;
  firebaseInitializationAttempted = true;
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) return null;

  try {
    const { applicationDefault, getApps, initializeApp } = await import('firebase-admin/app');
    const { getMessaging } = await import('firebase-admin/messaging');
    const app = getApps()[0] || initializeApp({ credential: applicationDefault() });
    firebaseMessaging = getMessaging(app);
  } catch (error) {
    console.error('Firebase Admin initialization failed; push delivery is queued:', error.message);
  }
  return firebaseMessaging;
};

const inQuietHours = (quietHours, now = new Date()) => {
  if (!quietHours?.enabled) return false;
  const parseMinutes = (value) => {
    if (!/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(String(value || ''))) return null;
    const [hours, minutes] = value.split(':').map(Number);
    return hours * 60 + minutes;
  };
  const start = parseMinutes(quietHours.start);
  const end = parseMinutes(quietHours.end);
  if (start === null || end === null || start === end) return false;

  const offset = String(quietHours.timeZone || '').match(/^UTC([+-])(\d{2}):(\d{2})$/);
  let localMinutes;
  if (offset) {
    const difference = Number(offset[2]) * 60 + Number(offset[3]);
    localMinutes = now.getUTCHours() * 60 + now.getUTCMinutes()
      + (offset[1] === '-' ? -difference : difference);
    localMinutes = ((localMinutes % 1440) + 1440) % 1440;
  } else {
    try {
      const parts = new Intl.DateTimeFormat('en-US', {
        timeZone: quietHours.timeZone || 'UTC',
        hour: '2-digit',
        minute: '2-digit',
        hourCycle: 'h23',
      }).formatToParts(now);
      localMinutes = Number(parts.find((part) => part.type === 'hour')?.value) * 60
        + Number(parts.find((part) => part.type === 'minute')?.value);
    } catch {
      localMinutes = now.getUTCHours() * 60 + now.getUTCMinutes();
    }
  }

  return start < end
    ? localMinutes >= start && localMinutes < end
    : localMinutes >= start || localMinutes < end;
};

const deliverPush = async (notification, recipient) => {
  const preferences = recipient.notificationPreferences || {};
  if (
    notification.type !== 'SECURITY_ALERT' &&
    inQuietHours(preferences.quietHours)
  ) {
    await Notification.updateOne(
      { _id: notification._id, pushStatus: 'sending' },
      { $set: { pushStatus: 'pending' } },
    );
    return;
  }
  const category = CATEGORY_BY_TYPE[notification.type];
  if (
    notification.type !== 'SECURITY_ALERT' &&
    (preferences.pushEnabled === false || preferences.push?.[category] === false)
  ) {
    await Notification.updateOne(
      { _id: notification._id, pushStatus: 'sending' },
      { $set: { pushStatus: 'disabled' } },
    );
    return;
  }

  const tokens = (recipient.notificationDevices || [])
    .map((device) => device.token)
    .filter(Boolean);
  const messaging = await getFirebaseMessaging();
  if (!tokens.length || !messaging) {
    await Notification.updateOne(
      { _id: notification._id, pushStatus: 'sending' },
      { $set: { pushStatus: 'pending' } },
    );
    return;
  }

  try {
    const result = await messaging.sendEachForMulticast({
      tokens,
      notification: {
        title: TYPE_TITLES[notification.type] || 'YaaroX update',
        body: preferences.previewPrivacy === 'never'
          ? 'Open YaaroX to view your update.'
          : notification.message || 'Open YaaroX to view your update.',
      },
      data: {
        notificationId: notification._id.toString(),
        type: notification.type,
        senderId: toId(notification.fromUserId) || '',
        postId: toId(notification.postId) || '',
        reelId: toId(notification.reelId) || '',
        storyId: toId(notification.storyId) || '',
        groupId: toId(notification.groupId) || '',
        destination: String(notification.data?.destination || ''),
        playSound: preferences.sound === false ? 'false' : 'true',
        vibrate: preferences.vibration === false ? 'false' : 'true',
      },
      android: {
        priority: 'high',
        collapseKey: notification._id.toString(),
        notification: {
          channelId: 'default',
          tag: notification._id.toString(),
          ...(preferences.sound === false ? { sound: null } : { sound: 'default' }),
          ...(preferences.previewPrivacy === 'never' ? { visibility: 'secret' } : { visibility: 'private' }),
          defaultVibrateTimings: preferences.vibration !== false,
        },
      },
      apns: {
        headers: { 'apns-collapse-id': notification._id.toString() },
        payload: {
          aps: {
            ...(preferences.sound === false ? {} : { sound: 'default' }),
            'content-available': 1,
          },
        },
      },
    });

    const invalidTokens = [];
    result.responses.forEach((response, index) => {
      if (
        !response.success &&
        ['messaging/invalid-registration-token', 'messaging/registration-token-not-registered']
          .includes(response.error?.code)
      ) {
        invalidTokens.push(tokens[index]);
      }
    });
    if (invalidTokens.length) {
      await User.updateOne(
        { _id: recipient._id },
        { $pull: { notificationDevices: { token: { $in: invalidTokens } } } },
      );
    }

    await Notification.updateOne(
      { _id: notification._id, pushStatus: 'sending' },
      {
        $set: {
          pushStatus: result.successCount > 0 ? 'delivered' : 'failed',
          pushLastAttemptAt: new Date(),
        },
      },
    );
  } catch (error) {
    console.error('Notification push delivery failed:', error.message);
    await Notification.updateOne(
      { _id: notification._id, pushStatus: 'sending' },
      { $set: { pushStatus: 'pending', pushLastAttemptAt: new Date() } },
    );
  }
};

const dispatchPendingNotification = async (notificationId, recipient) => {
  const notification = await Notification.findOneAndUpdate(
    { _id: notificationId, pushStatus: 'pending' },
    {
      $set: { pushStatus: 'sending', pushLastAttemptAt: new Date() },
      $inc: { pushAttempts: 1 },
    },
    { new: true },
  );
  if (notification) await deliverPush(notification, recipient);
};

export const createNotification = async (input, fromUserId, legacyType, postId = null, reelId = null, message = '') => {
  const payload = typeof input === 'object' && input !== null
    ? { ...input }
    : { userId: input, fromUserId, type: legacyType, postId, reelId, message };
  const type = normalizeNotificationType(payload.type);
  const recipientId = toId(payload.userId);
  const senderId = toId(payload.fromUserId);

  if (!recipientId || !NOTIFICATION_TYPES.includes(type)) {
    throw new TypeError('A valid recipient and notification type are required');
  }
  if (senderId && recipientId === senderId) return null;
  if (!mongoose.isValidObjectId(recipientId) || (senderId && !mongoose.isValidObjectId(senderId))) {
    throw new TypeError('Invalid notification recipient or sender');
  }

  const recipient = await User.findById(recipientId).select('status accountStatus notificationPreferences notificationDevices');
  if (!recipient || recipient.status !== 'active' || recipient.accountStatus === 'deactivated') return null;
  if (senderId) {
    const senderExists = await User.exists({ _id: senderId, status: 'active' });
    if (!senderExists) return null;
  }

  const document = {
    userId: recipientId,
    fromUserId: senderId,
    type,
    postId: payload.postId || null,
    reelId: payload.reelId || null,
    storyId: payload.storyId || null,
    groupId: payload.groupId || null,
    commentId: payload.commentId || null,
    title: payload.title || TYPE_TITLES[type],
    message: payload.message || '',
    data: payload.data || {},
    idempotencyKey: payload.idempotencyKey || undefined,
  };

  let notification;
  try {
    notification = await Notification.create(document);
  } catch (error) {
    if (error?.code !== 11000 || !document.idempotencyKey) throw error;
    return Notification.findOne({ userId: recipientId, idempotencyKey: document.idempotencyKey });
  }

  if (isInAppNotificationEnabled(type, recipient.notificationPreferences)) {
    const unreadCount = await Notification.countDocuments({
      userId: recipientId,
      isRead: false,
      type: { $in: allowedInAppNotificationTypes(recipient.notificationPreferences) },
    });
    writeToUserStreams(recipientId, {
      event: 'notification',
      notification: notification.toObject(),
      unreadCount,
    });
  }
  await dispatchPendingNotification(notification._id, recipient);
  return notification;
};

export const clearFollowRequestNotification = async (recipientId, requesterId) => {
  const notifications = await Notification.find({
    userId: recipientId,
    fromUserId: requesterId,
    type: 'FOLLOW_REQUEST',
  }).select('_id');
  if (notifications.length === 0) return;

  const notificationIds = notifications.map((notification) => notification._id);
  await Notification.deleteMany({ _id: { $in: notificationIds } });

  const recipient = await User.findById(recipientId)
    .select('notificationPreferences');
  const unreadCount = recipient
    ? await Notification.countDocuments({
        userId: recipientId,
        isRead: false,
        type: { $in: allowedInAppNotificationTypes(recipient.notificationPreferences) },
      })
    : 0;

  for (const notificationId of notificationIds) {
    writeToUserStreams(recipientId, {
      event: 'notification_deleted',
      notificationId: notificationId.toString(),
      unreadCount,
    });
  }
};

export const retryPendingPushNotifications = async (limit = 100, userId = null) => {
  const filter = {
    pushStatus: 'pending',
    createdAt: { $gte: new Date(Date.now() - 7 * 24 * 60 * 60 * 1000) },
  };
  if (userId) filter.userId = userId;
  const pending = await Notification.find({
    ...filter,
  })
    .sort({ createdAt: 1 })
    .limit(Math.min(500, Math.max(1, limit)))
    .select('_id userId');

  for (const entry of pending) {
    const recipient = await User.findById(entry.userId)
      .select('status accountStatus notificationPreferences notificationDevices');
    if (!recipient || recipient.status !== 'active' || recipient.accountStatus === 'deactivated') continue;
    await dispatchPendingNotification(entry._id, recipient);
  }
};

export const notificationCategories = CATEGORY_BY_TYPE;
