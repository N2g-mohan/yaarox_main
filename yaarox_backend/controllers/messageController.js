import mongoose from 'mongoose';
import path from 'path';
import Message from '../models/Message.js';
import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';
import { isSupportedMessageType, getClientMessageKey, createClientMessageKey, normalizeMessageInput, validateChatMessagePayload, buildConversationId, isParticipantInConversation } from '../utils/chatValidation.js';

const buildLocalUploadUrl = (filePath) => {
  if (!filePath) return null;
  const normalized = filePath.replace(/\\/g, '/');
  const match = normalized.match(/.*(\/uploads\/.*)$/);
  return match ? match[1] : normalized;
};

const isValidObjectId = (id) => mongoose.Types.ObjectId.isValid(id);
const CHAT_PAGE_SIZE = Number(process.env.CHAT_PAGE_SIZE || 30);
const MAX_CHAT_PAGE_SIZE = Number(process.env.MAX_CHAT_PAGE_SIZE || 50);

export const uploadChatMedia = async (req, res) => {
  try {
    const file = req.file;
    if (!file || !file.path) {
      return res.status(400).json({ error: 'Media file is required' });
    }

    const type = String(req.body?.type || 'image').toLowerCase();
    const normalizedType = ['image', 'video'].includes(type) ? type : 'image';
    const mediaId = path.basename(file.path);
    const url = buildLocalUploadUrl(file.path);

    return res.status(201).json({
      success: true,
      message: 'Media uploaded successfully',
      data: {
        type: normalizedType,
        url,
        mediaId,
        fileName: path.basename(file.originalname || file.path),
      },
    });
  } catch (error) {
    console.error('❌ Upload chat media error:', error.message);
    return res.status(500).json({ error: 'Error uploading media' });
  }
};

