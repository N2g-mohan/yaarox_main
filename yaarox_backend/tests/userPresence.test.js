import assert from 'node:assert/strict';
import test from 'node:test';
import { updateChatSecurity } from '../controllers/authController.js';
import Message from '../models/Message.js';
import User from '../models/User.js';
import { subscribeToUnreadMessageEvents } from '../services/unreadMessageEvents.js';
import {
  getUserPresence,
  setUserPresence,
} from '../services/userPresence.js';

const userId = '64b64c9946f7a9c10a000011';
const otherUserId = '64b64c9946f7a9c10a000012';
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

test('presence heartbeats report online state and persist last-active time offline', async (t) => {
  const originals = {
    messageFind: Message.find,
    userUpdateOne: User.updateOne,
  };
  t.after(() => {
    Message.find = originals.messageFind;
    User.updateOne = originals.userUpdateOne;
  });

  const events = [];
  const streamResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => events.push(event),
  };
  const unsubscribe = subscribeToUnreadMessageEvents(
    otherUserId,
    streamResponse,
  );
  t.after(unsubscribe);

  Message.find = () => ({
    select() {
      return this;
    },
    lean: async () => [{ conversationId, participants: [userId, otherUserId] }],
  });
  let savedLastActiveAt;
  User.updateOne = async (_filter, update) => {
    savedLastActiveAt = update.$set.lastActiveAt;
  };

  await setUserPresence(userId, true);
  assert.equal(getUserPresence(userId, true, null).isOnline, true);
  assert.equal(getUserPresence(userId, false, new Date()).lastActiveAt, null);

  await setUserPresence(userId, false);
  assert.equal(getUserPresence(userId, true, null).isOnline, false);
  assert.ok(savedLastActiveAt instanceof Date);
  assert.equal(events.length, 2);
  assert.match(events[0], /event: conversation-updated/);
  assert.match(events[1], /event: conversation-updated/);
});

test('changing seen-status settings notifies the other conversation participant', async (t) => {
  const originals = {
    messageFind: Message.find,
    userFindById: User.findById,
    userFindByIdAndUpdate: User.findByIdAndUpdate,
  };
  t.after(() => {
    Message.find = originals.messageFind;
    User.findById = originals.userFindById;
    User.findByIdAndUpdate = originals.userFindByIdAndUpdate;
  });

  const events = [];
  const streamResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => events.push(event),
  };
  const unsubscribe = subscribeToUnreadMessageEvents(
    otherUserId,
    streamResponse,
  );
  t.after(unsubscribe);

  User.findById = () => ({
    select() {
      return {
        lean: async () => ({
          chatSeenStatus: true,
          showActiveStatus: true,
        }),
      };
    },
  });
  User.findByIdAndUpdate = () => ({
    select: async () => ({
      chatScreenshotProtection: false,
      chatSeenStatus: false,
      showActiveStatus: true,
      chatAutoDelete: false,
      chatAutoDeleteMinutes: null,
    }),
  });
  Message.find = () => ({
    select() {
      return this;
    },
    lean: async () => [{ conversationId, participants: [userId, otherUserId] }],
  });

  const response = createResponse();
  await updateChatSecurity(
    { user: { id: userId }, body: { chatSeenStatus: false } },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.chatSecurity.chatSeenStatus, false);
  assert.equal(events.length, 1);
  assert.match(events[0], /event: conversation-updated/);
});
