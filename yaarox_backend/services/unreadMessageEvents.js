import ChatMessage from '../models/ChatMessage.js';
import Message from '../models/Message.js';
import User from '../models/User.js';

const clientsByUserId = new Map();
const HEARTBEAT_INTERVAL_MS = 20000;

export const getUnreadMessageStatusForUser = async (userId) => {
  const user = await User.findById(userId).select('messageInboxViewedAt').lean();
  const query = {
    receiverId: userId,
    isRead: false,
  };

  const unreadCount = await ChatMessage.countDocuments(query);
  const groups = await Message.find({ isGroup: true, participants: userId })
    .select('conversationId groupMembers')
    .lean();
  const groupUnreadCounts = await Promise.all(groups.map(async (group) => {
    const membership = group.groupMembers?.find((member) => member.userId.toString() === userId.toString());
    if (!membership) return 0;
    return ChatMessage.countDocuments({
      conversationId: group.conversationId,
      senderId: { $ne: userId },
      createdAt: { $gt: membership.lastReadAt ?? new Date(0) },
    });
  }));
  const totalUnreadCount = unreadCount + groupUnreadCounts.reduce((total, count) => total + count, 0);
  return {
    unreadCount: totalUnreadCount,
    viewedAt: user?.messageInboxViewedAt?.toISOString() ?? null,
  };
};

const writeUnreadCount = (response, unreadStatus) => {
  if (response.writableEnded || response.destroyed) return;
  response.write(
    `event: unread-count\ndata: ${JSON.stringify(unreadStatus)}\n\n`,
  );
};

const writeConversationUpdate = (response, conversationId) => {
  if (response.writableEnded || response.destroyed) return;
  response.write(
    `event: conversation-updated\ndata: ${JSON.stringify({ conversationId })}\n\n`,
  );
};

const writeGroupTyping = (response, payload) => {
  if (response.writableEnded || response.destroyed) return;
  response.write(`event: group-typing\ndata: ${JSON.stringify(payload)}\n\n`);
};

const writeConversationTyping = (response, payload) => {
  if (response.writableEnded || response.destroyed) return;
  response.write(
    `event: conversation-typing\ndata: ${JSON.stringify(payload)}\n\n`,
  );
};

export const subscribeToUnreadMessageEvents = (userId, response) => {
  const normalizedUserId = userId.toString();
  const clients = clientsByUserId.get(normalizedUserId) ?? new Set();
  clients.add(response);
  clientsByUserId.set(normalizedUserId, clients);

  const heartbeat = setInterval(() => {
    if (!response.writableEnded && !response.destroyed) {
      response.write(': keep-alive\n\n');
    }
  }, HEARTBEAT_INTERVAL_MS);
  heartbeat.unref?.();

  return () => {
    clearInterval(heartbeat);
    clients.delete(response);
    if (clients.size === 0) {
      clientsByUserId.delete(normalizedUserId);
    }
  };
};

export const sendInitialUnreadMessageCount = async (userId, response) => {
  const unreadStatus = await getUnreadMessageStatusForUser(userId);
  writeUnreadCount(response, unreadStatus);
};

export const publishUnreadMessageCount = async (userId) => {
  const normalizedUserId = userId.toString();
  const clients = clientsByUserId.get(normalizedUserId);
  if (!clients?.size) return;

  const unreadStatus = await getUnreadMessageStatusForUser(userId);
  for (const response of clients) {
    writeUnreadCount(response, unreadStatus);
  }
};

export const publishConversationUpdate = (userId, conversationId) => {
  const clients = clientsByUserId.get(userId.toString());
  for (const response of clients ?? []) {
    writeConversationUpdate(response, conversationId);
  }
};

export const publishGroupTyping = (participantIds, payload) => {
  for (const participantId of participantIds ?? []) {
    if (participantId.toString() === payload.userId) continue;
    const clients = clientsByUserId.get(participantId.toString());
    for (const response of clients ?? []) {
      writeGroupTyping(response, payload);
    }
  }
};

export const publishConversationTyping = (userId, payload) => {
  const clients = clientsByUserId.get(userId.toString());
  for (const response of clients ?? []) {
    writeConversationTyping(response, payload);
  }
};

export const acknowledgeMessageInbox = async (userId) => {
  const viewedAt = new Date();
  await User.updateOne(
    { _id: userId },
    { $set: { messageInboxViewedAt: viewedAt } },
  );

  const unreadStatus = await getUnreadMessageStatusForUser(userId);
  const clients = clientsByUserId.get(userId.toString());
  for (const response of clients ?? []) {
    writeUnreadCount(response, unreadStatus);
  }

  return unreadStatus;
};
