import assert from 'node:assert/strict';
import test from 'node:test';
import ChatMessage from '../models/ChatMessage.js';
import Message from '../models/Message.js';
import Report from '../models/Report.js';
import User from '../models/User.js';
import {
  deleteMessage,
  getConversation,
  getAllConversations,
  hideChatMedia,
  markAsRead,
  muteConversation,
  reportChatUser,
  setConversationTyping,
  sendMessage,
} from '../controllers/messageController.js';
import { subscribeToUnreadMessageEvents } from '../services/unreadMessageEvents.js';
import { setUserPresence } from '../services/userPresence.js';

const userId = '64b64c9946f7a9c10a000001';
const otherUserId = '64b64c9946f7a9c10a000002';
const messageId = '64b64c9946f7a9c10a000003';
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

test('direct conversation typing events are delivered to the other participant', async (t) => {
  const receiverEvents = [];
  const receiverResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => receiverEvents.push(event),
  };
  const unsubscribe = subscribeToUnreadMessageEvents(
    otherUserId,
    receiverResponse,
  );
  t.after(unsubscribe);

  const response = createResponse();
  const request = {
    user: { id: userId },
    params: { otherUserId },
    body: { isTyping: true },
  };
  await setConversationTyping(
    request,
    response,
  );
  request.body.isTyping = false;
  await setConversationTyping(request, response);

  assert.equal(response.statusCode, 200);
  assert.equal(receiverEvents.length, 2);
  assert.match(receiverEvents[0], /event: conversation-typing/);
  assert.match(receiverEvents[0], new RegExp(conversationId));
  assert.match(receiverEvents[0], /"isTyping":true/);
  assert.match(receiverEvents[1], /"isTyping":false/);
});

test('direct chat mute and user report actions persist', async (t) => {
  const originalMessageFindOne = Message.findOne;
  const originalUserFindById = User.findById;
  const originalReportCreate = Report.create;
  t.after(() => {
    Message.findOne = originalMessageFindOne;
    User.findById = originalUserFindById;
    Report.create = originalReportCreate;
  });

  const conversation = {
    conversationId,
    participants: [userId, otherUserId],
    directMuteSettings: [],
    async save() {},
  };
  Message.findOne = async () => conversation;

  const muteResponse = createResponse();
  await muteConversation(
    {
      user: { id: userId },
      params: { otherUserId },
      body: { durationHours: 8 },
    },
    muteResponse,
  );

  assert.equal(muteResponse.statusCode, 200);
  assert.equal(conversation.directMuteSettings.length, 1);
  assert.equal(String(conversation.directMuteSettings[0].userId), userId);

  User.findById = async () => ({ _id: otherUserId });
  let createdReport;
  Report.create = async (report) => {
    createdReport = report;
    return report;
  };

  const reportResponse = createResponse();
  await reportChatUser(
    {
      user: { id: userId },
      params: { userId: otherUserId },
      body: { reason: 'Spam', details: 'Repeated unwanted messages' },
    },
    reportResponse,
  );

  assert.equal(reportResponse.statusCode, 201);
  assert.equal(createdReport.contentType, 'user');
  assert.equal(createdReport.contentId, otherUserId);
  assert.equal(createdReport.reason, 'Spam');
});

