import assert from 'node:assert/strict';
import test from 'node:test';
import ChatMessage from '../models/ChatMessage.js';
import Message from '../models/Message.js';
import User from '../models/User.js';
import {
  acknowledgeMessageInbox,
  getUnreadMessageStatusForUser,
  publishConversationUpdate,
  subscribeToUnreadMessageEvents,
} from '../services/unreadMessageEvents.js';

test('group unread count matches membership using the requested user ID', async (t) => {
  const originalFindById = User.findById;
  const originalCountDocuments = ChatMessage.countDocuments;
  const originalGroupFind = Message.find;
  t.after(() => {
    User.findById = originalFindById;
    ChatMessage.countDocuments = originalCountDocuments;
    Message.find = originalGroupFind;
  });

  User.findById = () => ({
    select: () => ({
      lean: async () => ({ messageInboxViewedAt: null }),
    }),
  });
  ChatMessage.countDocuments = async (query) =>
    query.conversationId === 'group:unread-test' ? 3 : 2;
  Message.find = () => ({
    select: () => ({
      lean: async () => [
        {
          conversationId: 'group:unread-test',
          groupMembers: [
            {
              userId: '64b64c9946f7a9c10a000001',
              lastReadAt: new Date(0),
            },
          ],
        },
      ],
    }),
  });

  const status = await getUnreadMessageStatusForUser(
    '64b64c9946f7a9c10a000001',
  );

  assert.equal(status.unreadCount, 5);
  assert.equal(status.viewedAt, null);
});

test('conversation updates are delivered only to the addressed user', (t) => {
  const firstUserEvents = [];
  const secondUserEvents = [];
  const firstUserResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => firstUserEvents.push(event),
  };
  const secondUserResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => secondUserEvents.push(event),
  };
  const unsubscribeFirst = subscribeToUnreadMessageEvents(
    'user-a',
    firstUserResponse,
  );
  const unsubscribeSecond = subscribeToUnreadMessageEvents(
    'user-b',
    secondUserResponse,
  );
  t.after(unsubscribeFirst);
  t.after(unsubscribeSecond);

  publishConversationUpdate('user-a', 'conversation-123');

  assert.equal(firstUserEvents.length, 1);
  assert.match(firstUserEvents[0], /event: conversation-updated/);
  assert.match(firstUserEvents[0], /"conversationId":"conversation-123"/);
  assert.equal(secondUserEvents.length, 0);
});

test('acknowledging the inbox persists its time without hiding unread counts', async (t) => {
  const originalFindById = User.findById;
  const originalUpdateOne = User.updateOne;
  const originalCountDocuments = ChatMessage.countDocuments;
  const originalGroupFind = Message.find;
  const viewedAtByUser = new Map();
  let unreadQuery;

  t.after(() => {
    User.findById = originalFindById;
    User.updateOne = originalUpdateOne;
    ChatMessage.countDocuments = originalCountDocuments;
    Message.find = originalGroupFind;
  });

  User.findById = (userId) => ({
    select: () => ({
      lean: async () => ({
        messageInboxViewedAt: viewedAtByUser.get(userId),
      }),
    }),
  });
  User.updateOne = async (filter, update) => {
    viewedAtByUser.set(filter._id, update.$set.messageInboxViewedAt);
  };
  ChatMessage.countDocuments = async (query) => {
    unreadQuery = query;
    return 1;
  };
  Message.find = () => ({
    select() {
      return this;
    },
    lean: async () => [],
  });

  const firstUserEvents = [];
  const secondUserEvents = [];
  const firstUserResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => firstUserEvents.push(event),
  };
  const secondUserResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => secondUserEvents.push(event),
  };
  const unsubscribeFirst = subscribeToUnreadMessageEvents(
    'user-a',
    firstUserResponse,
  );
  const unsubscribeSecond = subscribeToUnreadMessageEvents(
    'user-b',
    secondUserResponse,
  );
  t.after(unsubscribeFirst);
  t.after(unsubscribeSecond);

  const status = await acknowledgeMessageInbox('user-a');

  assert.equal(status.unreadCount, 1);
  assert.equal(status.viewedAt, viewedAtByUser.get('user-a').toISOString());
  assert.equal(unreadQuery.receiverId, 'user-a');
  assert.equal(unreadQuery.isRead, false);
  assert.equal(unreadQuery.createdAt, undefined);
  assert.equal(firstUserEvents.length, 1);
  assert.match(firstUserEvents[0], /"unreadCount":1/);
  assert.match(firstUserEvents[0], /"viewedAt":/);
  assert.equal(secondUserEvents.length, 0);
});
