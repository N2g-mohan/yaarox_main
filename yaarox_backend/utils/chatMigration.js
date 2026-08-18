import mongoose from 'mongoose';
import Message from '../models/Message.js';
import ChatMessage from '../models/ChatMessage.js';

const BATCH_SIZE = 200;
const safeCount = (v) => Number.isFinite(v) ? v : 0;

export const migrateEmbeddedMessagesToChatMessages = async ({
  dryRun = true,
  batchSize = BATCH_SIZE,
  resumeFrom = null,
  limit = null,
} = {}) => {
  const stats = {
    processedConversations: 0,
    processedMessages: 0,
    inserted: 0,
    skipped: 0,
    failed: 0,
    duplicateSkips: 0,
    invalid: 0,
    errors: [],
  };

  const query = resumeFrom ? { _id: { $gte: mongoose.Types.ObjectId.createFromHexString(resumeFrom) } } : {};

  const conversations = await Message.find(query)
    .sort({ _id: 1 })
    .limit(limit || 0 || undefined)
    .lean();

  for (const conversation of conversations) {
    try {
      stats.processedConversations += 1;
      const conversationId = conversation.conversationId;
      const messages = Array.isArray(conversation.messages) ? conversation.messages : [];

      for (const message of messages) {
        try {
          stats.processedMessages += 1;
          const sourceId = message._id?.toString?.() || null;
          if (!sourceId) {
            stats.invalid += 1;
            continue;
          }

          const exists = await ChatMessage.exists({ _id: sourceId });
          if (exists) {
            stats.skipped += 1;
            stats.duplicateSkips += 1;
            continue;
          }

          if (!conversationId || !message.senderId || !message.receiverId || !message.content) {
            stats.invalid += 1;
            continue;
          }

          if (!dryRun) {
            await ChatMessage.create({
              _id: sourceId,
              conversationId,
              senderId: message.senderId,
              receiverId: message.receiverId,
              content: message.content,
              messageType: message.messageType || 'text',
              isRead: !!message.isRead,
              readAt: message.readAt || null,
              createdAt: message.createdAt || new Date(),
              updatedAt: message.updatedAt || message.createdAt || new Date(),
            });
          }

          stats.inserted += 1;
        } catch (error) {
          stats.failed += 1;
          stats.errors.push({
            conversationId,
            messageId: message._id,
            message: error.message,
          });
        }
      }
    } catch (error) {
      stats.failed += 1;
      stats.errors.push({ conversationId: conversation.conversationId, message: error.message });
    }
  }

  return {
    dryRun,
    batchSize,
    totalConversations: safeCount(conversations.length),
    ...stats,
  };
};

export default migrateEmbeddedMessagesToChatMessages;