// ✅ SEND MESSAGE
export const sendMessage = async (req, res) => {
  try {
    const senderId = req.user.id;
    const payload = normalizeMessageInput(req.body || {});
    const { receiverId, content, clientMessageId, messageType, attachment, postId, reelId } = payload;
    const normalizedContent = typeof content === 'string' ? content.trim() : '';
    const hasAttachment = !!(attachment && Object.keys(attachment).length > 0);
    const hasReferenceId = !!(postId || reelId);

    if (!receiverId) {
      return res.status(400).json({ error: 'Receiver ID is required' });
    }

    if (!isValidObjectId(receiverId)) {
      return res.status(400).json({ error: 'Invalid receiverId' });
    }

    if (senderId === receiverId) {
      return res.status(400).json({ error: 'Sender and receiver cannot be the same user' });
    }

    const validationResult = validateChatMessagePayload({
      receiverId,
      content,
      messageType,
      attachment,
      postId,
      reelId,
    });

    if (!validationResult.valid) {
      return res.status(400).json({ error: validationResult.error });
    }

    if (normalizedContent.length > 10000) {
      return res.status(400).json({ error: 'Message content exceeds maximum length' });
    }

    // Check if receiver exists
    const receiver = await User.findById(receiverId);
    if (!receiver) {
      return res.status(404).json({ error: 'Receiver not found' });
    }

    if (messageType === 'feature_request' &&
        !['moderator', 'admin', 'super_admin'].includes(receiver.role)) {
      return res.status(403).json({ error: 'Feature requests can only be sent to the YaaroX developer team' });
    }

    const conversationId = buildConversationId(senderId, receiverId);
    const generatedClientMessageId = createClientMessageKey('chat', senderId);
    const idempotencyKey = getClientMessageKey(clientMessageId || '', generatedClientMessageId);

    console.log('[chat send] stage 1: send method called', { senderId, receiverId, messageType, contentLength: normalizedContent.length });
    console.log('[chat send] stage 2: payload normalized', { receiverId, messageType, hasAttachment, hasReferenceId, content: normalizedContent.slice(0, 200) });

    if (idempotencyKey) {
      const existingChatMessage = await ChatMessage.findOne({
        conversationId,
        senderId,
        clientMessageId: idempotencyKey,
      });
      if (existingChatMessage) {
        return res.status(200).json({
          success: true,
          message: 'Message already sent',
          data: {
            _id: existingChatMessage._id,
            senderId: existingChatMessage.senderId,
            receiverId: existingChatMessage.receiverId,
            content: existingChatMessage.content,
            messageType: existingChatMessage.messageType,
            attachment: existingChatMessage.attachment || undefined,
            postId: existingChatMessage.postId || undefined,
            reelId: existingChatMessage.reelId || undefined,
            isRead: existingChatMessage.isRead,
            createdAt: existingChatMessage.createdAt,
            clientMessageId: existingChatMessage.clientMessageId,
          },
        });
      }
    }

    const lastMessageText = normalizedContent || attachment?.name || attachment?.caption || (messageType === 'post' ? 'Post shared' : messageType === 'reel' ? 'Reel shared' : messageType === 'sticker' ? 'Sticker' : messageType);
    const messageId = new mongoose.Types.ObjectId();
    const messageEntry = {
      _id: messageId,
      clientMessageId: idempotencyKey || undefined,
      senderId,
      receiverId,
      content: normalizedContent,
      messageType,
      attachment: attachment || undefined,
      postId: postId || attachment?.postId || undefined,
      reelId: reelId || attachment?.reelId || undefined,
      isRead: false,
      createdAt: new Date(),
    };

    const chatMessageDoc = new ChatMessage({
      conversationId,
      clientMessageId: idempotencyKey || undefined,
      senderId,
      receiverId,
      content: normalizedContent,
      messageType,
      attachment: attachment || undefined,
      postId: postId || attachment?.postId || undefined,
      reelId: reelId || attachment?.reelId || undefined,
    });

    await Message.findOneAndUpdate(
      { conversationId },
      {
        $setOnInsert: {
          conversationId,
          participants: [senderId, receiverId],
        },
        $set: {
          lastMessage: lastMessageText,
          lastMessageType: messageType,
          lastMessageTime: new Date(),
          updatedAt: new Date(),
        },
      },
      { new: true, upsert: true }
    );

    console.log('[chat send] stage 6: message ID prepared', { messageId: String(messageId), clientMessageId: idempotencyKey, conversationId });

    try {
      await chatMessageDoc.save();
      console.log('[chat send] stage 7: message persisted', { messageId: String(messageId), conversationId, messageType });
    } catch (err) {
      if (err?.code === 11000) {
        return res.status(200).json({
          success: true,
          message: 'Message already sent',
          data: messageEntry,
        });
      }
      throw err;
    }

    console.log('✅ Message added to conversation', conversationId);
    console.log('[chat send] stage 8: backend response ready', { messageId: String(messageId), clientMessageId: idempotencyKey, conversationId, status: 201 });

    res.status(201).json({
      success: true,
      message: 'Message sent successfully',
      data: messageEntry,
    });
  } catch (error) {
    console.error('❌ Send message error:', error.message);
    res.status(500).json({ error: 'Error sending message' });
  }
};

