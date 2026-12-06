import assert from 'node:assert/strict';
import test from 'node:test';
import ChatMessage from '../models/ChatMessage.js';
import Message from '../models/Message.js';
import {
  getAllConversations,
  updateConversationPrivacy,
} from '../controllers/messageController.js';
import { subscribeToUnreadMessageEvents } from '../services/unreadMessageEvents.js';

const userId = '64b64c9946f7a9c10a000001';
const otherUserId = '64b64c9946f7a9c10a000002';
const conversationId = `${userId}_${otherUserId}`;

const createResponse = () => ({
  statusCode: null,
  body: null,
  status(statusCode) {
    this.statusCode = statusCode;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

const createConversation = () => ({
  conversationId,
  participants: [userId, otherUserId],
  hiddenBy: [],
  sharedHideRequestedBy: null,
  sharedHideRequestStatus: 'none',
  sharedHideRespondedAt: null,
});

const createRequest = (currentUserId, action) => ({
  user: { id: currentUserId },
  params: { otherUserId: currentUserId === userId ? otherUserId : userId },
  body: { action },
});

test('hiding a conversation only hides it for the requesting user', async (t) => {
  const originals = {
    findOne: Message.findOne,
    findOneAndUpdate: Message.findOneAndUpdate,
  };
  t.after(() => {
    Message.findOne = originals.findOne;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
  });

  const conversation = createConversation();
  let update;
  Message.findOne = async () => conversation;
  Message.findOneAndUpdate = async (_filter, change) => {
    update = change;
    return { ...conversation, hiddenBy: [userId] };
  };

  const response = createResponse();
  await updateConversationPrivacy(createRequest(userId, 'hide_for_me'), response);

  assert.equal(response.statusCode, 200);
  assert.deepEqual(update.$addToSet, { hiddenBy: userId });
  assert.equal(response.body.conversationPrivacy.isHiddenForCurrentUser, true);
  assert.equal(response.body.conversationPrivacy.isSharedHidden, false);
});

test('conversation lists expose private hide state only to its owner', async (t) => {
  const originals = {
    find: Message.find,
    countDocuments: ChatMessage.countDocuments,
    findOne: ChatMessage.findOne,
  };
  t.after(() => {
    Message.find = originals.find;
    ChatMessage.countDocuments = originals.countDocuments;
    ChatMessage.findOne = originals.findOne;
  });

  const conversation = {
    ...createConversation(),
    participants: [
      { _id: userId, username: 'User A', role: 'user' },
      { _id: otherUserId, username: 'User B', role: 'user' },
    ],
    hiddenBy: [userId],
    lastMessage: 'private to one side',
    lastMessageTime: new Date('2025-01-01T10:00:00.000Z'),
  };
  Message.find = () => ({
    sort() {
      return this;
    },
    populate: async () => [conversation],
  });
  ChatMessage.countDocuments = async () => 0;
  ChatMessage.findOne = () => ({
    sort() {
      return this;
    },
    select() {
      return this;
    },
    lean: async () => null,
  });

  const userAResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, userAResponse);
  const userBResponse = createResponse();
  await getAllConversations({ user: { id: otherUserId } }, userBResponse);

  assert.equal(userAResponse.body.conversations[0].isHiddenForCurrentUser, true);
  assert.equal(userBResponse.body.conversations[0].isHiddenForCurrentUser, false);
});

test('declining a shared hide keeps it hidden only for the requester', async (t) => {
  const originals = {
    findOne: Message.findOne,
    findOneAndUpdate: Message.findOneAndUpdate,
  };
  t.after(() => {
    Message.findOne = originals.findOne;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
  });

  const conversation = {
    ...createConversation(),
    hiddenBy: [userId],
    sharedHideRequestedBy: userId,
    sharedHideRequestStatus: 'pending',
  };
  Message.findOne = async () => conversation;
  Message.findOneAndUpdate = async (_filter, update) => {
    Object.assign(conversation, update.$set);
    return conversation;
  };

  const response = createResponse();
  await updateConversationPrivacy(
    createRequest(otherUserId, 'reject_shared_hide'),
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.conversationPrivacy.isHiddenForCurrentUser, false);
  assert.equal(response.body.conversationPrivacy.isSharedHidden, false);
  assert.deepEqual(conversation.hiddenBy, [userId]);
});

test('shared hide requires recipient approval and only requester can restore it', async (t) => {
  const originals = {
    findOne: Message.findOne,
    findOneAndUpdate: Message.findOneAndUpdate,
  };
  t.after(() => {
    Message.findOne = originals.findOne;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
  });

  const conversation = createConversation();
  Message.findOne = async () => conversation;
  Message.findOneAndUpdate = async (filter, update) => {
    if (filter.sharedHideRequestStatus === 'pending') {
      assert.equal(filter.sharedHideRequestedBy, userId);
    }
    if (update.$addToSet?.hiddenBy) {
      conversation.hiddenBy.push(update.$addToSet.hiddenBy);
    }
    if (update.$pull?.hiddenBy) {
      conversation.hiddenBy = conversation.hiddenBy.filter(
        (id) => id !== update.$pull.hiddenBy,
      );
    }
    Object.assign(conversation, update.$set);
    return { ...conversation, hiddenBy: [...conversation.hiddenBy] };
  };

  const requesterResponse = createResponse();
  await updateConversationPrivacy(
    createRequest(userId, 'request_shared_hide'),
    requesterResponse,
  );
  assert.equal(requesterResponse.statusCode, 200);
  assert.equal(requesterResponse.body.conversationPrivacy.isHiddenForCurrentUser, true);
  assert.equal(requesterResponse.body.conversationPrivacy.sharedHideRequestStatus, 'pending');
  assert.deepEqual(conversation.hiddenBy, [userId]);

  const recipientEvents = [];
  const unsubscribeRecipient = subscribeToUnreadMessageEvents(otherUserId, {
    writableEnded: false,
    destroyed: false,
    write: (event) => recipientEvents.push(event),
  });
  t.after(unsubscribeRecipient);

  const approvalResponse = createResponse();
  await updateConversationPrivacy(
    createRequest(otherUserId, 'approve_shared_hide'),
    approvalResponse,
  );
  assert.equal(approvalResponse.statusCode, 200);
  assert.equal(approvalResponse.body.conversationPrivacy.isHiddenForCurrentUser, true);
  assert.equal(approvalResponse.body.conversationPrivacy.isSharedHidden, true);
  assert.equal(approvalResponse.body.conversationPrivacy.canUnhide, false);
  assert.deepEqual(conversation.hiddenBy, [userId]);
  assert.match(recipientEvents[0], /event: conversation-updated/);

  const updateCountBeforeUnauthorizedUnhide = recipientEvents.length;
  const forbiddenResponse = createResponse();
  await updateConversationPrivacy(
    createRequest(otherUserId, 'unhide_for_me'),
    forbiddenResponse,
  );
  assert.equal(forbiddenResponse.statusCode, 403);
  assert.equal(recipientEvents.length, updateCountBeforeUnauthorizedUnhide);

  const restoreResponse = createResponse();
  await updateConversationPrivacy(
    createRequest(userId, 'unhide_for_me'),
    restoreResponse,
  );
  assert.equal(restoreResponse.statusCode, 200);
  assert.equal(restoreResponse.body.conversationPrivacy.isHiddenForCurrentUser, false);
  assert.equal(restoreResponse.body.conversationPrivacy.sharedHideRequestStatus, 'none');
  assert.deepEqual(conversation.hiddenBy, []);
});
