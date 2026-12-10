import Message from '../models/Message.js';
import User from '../models/User.js';
import { publishConversationUpdate } from './unreadMessageEvents.js';

const PRESENCE_TIMEOUT_MS = 60000;
const PRESENCE_SWEEP_INTERVAL_MS = 15000;
const activeUsers = new Map();

export const publishUserConversationUpdates = async (userId) => {
  const conversations = await Message.find({
    participants: userId,
    isGroup: { $ne: true },
  })
    .select('conversationId participants')
    .lean();

  const updates = [];
  for (const conversation of conversations) {
    const otherParticipant = conversation.participants.find(
      (participantId) => String(participantId) !== String(userId),
    );
    if (otherParticipant) {
      updates.push(
        publishConversationUpdate(
          String(otherParticipant),
          conversation.conversationId,
        ),
      );
    }
  }
  await Promise.all(updates);
};

const expireUserPresence = async (userId, lastActiveAt) => {
  if (activeUsers.get(userId) !== lastActiveAt) return;
  if (Date.now() - lastActiveAt.getTime() < PRESENCE_TIMEOUT_MS) return;

  activeUsers.delete(userId);
  await User.updateOne(
    { _id: userId },
    { $set: { lastActiveAt } },
  );
  await publishUserConversationUpdates(userId);
};

const presenceSweep = setInterval(() => {
  for (const [userId, lastActiveAt] of activeUsers.entries()) {
    void expireUserPresence(userId, lastActiveAt).catch((error) => {
      console.error('Presence expiration error:', error.message);
    });
  }
}, PRESENCE_SWEEP_INTERVAL_MS);
presenceSweep.unref?.();

export const setUserPresence = async (userId, isActive) => {
  const normalizedUserId = String(userId);
  if (isActive) {
    const lastHeartbeat = activeUsers.get(normalizedUserId);
    const wasOnline =
      lastHeartbeat != null &&
      Date.now() - lastHeartbeat.getTime() < PRESENCE_TIMEOUT_MS;
    activeUsers.set(normalizedUserId, new Date());
    if (!wasOnline) {
      await publishUserConversationUpdates(normalizedUserId);
    }
    return;
  }

  const lastActiveAt = activeUsers.get(normalizedUserId);
  if (!lastActiveAt) return;

  activeUsers.delete(normalizedUserId);
  await User.updateOne(
    { _id: normalizedUserId },
    { $set: { lastActiveAt } },
  );
  await publishUserConversationUpdates(normalizedUserId);
};

export const getUserPresence = (
  userId,
  showActiveStatus,
  storedLastActiveAt,
) => {
  if (!showActiveStatus) {
    return {
      showActiveStatus: false,
      isOnline: false,
      lastActiveAt: null,
    };
  }

  const lastHeartbeat = activeUsers.get(String(userId));
  const isOnline =
    lastHeartbeat != null &&
    Date.now() - lastHeartbeat.getTime() < PRESENCE_TIMEOUT_MS;

  return {
    showActiveStatus: true,
    isOnline,
    lastActiveAt: isOnline
      ? null
      : lastHeartbeat ?? storedLastActiveAt ?? null,
  };
};