// ✅ GET CONVERSATION (messages between two users)
export const getConversation = async (req, res) => {
  try {
    const userId = req.user.id;
    const { otherUserId } = req.params;
    if (!otherUserId) return res.status(400).json({ error: 'otherUserId is required' });
    if (!isValidObjectId(otherUserId)) return res.status(400).json({ error: 'Invalid otherUserId' });

    const conversationId = buildConversationId(userId, otherUserId);
    const conversation = await Message.findOne({ conversationId });
    const currentUser = await User.findById(userId).select(
      'chatAutoDelete chatAutoDeleteMinutes',
    );
    const otherUser = await User.findById(otherUserId).select('chatScreenshotProtection chatSeenStatus chatAutoDelete');
    const chatSecurity = {
      chatScreenshotProtection: otherUser?.chatScreenshotProtection ?? false,
      chatSeenStatus: otherUser?.chatSeenStatus ?? true,
      chatAutoDelete: otherUser?.chatAutoDelete ?? false,
    };
    const readReceiptVisible = otherUser?.chatSeenStatus ?? true;

    if (!conversation) {
      return res.status(200).json({
        success: true,
        messages: [],
        hasMore: false,
        nextCursor: null,
        chatSecurity,
      });
    }

    if (!isParticipantInConversation(userId, conversation.participants)) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    if (currentUser?.chatAutoDelete && currentUser.chatAutoDeleteMinutes) {
      const expiresBefore = new Date(
        Date.now() - currentUser.chatAutoDeleteMinutes * 60 * 1000,
      );
      await ChatMessage.deleteMany({
        conversationId,
        createdAt: { $lt: expiresBefore },
      });
    }

    const limit = Math.min(parseInt(req.query.limit, 10) || CHAT_PAGE_SIZE, MAX_CHAT_PAGE_SIZE);
    const before = req.query.before;
    const q = { conversationId };

    if (before) {
      const cursorDate = new Date(before);
      if (Number.isNaN(cursorDate.getTime())) {
        return res.status(400).json({ error: 'Invalid cursor' });
      }
      q.createdAt = { $lt: cursorDate };
    }

    const messages = await ChatMessage.find(q)
      .sort({ createdAt: 1, _id: 1 })
      .limit(limit + 1)
      .populate('senderId', 'username email profilePicture')
      .populate('receiverId', 'username email profilePicture');

    const hasMore = messages.length > limit;
    const pageMessages = hasMore ? messages.slice(0, limit) : messages;
    const nextCursor = hasMore ? pageMessages[pageMessages.length - 1]?.createdAt?.toISOString?.() || null : null;

    const sanitizedMessages = pageMessages.map((message) => {
      const payload = message.toObject();
      const senderId = String(payload.senderId?._id ?? payload.senderId ?? '');
      if (!readReceiptVisible && senderId === userId) {
        payload.isRead = false;
        payload.readAt = null;
      }
      return payload;
    });

    return res.status(200).json({
      success: true,
      messages: sanitizedMessages,
      nextCursor,
      hasMore,
      chatSecurity,
    });
  } catch (error) {
    console.error('❌ Get conversation error:', error.message);
    res.status(500).json({ error: 'Error fetching messages' });
  }
};

// ✅ GET ALL CONVERSATIONS (all users user has chatted with)
export const getAllConversations = async (req, res) => {
  try {
    const userId = req.user.id;
    const userObjectId = new mongoose.Types.ObjectId(userId);

    const conversations = await Message.find({
      participants: userObjectId,
    })
      .sort({ lastMessageTime: -1, updatedAt: -1 })
      .populate('participants', 'username email profilePicture role chatSeenStatus');

    const formatted = await Promise.all(conversations.map(async (conversation) => {
      const other = conversation.participants.find(
        (participant) => participant._id.toString() !== userId,
      );

      const unreadCount = await ChatMessage.countDocuments({
        conversationId: conversation.conversationId,
        receiverId: userId,
        isRead: false,
      });

      const senderObjectId = new mongoose.Types.ObjectId(userId);
      const receiverObjectId = other?._id;

      const lastSeenMessage = await ChatMessage.findOne({
        conversationId: conversation.conversationId,
        senderId: senderObjectId,
        receiverId: receiverObjectId,
        isRead: true,
      })
        .sort({ readAt: -1, createdAt: -1 })
        .select('readAt')
        .lean();

      const isDeveloperParticipant = ['moderator', 'admin', 'super_admin'].includes(
        other?.role?.toString().toLowerCase() ?? ''
      );

      return {
        conversationId: conversation.conversationId,
        userId: other?._id.toString() ?? '',
        username: isDeveloperParticipant ? 'YaaroX Developer' : other?.username ?? 'Unknown User',
        email: other?.email ?? '',
        profilePicture: isDeveloperParticipant ? '' : other?.profilePicture ?? '',
        role: other?.role ?? '',
        chatSeenStatus: other?.chatSeenStatus ?? true,
        lastSeenAt: lastSeenMessage?.readAt ?? null,
        lastMessage: conversation.lastMessage ?? '',
        lastMessageType: conversation.lastMessageType ?? 'text',
        lastMessageTime: conversation.lastMessageTime,
        unreadCount,
      };
    }));

    console.log('✅ Fetched', conversations.length, 'conversations');

    res.status(200).json({
      success: true,
      conversations: formatted,
    });
  } catch (error) {
    console.error('❌ Get conversations error:', error.message);
    res.status(500).json({ error: 'Error fetching conversations' });
  }
};

