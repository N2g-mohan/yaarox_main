import mongoose from 'mongoose';
import path from 'path';
import Message from '../models/Message.js';
import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';
import { mediaConfig } from '../config/media.js';
import { mediaStorage } from '../services/mediaStorage.js';
import { isCloudinaryConfigured } from '../services/cloudinaryService.js';
import {
  acknowledgeMessageInbox,
  getUnreadMessageStatusForUser,
  publishConversationUpdate,
  publishUnreadMessageCount,
  sendInitialUnreadMessageCount,
  subscribeToUnreadMessageEvents,
} from '../services/unreadMessageEvents.js';
import { isSupportedMessageType, getClientMessageKey, createClientMessageKey, normalizeMessageInput, validateChatMessagePayload, buildConversationId, isParticipantInConversation } from '../utils/chatValidation.js';

const isValidObjectId = (id) => mongoose.Types.ObjectId.isValid(id);
const CHAT_PAGE_SIZE = Number(process.env.CHAT_PAGE_SIZE || 30);
const MAX_CHAT_PAGE_SIZE = Number(process.env.MAX_CHAT_PAGE_SIZE || 50);

const getConversationPrivacy = (conversation, userId, otherUserId) => {
  const requesterId = conversation?.sharedHideRequestedBy?.toString?.() ?? null;
  const requestStatus = conversation?.sharedHideRequestStatus ?? 'none';
  const isSharedHidden = requestStatus === 'approved';
  const isHiddenForCurrentUser =
    isSharedHidden ||
    (conversation?.hiddenBy ?? []).some((hiddenUserId) =>
      hiddenUserId.toString() === userId
    );

  return {
    isHiddenForCurrentUser,
    isSharedHidden,
    sharedHideRequestStatus: requestStatus,
    sharedHideRequestedBy: requesterId,
    canRespondToSharedHideRequest:
      requestStatus === 'pending' && requesterId === otherUserId,
    canUnhide:
      (isSharedHidden && requesterId === userId) ||
      (!isSharedHidden &&
        (conversation?.hiddenBy ?? []).some((hiddenUserId) =>
          hiddenUserId.toString() === userId
        )),
  };
};

const getMessagePreview = ({ content, attachment, messageType }) => {
  const normalizedContent = typeof content === 'string' ? content.trim() : '';
  const normalizedType = String(messageType || 'text').toLowerCase();
  return normalizedContent
    || attachment?.name
    || attachment?.caption
    || (normalizedType === 'post'
      ? 'Post shared'
      : normalizedType === 'reel'
        ? 'Reel shared'
        : normalizedType === 'sticker'
          ? 'Sticker'
            : normalizedType === 'audio'
              ? 'Voice message'
          : normalizedType);
};

