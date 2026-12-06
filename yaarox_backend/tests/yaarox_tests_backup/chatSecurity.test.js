import test from 'node:test';
import assert from 'node:assert/strict';
import {
  isValidObjectId,
  isSupportedMessageType,
  normalizeMessageInput,
  validateChatMessagePayload,
  isParticipantInConversation,
  buildConversationId,
  getClientMessageKey,
} from '../utils/chatValidation.js';

test('validates ObjectId input', () => {
  assert.equal(isValidObjectId('507f1f77bcf86cd799439011'), true);
  assert.equal(isValidObjectId('not-a-valid-id'), false);
});

test('supports only known message types', () => {
  assert.equal(isSupportedMessageType('text'), true);
  assert.equal(isSupportedMessageType('sticker'), true);
  assert.equal(isSupportedMessageType('post'), true);
  assert.equal(isSupportedMessageType('unknown'), false);
});

test('normalizes attachment-based chat payloads safely', () => {
  const payload = normalizeMessageInput({
    receiverId: '507f1f77bcf86cd799439012',
    content: '',
    messageType: 'image',
    attachment: {
      type: 'image',
      url: '/uploads/images/image-123.png',
      mediaId: 'image-123',
    },
  });

  assert.equal(payload.messageType, 'image');
  assert.equal(payload.content, '');
  assert.equal(payload.attachment.type, 'image');
  assert.equal(payload.attachment.url, '/uploads/images/image-123.png');
  assert.equal(payload.attachment.mediaId, 'image-123');
});

test('normalizes message payload safely', () => {
  const payload = normalizeMessageInput({
    conversationId: '507f1f77bcf86cd799439011',
    receiverId: '507f1f77bcf86cd799439012',
    content: 'Hello',
    messageType: 'text',
    senderId: 'evil-user',
    createdAt: '2025-01-01',
    admin: true,
  });

  assert.equal(payload.senderId, undefined);
  assert.equal(payload.content, 'Hello');
  assert.equal(payload.messageType, 'text');
  assert.equal(payload.createdAt, undefined);
  assert.equal(payload.admin, undefined);
});

test('conversation participant check blocks unauthorized access', () => {
  const participants = ['507f1f77bcf86cd799439011', '507f1f77bcf86cd799439012'];
  assert.equal(isParticipantInConversation('507f1f77bcf86cd799439011', participants), true);
  assert.equal(isParticipantInConversation('507f1f77bcf86cd799439099', participants), false);
});

test('conversation IDs are deterministic for a pair', () => {
  assert.equal(
    buildConversationId('507f1f77bcf86cd799439011', '507f1f77bcf86cd799439012'),
    buildConversationId('507f1f77bcf86cd799439012', '507f1f77bcf86cd799439011')
  );
});

test('client message keys are stable and sanitized', () => {
  assert.equal(getClientMessageKey('user-1', 'chat-42'), 'user-1:chat-42');
  assert.equal(getClientMessageKey('', 'chat-42'), 'chat-42');
});

test('media messages allow empty content when attachment is valid', () => {
  const result = validateChatMessagePayload({
    receiverId: '507f1f77bcf86cd799439012',
    content: '',
    messageType: 'image',
    attachment: {
      type: 'image',
      url: '/uploads/images/test.png',
      mediaId: 'image-123',
      name: 'test.png',
    },
  });

  assert.equal(result.valid, true);
  assert.equal(result.error, null);
});

test('text messages require content', () => {
  const result = validateChatMessagePayload({
    receiverId: '507f1f77bcf86cd799439012',
    content: '',
    messageType: 'text',
  });

  assert.equal(result.valid, false);
  assert.match(result.error, /content.*required/i);
});