// ✅ DELETE CONVERSATION
export const deleteConversation = async (req, res) => {
  try {
    const userId = req.user.id;
    const { otherUserId } = req.params;
    const clearMessages = String(req.query.clearMessages || 'false') === 'true';

    if (!otherUserId) {
      return res.status(400).json({ error: 'Other user ID is required' });
    }

    if (!isValidObjectId(otherUserId)) {
      return res.status(400).json({ error: 'Invalid otherUserId' });
    }

    const conversationId = buildConversationId(userId, otherUserId);
    const conversation = await Message.findOne({ conversationId });
    if (!conversation) {
      return res.status(404).json({ error: 'Conversation not found' });
    }

    if (!isParticipantInConversation(userId, conversation.participants)) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    const deleted = clearMessages
      ? await ChatMessage.deleteMany({ conversationId })
      : { deletedCount: 0 };

    await Message.findOneAndDelete({ conversationId });

    console.log(
      clearMessages
        ? `✅ Deleted conversation list and messages between ${userId} and ${otherUserId}`
        : `✅ Deleted conversation list only between ${userId} and ${otherUserId}`,
    );

    res.status(200).json({
      success: true,
      deletedCount: deleted.deletedCount ?? 0,
      clearMessages,
      message: clearMessages
        ? 'Chat list and messages cleared successfully'
        : 'Chat list removed successfully',
    });
  } catch (error) {
    console.error('❌ Delete conversation error:', error.message);
    res.status(500).json({ error: 'Error deleting conversation' });
  }
};

// ✅ DELETE MESSAGE
export const deleteMessage = async (req, res) => {
  try {
    const userId = req.user.id;
    const { messageId } = req.params;
    if (!messageId) return res.status(400).json({ error: 'messageId is required' });
    if (!isValidObjectId(messageId)) return res.status(400).json({ error: 'Invalid messageId' });

    const chatMessage = await ChatMessage.findById(messageId);
    if (!chatMessage) {
      return res.status(404).json({ error: 'Message not found' });
    }

    const conversation = await Message.findOne({ conversationId: chatMessage.conversationId });
    if (!conversation) {
      return res.status(404).json({ error: 'Conversation not found' });
    }

    if (!isParticipantInConversation(userId, conversation.participants)) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    if (chatMessage.senderId.toString() !== userId) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    await ChatMessage.deleteOne({ _id: messageId, senderId: userId });

    const latestMessage = await ChatMessage.findOne({ conversationId: chatMessage.conversationId }).sort({ createdAt: -1, _id: -1 });
    await Message.findOneAndUpdate(
      { conversationId: chatMessage.conversationId },
      {
        $set: {
          lastMessage: latestMessage?.content || '',
          lastMessageType: latestMessage?.messageType || 'text',
          lastMessageTime: latestMessage?.createdAt || new Date(),
          updatedAt: new Date(),
        },
      }
    );

    console.log('✅ Message deleted:', messageId);

    res.status(200).json({ success: true, message: 'Message deleted successfully' });
  } catch (error) {
    console.error('❌ Delete message error:', error.message);
    res.status(500).json({ error: 'Error deleting message' });
  }
};

// ✅ MARK MESSAGE AS READ
export const markAsRead = async (req, res) => {
  try {
    const { messageId } = req.params;
    const userId = req.user.id;
    if (!messageId) return res.status(400).json({ error: 'messageId is required' });
    if (!isValidObjectId(messageId)) return res.status(400).json({ error: 'Invalid messageId' });

    const chatMessage = await ChatMessage.findById(messageId);
    if (!chatMessage) return res.status(404).json({ error: 'Message not found' });

    const conversation = await Message.findOne({ conversationId: chatMessage.conversationId });
    if (!conversation) return res.status(404).json({ error: 'Conversation not found' });
    if (!isParticipantInConversation(userId, conversation.participants)) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    if (chatMessage.receiverId.toString() !== userId) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    await ChatMessage.updateOne(
      { _id: messageId },
      { $set: { isRead: true, readAt: new Date() } }
    );

    console.log('✅ Message marked as read:', messageId);

    res.status(200).json({ success: true, message: 'Message marked as read' });
  } catch (error) {
    console.error('❌ Mark read error:', error.message);
    res.status(500).json({ error: 'Error marking message as read' });
  }
};