export const uploadChatMedia = async (req, res) => {
  try {
    const file = req.file;
    if (!file?.buffer) {
      return res.status(400).json({ error: 'Media file is required' });
    }

    const type = String(req.body?.type || 'image').toLowerCase();
    if (!['image', 'video', 'audio'].includes(type)) {
      return res.status(400).json({ error: 'Media type must be image, video, or audio' });
    }
    if (mediaConfig.storageProvider !== 'cloudinary' || !isCloudinaryConfigured) {
      return res.status(503).json({ error: 'Chat media storage is not configured' });
    }

    const storageKey = `chat/${req.user.id}/${new mongoose.Types.ObjectId().toString()}`;
    const storedMedia = await mediaStorage.upload(null, {
      storageKey,
      resourceType: type,
      folder: 'yaarox/chat',
      file,
    });
    if (!storedMedia.url) {
      return res.status(503).json({ error: 'Chat media storage did not return a URL' });
    }

    return res.status(201).json({
      success: true,
      message: 'Media uploaded successfully',
      data: {
        type,
        url: storedMedia.url,
        mediaId: storedMedia.publicId || storedMedia.storageKey || storageKey,
        fileName: path.basename(file.originalname || 'media'),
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
    const receiver = await User.findById(receiverId)
      .setOptions({ includeDeactivatedAccounts: true })
      .select('accountStatus role');
    if (!receiver) {
      return res.status(404).json({ error: 'Receiver not found' });
    }
    if (receiver.accountStatus === 'deactivated') {
      return res.status(403).json({
        code: 'ACCOUNT_DEACTIVATED',
        error: 'This account is currently deactivated. New messages are unavailable.',
      });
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

    const lastMessageText = getMessagePreview({
      content: normalizedContent,
      attachment,
      messageType,
    });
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
    await publishUnreadMessageCount(receiverId);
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
    const otherUser = await User.findById(otherUserId)
      .setOptions({ includeDeactivatedAccounts: true })
      .select('accountStatus chatScreenshotProtection chatSeenStatus chatAutoDelete');
    const chatSecurity = {
      chatScreenshotProtection: otherUser?.chatScreenshotProtection ?? false,
      chatSeenStatus: otherUser?.chatSeenStatus ?? true,
      chatAutoDelete: otherUser?.chatAutoDelete ?? false,
      isDeactivated: otherUser?.accountStatus === 'deactivated',
    };
    const readReceiptVisible = otherUser?.chatSeenStatus ?? true;

    if (!conversation) {
      return res.status(200).json({
        success: true,
        messages: [],
        hasMore: false,
        nextCursor: null,
        chatSecurity,
        conversationPrivacy: getConversationPrivacy(null, userId, otherUserId),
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

    const readAt = new Date();
    const readResult = await ChatMessage.updateMany(
      { conversationId, receiverId: userId, isRead: false },
      { $set: { isRead: true, readAt } },
    );
    if (readResult.modifiedCount > 0) {
      await Promise.all([
        publishUnreadMessageCount(userId),
        publishConversationUpdate(otherUserId, conversationId),
      ]);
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
      .populate({
        path: 'senderId',
        select: 'username email profilePicture accountStatus',
        options: { includeDeactivatedAccounts: true },
      })
      .populate({
        path: 'receiverId',
        select: 'username email profilePicture accountStatus',
        options: { includeDeactivatedAccounts: true },
      });

    const hasMore = messages.length > limit;
    const pageMessages = hasMore ? messages.slice(0, limit) : messages;
    const nextCursor = hasMore ? pageMessages[pageMessages.length - 1]?.createdAt?.toISOString?.() || null : null;

    const sanitizedMessages = pageMessages.map((message) => {
      const payload = message.toObject();
      const senderId = String(payload.senderId?._id ?? payload.senderId ?? '');
      for (const field of ['senderId', 'receiverId']) {
        if (payload[field]?.accountStatus === 'deactivated') {
          payload[field] = {
            _id: payload[field]._id,
            username: 'Deactivated Account',
            email: '',
            profilePicture: null,
            isDeactivated: true,
          };
        }
      }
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
      conversationPrivacy: getConversationPrivacy(
        conversation,
        userId,
        otherUserId,
      ),
    });
  } catch (error) {
    console.error('❌ Get conversation error:', error.message);
    res.status(500).json({ error: 'Error fetching messages' });
  }
};

export const updateConversationPrivacy = async (req, res) => {
  try {
    const userId = req.user.id;
    const { otherUserId } = req.params;
    const action = String(req.body?.action ?? '');

    if (!isValidObjectId(otherUserId) || userId === otherUserId) {
      return res.status(400).json({ error: 'Invalid conversation participant' });
    }

    const conversationId = buildConversationId(userId, otherUserId);
    const conversation = await Message.findOne({ conversationId });
    if (!conversation) {
      return res.status(404).json({ error: 'Conversation not found' });
    }
    if (!isParticipantInConversation(userId, conversation.participants)) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    let updatedConversation;
    const requestStatus = conversation.sharedHideRequestStatus ?? 'none';
    const requesterId = conversation.sharedHideRequestedBy?.toString?.() ?? null;
    const respondedAt = new Date();

    switch (action) {
      case 'hide_for_me':
        updatedConversation = await Message.findOneAndUpdate(
          { conversationId },
          { $addToSet: { hiddenBy: userId } },
          { new: true, runValidators: true },
        );
        break;
      case 'request_shared_hide':
        if (requestStatus === 'approved') {
          return res.status(409).json({ error: 'Chat is already hidden for both users' });
        }
        if (requestStatus === 'pending') {
          if (requesterId !== userId) {
            return res.status(409).json({ error: 'A shared hide request is already awaiting your response' });
          }
          updatedConversation = conversation;
          break;
        }
        updatedConversation = await Message.findOneAndUpdate(
          {
            conversationId,
            sharedHideRequestStatus: { $in: ['none', 'rejected', null] },
          },
          {
            $addToSet: { hiddenBy: userId },
            $set: {
              sharedHideRequestedBy: userId,
              sharedHideRequestStatus: 'pending',
              sharedHideRespondedAt: null,
            },
          },
          { new: true, runValidators: true },
        );
        if (!updatedConversation) {
          return res.status(409).json({
            error: 'Conversation privacy state changed; refresh and try again',
          });
        }
        break;
      case 'approve_shared_hide':
      case 'reject_shared_hide': {
        if (requestStatus !== 'pending' || requesterId !== otherUserId) {
          return res.status(409).json({ error: 'No pending shared hide request to respond to' });
        }
        updatedConversation = await Message.findOneAndUpdate(
          {
            conversationId,
            sharedHideRequestStatus: 'pending',
            sharedHideRequestedBy: otherUserId,
          },
          {
            $set: {
              sharedHideRequestStatus:
                action === 'approve_shared_hide' ? 'approved' : 'rejected',
              sharedHideRespondedAt: respondedAt,
            },
          },
          { new: true, runValidators: true },
        );
        break;
      }
      case 'unhide_for_me':
        if (requestStatus === 'approved') {
          if (requesterId !== userId) {
            return res.status(403).json({
              error: 'Only the user who requested shared hiding can unhide this chat',
            });
          }
          updatedConversation = await Message.findOneAndUpdate(
            {
              conversationId,
              sharedHideRequestStatus: 'approved',
              sharedHideRequestedBy: userId,
            },
            {
              $pull: { hiddenBy: userId },
              $set: {
                sharedHideRequestedBy: null,
                sharedHideRequestStatus: 'none',
                sharedHideRespondedAt: null,
              },
            },
            { new: true, runValidators: true },
          );
          break;
        }
        updatedConversation = requestStatus === 'pending' && requesterId === userId
          ? await Message.findOneAndUpdate(
              {
                conversationId,
                sharedHideRequestStatus: 'pending',
                sharedHideRequestedBy: userId,
              },
              {
                $pull: { hiddenBy: userId },
                $set: {
                  sharedHideRequestedBy: null,
                  sharedHideRequestStatus: 'none',
                  sharedHideRespondedAt: null,
                },
              },
              { new: true, runValidators: true },
            )
          : await Message.findOneAndUpdate(
              { conversationId },
              { $pull: { hiddenBy: userId } },
              { new: true, runValidators: true },
            );
        break;
      default:
        return res.status(400).json({ error: 'Unsupported conversation privacy action' });
    }

    if (!updatedConversation) {
      return res.status(409).json({ error: 'Conversation privacy state changed; refresh and try again' });
    }

    await Promise.all([
      publishConversationUpdate(userId, conversationId),
      publishConversationUpdate(otherUserId, conversationId),
    ]);

    return res.status(200).json({
      success: true,
      conversationPrivacy: getConversationPrivacy(
        updatedConversation,
        userId,
        otherUserId,
      ),
    });
  } catch (error) {
    console.error('❌ Update conversation privacy error:', error.message);
    return res.status(500).json({ error: 'Error updating conversation privacy' });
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
      .populate({
        path: 'participants',
        select: 'username email profilePicture role chatSeenStatus accountStatus',
        options: { includeDeactivatedAccounts: true },
      });

    const formatted = await Promise.all(conversations.map(async (conversation) => {
      if (conversation.isGroup) {
        const membership = conversation.groupMembers?.find(
          (member) => String(member.userId?._id ?? member.userId) === userId,
        );
        const unreadCount = membership
          ? await ChatMessage.countDocuments({
              conversationId: conversation.conversationId,
              senderId: { $ne: userId },
              createdAt: { $gt: membership.lastReadAt ?? new Date(0) },
            })
          : 0;
        const latestMessage = await ChatMessage.findOne({
          conversationId: conversation.conversationId,
        })
          .sort({ createdAt: -1, _id: -1 })
          .select('senderId isRead readAt createdAt updatedAt')
          .lean();
        return {
          conversationId: conversation.conversationId,
          groupId: conversation._id.toString(),
          userId: conversation._id.toString(),
          username: conversation.groupName,
          profilePicture: conversation.groupImage ?? '',
          isGroup: true,
          memberCount: conversation.groupMembers?.length ?? conversation.participants.length,
          myGroupRole: membership?.role ?? 'member',
          groupMembers: conversation.groupMembers ?? [],
          unreadCount,
          lastMessage: conversation.lastMessage ?? '',
          lastMessageType: conversation.lastMessageType ?? 'text',
          lastMessageTime: conversation.lastMessageTime,
          lastMessageStatus: latestMessage?.senderId?.toString() === userId
            ? latestMessage.readBy?.length > 1 ? 'seen' : 'sent'
            : null,
          lastMessageStatusAt: latestMessage?.createdAt ?? null,
          isHiddenForCurrentUser: false,
          isSharedHidden: false,
          sharedHideRequestStatus: 'none',
        };
      }
      const other = conversation.participants.find(
        (participant) => participant._id.toString() !== userId,
      );

      const unreadCount = await ChatMessage.countDocuments({
        conversationId: conversation.conversationId,
        receiverId: userId,
        isRead: false,
      });

      const latestMessage = await ChatMessage.findOne({
        conversationId: conversation.conversationId,
      })
        .sort({ createdAt: -1, _id: -1 })
        .select('senderId isRead readAt createdAt updatedAt readBy')
        .lean();
      const lastMessageIsFromCurrentUser =
        latestMessage?.senderId.toString() === userId;
      const lastMessageWasSeen =
        lastMessageIsFromCurrentUser &&
        latestMessage.isRead &&
        (other?.chatSeenStatus ?? true);
      const lastMessageReadAt =
        latestMessage?.readAt ?? latestMessage?.updatedAt ?? latestMessage?.createdAt;
      const lastMessageStatus = lastMessageIsFromCurrentUser
        ? lastMessageWasSeen
          ? 'seen'
          : 'sent'
        : null;
      const lastMessageStatusAt = lastMessageIsFromCurrentUser
        ? lastMessageWasSeen
          ? lastMessageReadAt
          : latestMessage.createdAt
        : null;
      const lastSeenAt = latestMessage
        && lastMessageWasSeen
          ? lastMessageReadAt
          : null;

      const isDeveloperParticipant = ['moderator', 'admin', 'super_admin'].includes(
        other?.role?.toString().toLowerCase() ?? ''
      );
      const isDeactivated = other?.accountStatus === 'deactivated';
      const privacy = getConversationPrivacy(
        conversation,
        userId,
        other?._id.toString() ?? '',
      );

      return {
        conversationId: conversation.conversationId,
        userId: other?._id.toString() ?? '',
        username: isDeactivated
          ? 'Deactivated Account'
          : isDeveloperParticipant
            ? 'YaaroX Developer'
            : other?.username ?? 'Unknown User',
        email: isDeactivated ? '' : other?.email ?? '',
        profilePicture: isDeactivated || isDeveloperParticipant
          ? ''
          : other?.profilePicture ?? '',
        role: other?.role ?? '',
        isDeactivated,
        chatSeenStatus: other?.chatSeenStatus ?? true,
        lastSeenAt: lastSeenAt ?? null,
        lastMessageStatus,
        lastMessageStatusAt,
        lastMessage: conversation.lastMessage ?? '',
        lastMessageType: conversation.lastMessageType ?? 'text',
        lastMessageTime: conversation.lastMessageTime,
        unreadCount,
        ...privacy,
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
          lastMessage: latestMessage ? getMessagePreview(latestMessage) : '',
          lastMessageType: latestMessage?.messageType || 'text',
          lastMessageTime: latestMessage?.createdAt ?? null,
          updatedAt: new Date(),
        },
      }
    );

    await Promise.all([
      ...conversation.participants.map((participantId) =>
        publishConversationUpdate(participantId, chatMessage.conversationId),
      ),
      publishUnreadMessageCount(chatMessage.receiverId),
    ]);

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

    const readAt = new Date();
    const readResult = await ChatMessage.updateOne(
      { _id: messageId, receiverId: userId, isRead: false },
      { $set: { isRead: true, readAt } },
    );
    if (readResult.modifiedCount > 0) {
      await Promise.all([
        publishUnreadMessageCount(userId),
        publishConversationUpdate(chatMessage.senderId, chatMessage.conversationId),
      ]);
    }

    console.log('✅ Message marked as read:', messageId);

    res.status(200).json({ success: true, message: 'Message marked as read' });
  } catch (error) {
    console.error('❌ Mark read error:', error.message);
    res.status(500).json({ error: 'Error marking message as read' });
  }
};

export const getUnreadMessageCount = async (req, res) => {
  try {
    const unreadStatus = await getUnreadMessageStatusForUser(req.user.id);
    return res.status(200).json({ success: true, ...unreadStatus });
  } catch (error) {
    console.error('❌ Get unread message count error:', error.message);
    return res.status(500).json({ error: 'Error fetching unread message count' });
  }
};

export const acknowledgeUnreadMessageInbox = async (req, res) => {
  try {
    const unreadStatus = await acknowledgeMessageInbox(req.user.id);
    return res.status(200).json({ success: true, ...unreadStatus });
  } catch (error) {
    console.error('❌ Acknowledge message inbox error:', error.message);
    return res.status(500).json({ error: 'Error acknowledging message inbox' });
  }
};

export const streamUnreadMessageCount = async (req, res) => {
  res.set({
    'Content-Type': 'text/event-stream',
    'Cache-Control': 'no-cache, no-transform',
    Connection: 'keep-alive',
    'X-Accel-Buffering': 'no',
  });
  res.flushHeaders();

  const unsubscribe = subscribeToUnreadMessageEvents(req.user.id, res);
  res.on('close', unsubscribe);

  try {
    await sendInitialUnreadMessageCount(req.user.id, res);
  } catch (error) {
    console.error('❌ Unread message stream error:', error.message);
    unsubscribe();
    res.end();
  }
};
