import mongoose from 'mongoose';
import crypto from 'crypto';

export const allowedMessageTypes = ['text', 'image', 'video', 'audio', 'file', 'post', 'reel', 'profile', 'sticker', 'feature_request'];

export const isValidObjectId = (id) => {
  if (!id || typeof id !== 'string') return false;
  return mongoose.Types.ObjectId.isValid(id);
};

export const isSupportedMessageType = (messageType) => {
  return !!messageType && allowedMessageTypes.includes(String(messageType).toLowerCase());
};

export const buildConversationId = (userA, userB) => {
  const a = String(userA || '').trim();
  const b = String(userB || '').trim();
  if (!a || !b) return '';
  return [a, b].sort().join('_');
};

export const isParticipantInConversation = (userId, participants = []) => {
  if (!userId) return false;
  return participants.some((participant) => String(participant).trim() === String(userId).trim());
};

export const getClientMessageKey = (clientMessageId, fallbackKey = '') => {
  const cleanClientId = String(clientMessageId || '').trim();
  const fallback = String(fallbackKey || '').trim();

  if (cleanClientId && fallback) return `${cleanClientId}:${fallback}`;
  if (cleanClientId) return cleanClientId;
  if (fallback) return fallback;
  return '';
};

export const createClientMessageKey = (prefix = 'chat', suffix = '') => {
  const safePrefix = String(prefix || 'chat').trim().replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 24) || 'chat';
  const safeSuffix = String(suffix || '').trim().replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 18);
  const uniqueValue = `${Date.now()}-${crypto.randomBytes(6).toString('hex')}`;
  return safeSuffix ? `${safePrefix}:${safeSuffix}:${uniqueValue}` : `${safePrefix}:${uniqueValue}`;
};

export const normalizeMessageInput = (payload = {}) => {
  const rawContent = typeof payload.content === 'string' ? payload.content : String(payload.content ?? '');
  const rawMessageType = typeof payload.messageType === 'string' ? payload.messageType.toLowerCase() : 'text';
  const attachment = payload.attachment && typeof payload.attachment === 'object' ? payload.attachment : null;
  const attachmentType = typeof attachment?.type === 'string' ? attachment.type.toLowerCase() : null;
  const inferredMessageType = attachmentType || rawMessageType || 'text';
  const sanitizedAttachment = attachment
    ? Object.fromEntries(
        Object.entries(attachment).filter(([, value]) => value !== undefined && value !== null && value !== '')
          .map(([key, value]) => [key, typeof value === 'string' ? value.trim() : value])
      )
    : null;

  const cleaned = {
    receiverId: payload.receiverId,
    content: rawContent.trim(),
    messageType: isSupportedMessageType(inferredMessageType) ? inferredMessageType : 'text',
  };

  if (sanitizedAttachment && Object.keys(sanitizedAttachment).length > 0) {
    cleaned.attachment = sanitizedAttachment;
  }

  if (payload.postId) cleaned.postId = String(payload.postId).trim();
  if (payload.reelId) cleaned.reelId = String(payload.reelId).trim();
  if (payload.attachment?.postId) cleaned.postId = String(payload.attachment.postId).trim();
  if (payload.attachment?.reelId) cleaned.reelId = String(payload.attachment.reelId).trim();
  if (payload.clientMessageId) cleaned.clientMessageId = String(payload.clientMessageId).trim();
  if (payload.conversationId) cleaned.conversationId = payload.conversationId;

  return cleaned;
};

export const validateChatMessagePayload = (payload = {}) => {
  const normalized = normalizeMessageInput(payload);
  const { receiverId, content, messageType, attachment, postId, reelId } = normalized;
  const normalizedContent = typeof content === 'string' ? content.trim() : '';
  const attachmentObject = attachment && typeof attachment === 'object' ? attachment : null;
  const hasAttachment = !!(attachmentObject && Object.keys(attachmentObject).length > 0);
  const hasReference = !!(postId || reelId || attachmentObject?.postId || attachmentObject?.reelId);
  const mediaMessageTypes = ['image', 'video', 'audio', 'file', 'sticker'];

  if (!receiverId) {
    return { valid: false, error: 'Receiver ID is required' };
  }

  if (!isValidObjectId(receiverId)) {
    return { valid: false, error: 'Invalid receiverId' };
  }

  if (!isSupportedMessageType(messageType)) {
    return { valid: false, error: 'Unsupported messageType' };
  }

  if (messageType === 'text') {
    if (normalizedContent.length === 0) {
      return { valid: false, error: 'Text message content is required' };
    }
    return { valid: true, error: null };
  }

  if (mediaMessageTypes.includes(messageType)) {
    if (!hasAttachment) {
      return { valid: false, error: 'Attachment is required for media messages' };
    }

    if (!attachmentObject.type || String(attachmentObject.type).toLowerCase() !== messageType) {
      return { valid: false, error: 'Attachment type must match the message type' };
    }

    if (!attachmentObject.url || String(attachmentObject.url).trim().length === 0) {
      return { valid: false, error: 'Attachment URL is required for media messages' };
    }

    if (!attachmentObject.mediaId || String(attachmentObject.mediaId).trim().length === 0) {
      return { valid: false, error: 'Attachment mediaId is required for media messages' };
    }

    return { valid: true, error: null };
  }

  if (messageType === 'post' || messageType === 'reel') {
    if (!hasReference) {
      return { valid: false, error: 'Post or reel reference is required for content shares' };
    }
    return { valid: true, error: null };
  }

  if (normalizedContent.length === 0 && !hasAttachment && !hasReference) {
    return { valid: false, error: 'Message content, attachment, or reference is required' };
  }

  return { valid: true, error: null };
};
