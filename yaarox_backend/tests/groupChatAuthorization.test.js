import assert from 'node:assert/strict';
import test from 'node:test';
import Message from '../models/Message.js';
import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';
import Report from '../models/Report.js';
import {
  addGroupMember,
  blockGroup,
  deleteGroupMessage,
  getGroup,
  reportGroup,
  sendGroupMessage,
  updateGroup,
} from '../controllers/groupChatController.js';

const adminId = '64b64c9946f7a9c10a000001';
const memberId = '64b64c9946f7a9c10a000002';
const targetId = '64b64c9946f7a9c10a000003';
const groupId = '64b64c9946f7a9c10a000004';

const response = () => ({
  statusCode: null,
  body: null,
  status(code) {
    this.statusCode = code;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

const group = () => ({
  _id: groupId,
  conversationId: `group:${groupId}`,
  groupName: 'Test group',
  groupCreator: adminId,
  groupMembers: [
    { userId: adminId, role: 'main_admin', lastReadAt: new Date(0) },
    { userId: memberId, role: 'member', lastReadAt: new Date(0) },
  ],
  groupInvitations: [],
  groupJoinRequests: [],
  participants: [adminId, memberId],
  groupSettings: {
    whoCanAddMembers: 'admins',
    whoCanSendMessages: 'admins',
    whoCanShareMedia: 'admins',
    whoCanApproveJoinRequests: 'admins',
    whoCanEditInfo: 'admins',
  },
  save: async () => {},
});

test('group conversation access requires a current member', async (t) => {
  const originalFindOne = Message.findOne;
  t.after(() => {
    Message.findOne = originalFindOne;
  });
  let filter;
  Message.findOne = async (query) => {
    filter = query;
    return null;
  };
  const res = response();
  await getGroup({ params: { groupId }, user: { id: targetId } }, res);
  assert.equal(filter.isGroup, true);
  assert.equal(filter.participants, targetId);
  assert.equal(res.statusCode, 404);
});

test('normal members cannot send when group posting is admin-only', async (t) => {
  const originalFindOne = Message.findOne;
  const originalCreate = ChatMessage.create;
  t.after(() => {
    Message.findOne = originalFindOne;
    ChatMessage.create = originalCreate;
  });
  Message.findOne = async () => group();
  ChatMessage.create = async () => {
    throw new Error('message should not be created');
  };
  const res = response();
  await sendGroupMessage(
    {
      params: { groupId },
      user: { id: memberId },
      body: { content: 'hello', messageType: 'text' },
    },
    res,
  );
  assert.equal(res.statusCode, 403);
});

test('group member additions honor the invitee personal privacy setting', async (t) => {
  const originalFindOne = Message.findOne;
  const originalFindById = User.findById;
  t.after(() => {
    Message.findOne = originalFindOne;
    User.findById = originalFindById;
  });
  Message.findOne = async () => group();
  User.findById = () => ({
    select: async () => ({
      accountStatus: 'active',
      groupPrivacy: { canBeAddedBy: 'nobody' },
      followingList: [],
    }),
  });
  const res = response();
  await addGroupMember(
    {
      params: { groupId },
      user: { id: adminId },
      body: { userId: targetId },
    },
    res,
  );
  assert.equal(res.statusCode, 403);
});

test('group members cannot delete another member message', async (t) => {
  const originalFindOne = Message.findOne;
  const originalMessageFindOne = ChatMessage.findOne;
  const originalDeleteOne = ChatMessage.deleteOne;
  t.after(() => {
    Message.findOne = originalFindOne;
    ChatMessage.findOne = originalMessageFindOne;
    ChatMessage.deleteOne = originalDeleteOne;
  });
  Message.findOne = async () => group();
  ChatMessage.findOne = async () => ({ _id: targetId, senderId: adminId });
  ChatMessage.deleteOne = async () => {
    throw new Error('message should not be deleted');
  };
  const res = response();
  await deleteGroupMessage(
    {
      params: { groupId, messageId: targetId },
      user: { id: memberId },
    },
    res,
  );
  assert.equal(res.statusCode, 403);
});

test('group description edits follow the group information permission', async (t) => {
  const originalFindOne = Message.findOne;
  t.after(() => {
    Message.findOne = originalFindOne;
  });
  const targetGroup = group();
  targetGroup.groupSettings.whoCanEditInfo = 'members';
  Message.findOne = async () => targetGroup;

  const res = response();
  await updateGroup(
    {
      params: { groupId },
      user: { id: memberId },
      body: { groupDescription: 'A member-editable description' },
    },
    res,
  );

  assert.equal(res.statusCode, 200);
  assert.equal(targetGroup.groupDescription, 'A member-editable description');
});

test('reporting a group creates a group moderation report', async (t) => {
  const originalFindOne = Message.findOne;
  const originalCreate = Report.create;
  t.after(() => {
    Message.findOne = originalFindOne;
    Report.create = originalCreate;
  });
  Message.findOne = async () => group();
  let savedReport;
  Report.create = async (input) => {
    savedReport = input;
    return input;
  };

  const res = response();
  await reportGroup(
    {
      params: { groupId },
      user: { id: memberId },
      body: { reason: 'Spam', details: 'Repeated unsolicited links' },
    },
    res,
  );

  assert.equal(res.statusCode, 201);
  assert.equal(savedReport.contentType, 'group');
  assert.equal(savedReport.contentId, groupId);
  assert.equal(savedReport.reporterUserId, memberId);
  assert.equal(savedReport.reason, 'Spam');
});

test('blocking a group removes membership and prevents rejoining', async (t) => {
  const originalFindOne = Message.findOne;
  const originalFindById = User.findById;
  t.after(() => {
    Message.findOne = originalFindOne;
    User.findById = originalFindById;
  });
  const targetGroup = group();
  const blockedUser = {
    blockedGroupIds: [],
    save: async () => {},
  };
  Message.findOne = async () => targetGroup;
  User.findById = () => ({
    select: async () => blockedUser,
  });

  const res = response();
  await blockGroup(
    { params: { groupId }, user: { id: memberId } },
    res,
  );

  assert.equal(res.statusCode, 200);
  assert.deepEqual(targetGroup.participants, [adminId]);
  assert.equal(
    targetGroup.groupMembers.some((member) => member.userId === memberId),
    false,
  );
  assert.equal(blockedUser.blockedGroupIds[0], groupId);
});