test('hiding chat media only affects the current user', async (t) => {
  const originalChatFindById = ChatMessage.findById;
  const originalMessageFindOne = Message.findOne;
  t.after(() => {
    ChatMessage.findById = originalChatFindById;
    Message.findOne = originalMessageFindOne;
  });

  const conversation = {
    conversationId,
    participants: [userId, otherUserId],
    hiddenMediaBy: [],
    async save() {},
  };
  ChatMessage.findById = async () => ({
    conversationId,
    senderId: otherUserId,
    messageType: 'image',
  });
  Message.findOne = async () => conversation;

  const response = createResponse();
  await hideChatMedia(
    {
      user: { id: userId },
      params: { messageId },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(conversation.hiddenMediaBy.length, 1);
  assert.equal(String(conversation.hiddenMediaBy[0].userId), userId);
  assert.deepEqual(
    conversation.hiddenMediaBy[0].messageIds.map((id) => String(id)),
    [messageId],
  );
});

test('sending a message notifies both participants with a conversation update', async (t) => {
  const originals = {
    chatFindOne: ChatMessage.findOne,
    chatSave: ChatMessage.prototype.save,
    countDocuments: ChatMessage.countDocuments,
    findOneAndUpdate: Message.findOneAndUpdate,
    messageFind: Message.find,
    userFindById: User.findById,
  };
  t.after(() => {
    ChatMessage.findOne = originals.chatFindOne;
    ChatMessage.prototype.save = originals.chatSave;
    ChatMessage.countDocuments = originals.countDocuments;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
    Message.find = originals.messageFind;
    User.findById = originals.userFindById;
  });

  const senderEvents = [];
  const receiverEvents = [];
  const senderResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => senderEvents.push(event),
  };
  const receiverResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => receiverEvents.push(event),
  };
  const unsubscribeSender = subscribeToUnreadMessageEvents(userId, senderResponse);
  const unsubscribeReceiver = subscribeToUnreadMessageEvents(otherUserId, receiverResponse);
  t.after(unsubscribeSender);
  t.after(unsubscribeReceiver);

  User.findById = () => ({
    setOptions() {
      return this;
    },
    select(fields) {
      if (fields === 'accountStatus role') {
        return Promise.resolve({ accountStatus: 'active', role: 'user' });
      }
      return { lean: async () => ({ messageInboxViewedAt: null }) };
    },
  });
  ChatMessage.findOne = async () => null;
  Message.findOneAndUpdate = async () => ({});
  Message.find = () => ({
    select() {
      return this;
    },
    lean: async () => [],
  });
  ChatMessage.countDocuments = async () => 0;
  ChatMessage.prototype.save = async function save() {
    return this;
  };

  const response = createResponse();
  await sendMessage(
    {
      user: { id: userId },
      body: { receiverId: otherUserId, content: 'Hello', messageType: 'text' },
    },
    response,
  );

  assert.equal(response.statusCode, 201);
  assert.equal(
    senderEvents.filter((event) => event.includes('event: conversation-updated'))
      .length,
    1,
  );
  assert.equal(
    receiverEvents.filter((event) => event.includes('event: conversation-updated'))
      .length,
    1,
  );
  assert.match(receiverEvents[0], new RegExp(conversationId));
});

test('deleting the latest message restores the previous media preview', async (t) => {
  const originals = {
    findById: ChatMessage.findById,
    deleteOne: ChatMessage.deleteOne,
    chatFindOne: ChatMessage.findOne,
    messageFindOne: Message.findOne,
    findOneAndUpdate: Message.findOneAndUpdate,
  };
  t.after(() => {
    ChatMessage.findById = originals.findById;
    ChatMessage.deleteOne = originals.deleteOne;
    ChatMessage.findOne = originals.chatFindOne;
    Message.findOne = originals.messageFindOne;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
  });

  const previousTime = new Date('2025-01-01T10:00:00.000Z');
  const updateOperations = [];
  ChatMessage.findById = async () => ({
    senderId: userId,
    receiverId: otherUserId,
    conversationId,
  });
  ChatMessage.deleteOne = async () => ({ deletedCount: 1 });
  ChatMessage.findOne = () => ({
    sort: async () => ({
      content: '',
      messageType: 'image',
      attachment: { name: 'previous-photo.jpg' },
      createdAt: previousTime,
    }),
  });
  Message.findOne = async () => ({
    participants: [userId, otherUserId],
  });
  Message.findOneAndUpdate = async (_filter, update) => {
    updateOperations.push(update);
  };

  const response = createResponse();
  await deleteMessage(
    { user: { id: userId }, params: { messageId } },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(updateOperations[0].$set.lastMessage, 'previous-photo.jpg');
  assert.equal(updateOperations[0].$set.lastMessageTime, previousTime);
});

test('deleting the final message clears the conversation preview and timestamp', async (t) => {
  const originals = {
    findById: ChatMessage.findById,
    deleteOne: ChatMessage.deleteOne,
    chatFindOne: ChatMessage.findOne,
    messageFindOne: Message.findOne,
    findOneAndUpdate: Message.findOneAndUpdate,
  };
  t.after(() => {
    ChatMessage.findById = originals.findById;
    ChatMessage.deleteOne = originals.deleteOne;
    ChatMessage.findOne = originals.chatFindOne;
    Message.findOne = originals.messageFindOne;
    Message.findOneAndUpdate = originals.findOneAndUpdate;
  });

  let updatedConversation;
  ChatMessage.findById = async () => ({
    senderId: userId,
    receiverId: otherUserId,
    conversationId,
  });
  ChatMessage.deleteOne = async () => ({ deletedCount: 1 });
  ChatMessage.findOne = () => ({ sort: async () => null });
  Message.findOne = async () => ({
    participants: [userId, otherUserId],
  });
  Message.findOneAndUpdate = async (_filter, update) => {
    updatedConversation = update.$set;
  };

  const response = createResponse();
  await deleteMessage(
    { user: { id: userId }, params: { messageId } },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(updatedConversation.lastMessage, '');
  assert.equal(updatedConversation.lastMessageTime, null);
});

test('marking the latest message read notifies its sender once', async (t) => {
  const originals = {
    findById: ChatMessage.findById,
    updateOne: ChatMessage.updateOne,
    messageFindOne: Message.findOne,
  };
  t.after(() => {
    ChatMessage.findById = originals.findById;
    ChatMessage.updateOne = originals.updateOne;
    Message.findOne = originals.messageFindOne;
  });

  const senderEvents = [];
  const senderResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => senderEvents.push(event),
  };
  const unsubscribe = subscribeToUnreadMessageEvents(userId, senderResponse);
  t.after(unsubscribe);

  let updateFilter;
  ChatMessage.findById = async () => ({
    senderId: userId,
    receiverId: otherUserId,
    conversationId,
  });
  ChatMessage.updateOne = async (filter) => {
    updateFilter = filter;
    return { modifiedCount: 1 };
  };
  Message.findOne = async () => ({
    participants: [userId, otherUserId],
  });

  const response = createResponse();
  await markAsRead(
    { user: { id: otherUserId }, params: { messageId } },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(updateFilter.isRead, false);
  assert.equal(senderEvents.length, 1);
  assert.match(senderEvents[0], /event: conversation-updated/);
  assert.match(senderEvents[0], new RegExp(conversationId));
});

test('opening a conversation marks incoming messages read and updates the sender', async (t) => {
  const originals = {
    find: ChatMessage.find,
    updateMany: ChatMessage.updateMany,
    messageFindOne: Message.findOne,
    userFindById: User.findById,
  };
  t.after(() => {
    ChatMessage.find = originals.find;
    ChatMessage.updateMany = originals.updateMany;
    Message.findOne = originals.messageFindOne;
    User.findById = originals.userFindById;
  });

  const senderEvents = [];
  const senderResponse = {
    writableEnded: false,
    destroyed: false,
    write: (event) => senderEvents.push(event),
  };
  const unsubscribe = subscribeToUnreadMessageEvents(userId, senderResponse);
  t.after(unsubscribe);

  let readAt;
  const unreadMessage = {
    senderId: userId,
    receiverId: otherUserId,
    isRead: false,
    toObject() {
      return {
        _id: messageId,
        conversationId,
        senderId: { _id: userId },
        receiverId: { _id: otherUserId },
        isRead: this.isRead,
        readAt: this.readAt,
        createdAt: new Date('2025-01-01T09:00:00.000Z'),
      };
    },
  };
  let updateFilter;
  let populateCount = 0;
  Message.findOne = async () => ({
    participants: [userId, otherUserId],
  });
  User.findById = (id) => ({
    setOptions() {
      return this;
    },
    select: async () => id === otherUserId
      ? { chatAutoDelete: false }
      : {
          accountStatus: 'active',
          chatSeenStatus: true,
          chatScreenshotProtection: false,
          chatAutoDelete: false,
        },
  });
  ChatMessage.updateMany = async (filter, update) => {
    updateFilter = filter;
    unreadMessage.isRead = update.$set.isRead;
    unreadMessage.readAt = update.$set.readAt;
    readAt = update.$set.readAt;
    return { modifiedCount: 1 };
  };
  ChatMessage.find = () => ({
    sort() {
      return this;
    },
    limit() {
      return this;
    },
    populate() {
      populateCount++;
      return populateCount === 2 ? Promise.resolve([unreadMessage]) : this;
    },
  });

  const response = createResponse();
  await getConversation(
    {
      user: { id: otherUserId },
      params: { otherUserId: userId },
      query: {},
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(updateFilter.receiverId, otherUserId);
  assert.equal(updateFilter.isRead, false);
  assert.equal(response.body.messages[0].isRead, true);
  assert.equal(response.body.messages[0].readAt.toISOString(), readAt.toISOString());
  assert.match(senderEvents[0], /event: conversation-updated/);
});

test('conversation list only reports seen for its latest read outgoing message', async (t) => {
  const originals = {
    find: Message.find,
    countDocuments: ChatMessage.countDocuments,
    chatFindOne: ChatMessage.findOne,
    userUpdateOne: User.updateOne,
  };
  t.after(async () => {
    await setUserPresence(otherUserId, false);
    Message.find = originals.find;
    ChatMessage.countDocuments = originals.countDocuments;
    ChatMessage.findOne = originals.chatFindOne;
    User.updateOne = originals.userUpdateOne;
  });

  const lastSeenTime = new Date('2025-01-01T10:00:00.000Z');
  const sentTime = new Date('2025-01-01T09:59:00.000Z');
  let latestMessage = {
    senderId: userId,
    isRead: false,
    readAt: lastSeenTime,
    createdAt: sentTime,
  };
  const conversation = {
    conversationId,
    participants: [
      { _id: { toString: () => userId } },
      {
        _id: { toString: () => otherUserId },
        role: 'user',
        chatSeenStatus: true,
        accountStatus: 'active',
        showActiveStatus: true,
      },
    ],
    lastMessage: 'Latest message',
    lastMessageType: 'text',
    lastMessageTime: lastSeenTime,
  };
  Message.find = () => ({
    sort() {
      return this;
    },
    select() {
      return this;
    },
    lean: async () => [{
      conversationId,
      participants: [userId, otherUserId],
    }],
    populate: async () => [conversation],
  });
  ChatMessage.countDocuments = async () => 0;
  User.updateOne = async () => {};
  ChatMessage.findOne = () => ({
    sort() {
      return this;
    },
    select() {
      return this;
    },
    lean: async () => latestMessage,
  });

  const unreadLatestResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, unreadLatestResponse);
  assert.equal(unreadLatestResponse.body.conversations[0].lastSeenAt, null);
  assert.equal(
    unreadLatestResponse.body.conversations[0].lastMessageStatus,
    'sent',
  );
  assert.equal(
    unreadLatestResponse.body.conversations[0].lastMessageStatusAt,
    sentTime,
  );
  assert.equal(unreadLatestResponse.body.conversations[0].isOnline, false);
  assert.equal(
    unreadLatestResponse.body.conversations[0].showActiveStatus,
    true,
  );

  await setUserPresence(otherUserId, true);
  const onlineResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, onlineResponse);
  assert.equal(onlineResponse.body.conversations[0].isOnline, true);

  conversation.participants[1].showActiveStatus = false;
  const hiddenPresenceResponse = createResponse();
  await getAllConversations(
    { user: { id: userId } },
    hiddenPresenceResponse,
  );
  assert.equal(
    hiddenPresenceResponse.body.conversations[0].showActiveStatus,
    false,
  );
  assert.equal(hiddenPresenceResponse.body.conversations[0].isOnline, false);
  conversation.participants[1].showActiveStatus = true;

  latestMessage = { ...latestMessage, isRead: true };
  const readLatestResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, readLatestResponse);
  assert.equal(
    readLatestResponse.body.conversations[0].lastSeenAt,
    lastSeenTime,
  );
  assert.equal(
    readLatestResponse.body.conversations[0].lastMessageStatus,
    'seen',
  );
  assert.equal(
    readLatestResponse.body.conversations[0].lastMessageStatusAt,
    lastSeenTime,
  );

  const legacyReadTime = new Date('2025-01-01T10:01:00.000Z');
  latestMessage = {
    ...latestMessage,
    readAt: null,
    updatedAt: legacyReadTime,
  };
  const legacyReadResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, legacyReadResponse);
  assert.equal(
    legacyReadResponse.body.conversations[0].lastMessageStatus,
    'seen',
  );
  assert.equal(
    legacyReadResponse.body.conversations[0].lastMessageStatusAt,
    legacyReadTime,
  );

  conversation.participants[1].chatSeenStatus = false;
  const privateSeenResponse = createResponse();
  await getAllConversations({ user: { id: userId } }, privateSeenResponse);
  assert.equal(
    privateSeenResponse.body.conversations[0].lastSeenAt,
    null,
  );
  assert.equal(
    privateSeenResponse.body.conversations[0].lastMessageStatus,
    'sent',
  );
  assert.equal(
    privateSeenResponse.body.conversations[0].lastMessageStatusAt,
    sentTime,
  );
});
