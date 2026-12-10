import crypto from 'crypto';
import mongoose from 'mongoose';
import Message from '../models/Message.js';
import ChatMessage from '../models/ChatMessage.js';
import User from '../models/User.js';
import Report from '../models/Report.js';
import { publishConversationUpdate, publishGroupTyping, publishUnreadMessageCount } from '../services/unreadMessageEvents.js';
import { createNotification } from '../services/notificationService.js';
import { createClientMessageKey, normalizeMessageInput, validateChatMessagePayload } from '../utils/chatValidation.js';

const GROUP_PREFIX = 'group:';
const MAX_MEMBERS = 256;
const GROUP_REACTIONS = new Set(['👍', '❤️', '😂', '😮', '😢']);
const validId = (id) => mongoose.Types.ObjectId.isValid(String(id || ''));
const normalizeId = (id) => String(id?._id ?? id);
const memberOf = (group, userId) => group.groupMembers?.find((member) => normalizeId(member.userId) === String(userId));
const isAdmin = (member) => ['main_admin', 'acting_admin'].includes(member?.role);
const hasBlockedGroup = async (userId, groupId) => {
  const user = await User.findById(userId).select('+blockedGroupIds');
  return Boolean(user?.blockedGroupIds?.some((id) => normalizeId(id) === String(groupId)));
};
const conversationIdFor = (id) => `${GROUP_PREFIX}${id}`;

const publishGroupUpdate = async (group) => {
  await Promise.all((group.participants || []).flatMap((participant) => [
    publishConversationUpdate(participant, group.conversationId),
    publishUnreadMessageCount(participant),
  ]));
};

const findGroup = async (groupId, userId) => {
  if (!validId(groupId)) return null;
  return Message.findOne({
    _id: groupId,
    isGroup: true,
    participants: userId,
  });
};

const canAddUser = async (actorId, targetId) => {
  const target = await User.findById(targetId).select('accountStatus groupPrivacy followingList');
  if (!target || target.accountStatus === 'deactivated') return false;
  const preference = target.groupPrivacy?.canBeAddedBy ?? 'everyone';
  if (preference === 'nobody') return false;
  if (preference === 'following' && !(target.followingList || []).some((id) => normalizeId(id) === String(actorId))) return false;
  return true;
};

const groupPayload = (group) => ({
  _id: group._id,
  conversationId: group.conversationId,
  isGroup: true,
  groupName: group.groupName,
  groupDescription: group.groupDescription ?? '',
  groupImage: group.groupImage,
  groupCreator: group.groupCreator,
  createdAt: group.createdAt,
  groupMembers: group.groupMembers,
  groupSettings: group.groupSettings,
  groupJoinRequests: group.groupJoinRequests,
  groupPinnedMessageIds: group.groupPinnedMessageIds,
  groupInvitations: group.groupInvitations,
});

export const createGroup = async (req, res) => {
  try {
    const userId = req.user.id;
    const groupName = String(req.body?.groupName || '').trim();
    const requestedIds = Array.isArray(req.body?.memberIds) ? req.body.memberIds.map(String) : [];
    if (groupName.length < 1 || groupName.length > 80) return res.status(400).json({ error: 'Group name must be between 1 and 80 characters' });
    if (requestedIds.some((id) => !validId(id)) || new Set(requestedIds).size !== requestedIds.length || requestedIds.includes(String(userId))) {
      return res.status(400).json({ error: 'Invalid or duplicate group members' });
    }
    if (requestedIds.length + 1 > MAX_MEMBERS) return res.status(400).json({ error: `Groups may have up to ${MAX_MEMBERS} members` });

    for (const targetId of requestedIds) {
      if (!(await canAddUser(userId, targetId))) return res.status(403).json({ error: 'A selected member does not allow group invitations from you' });
    }
    const users = await User.find({ _id: { $in: requestedIds }, accountStatus: { $ne: 'deactivated' } }).select('_id');
    if (users.length !== requestedIds.length) return res.status(404).json({ error: 'One or more selected users could not be found' });

    const id = new mongoose.Types.ObjectId();
    const group = await Message.create({
      _id: id,
      conversationId: conversationIdFor(id),
      participants: [userId, ...requestedIds],
      isGroup: true,
      groupName,
      groupDescription: '',
      groupImage: typeof req.body?.groupImage === 'string' ? req.body.groupImage.trim() : null,
      groupCreator: userId,
      groupMembers: [
        { userId, role: 'main_admin', lastReadAt: new Date() },
        ...requestedIds.map((memberId) => ({ userId: memberId, role: 'member', lastReadAt: new Date() })),
      ],
      groupInvitations: [],
      groupJoinRequests: [],
      groupSettings: {
        isPrivate: req.body?.isPrivate !== false,
      },
      lastMessage: '',
      lastMessageTime: new Date(),
    });
    await publishGroupUpdate(group);
    return res.status(201).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Create group error:', error.message);
    return res.status(500).json({ error: 'Unable to create group' });
  }
};

export const getGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const currentMember = memberOf(group, req.user.id);
    const readAt = new Date();
    const unreadFilter = {
      conversationId: group.conversationId,
      senderId: { $ne: req.user.id },
      createdAt: { $gt: currentMember?.lastReadAt ?? new Date(0) },
    };
    const unreadCount = await ChatMessage.countDocuments(unreadFilter);
    if (currentMember) {
      const reader = await User.findById(req.user.id).select('chatSeenStatus').lean();
      if (reader?.chatSeenStatus !== false) {
        const unreadSenders = await ChatMessage.distinct('senderId', unreadFilter);
        await ChatMessage.updateMany(
          { ...unreadFilter, 'readBy.userId': { $ne: req.user.id } },
          { $push: { readBy: { userId: req.user.id, readAt } } },
        );
        await Promise.all(
          unreadSenders
            .filter((senderId) => normalizeId(senderId) !== String(req.user.id))
            .map((senderId) =>
              publishConversationUpdate(senderId, group.conversationId),
            ),
        );
      }
      currentMember.lastReadAt = readAt;
      await Message.updateOne(
        { _id: group._id, 'groupMembers.userId': req.user.id },
        { $set: { 'groupMembers.$.lastReadAt': readAt } },
        { timestamps: false },
      );
      await publishUnreadMessageCount(req.user.id);
    }
    const messages = await ChatMessage.find({ conversationId: group.conversationId })
      .sort({ createdAt: 1, _id: 1 })
      .limit(100)
      .populate({ path: 'senderId', select: 'username profilePicture accountStatus', options: { includeDeactivatedAccounts: true } })
      .populate({
        path: 'replyTo',
        populate: { path: 'senderId', select: 'username' },
      })
      .lean();
    const pinnedMessageIds = group.groupPinnedMessageIds ?? [];
    const pinnedMessages = pinnedMessageIds.length
      ? await ChatMessage.find({
          _id: { $in: pinnedMessageIds },
          conversationId: group.conversationId,
        })
          .sort({ createdAt: 1, _id: 1 })
          .populate({ path: 'senderId', select: 'username profilePicture' })
          .lean()
      : [];
    await group.populate({ path: 'groupMembers.userId', select: 'username profilePicture accountStatus' });
    await group.populate({ path: 'groupJoinRequests.userId', select: 'username profilePicture' });
    return res.status(200).json({ success: true, group: groupPayload(group), messages, pinnedMessages, unreadCount });
  } catch (error) {
    console.error('Get group error:', error.message);
    return res.status(500).json({ error: 'Unable to load group chat' });
  }
};

export const sendGroupMessage = async (req, res) => {
  try {
    const userId = req.user.id;
    const group = await findGroup(req.params.groupId, userId);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const member = memberOf(group, userId);
    if (!member) return res.status(403).json({ error: 'You are not a group member' });
    const payload = normalizeMessageInput({ ...req.body, receiverId: String(group.groupCreator) });
    const validation = validateChatMessagePayload(payload);
    if (!validation.valid) return res.status(400).json({ error: validation.error });
    const mediaTypes = ['image', 'video', 'audio', 'file', 'sticker'];
    const setting = mediaTypes.includes(payload.messageType) ? group.groupSettings?.whoCanShareMedia : group.groupSettings?.whoCanSendMessages;
    if (setting === 'admins' && !isAdmin(member)) return res.status(403).json({ error: mediaTypes.includes(payload.messageType) ? 'Only group admins can share media' : 'Only group admins can send messages' });
    const rawClientMessageId = String(req.body?.clientMessageId || '').trim();
    if (rawClientMessageId.length > 180) return res.status(400).json({ error: 'clientMessageId is too long' });
    const replyToId = req.body?.replyTo ? String(req.body.replyTo) : '';
    if (replyToId && !validId(replyToId)) return res.status(400).json({ error: 'Invalid reply target' });
    if (replyToId) {
      const replyTarget = await ChatMessage.findOne({
        _id: replyToId,
        conversationId: group.conversationId,
      }).select('_id');
      if (!replyTarget) return res.status(400).json({ error: 'Reply target is not in this group' });
    }
    const clientMessageId = rawClientMessageId || createClientMessageKey('group', userId);
    const existing = await ChatMessage.findOne({ conversationId: group.conversationId, senderId: userId, clientMessageId });
    if (existing) return res.status(200).json({ success: true, data: existing });

    const message = await ChatMessage.create({
      conversationId: group.conversationId,
      clientMessageId,
      senderId: userId,
      content: payload.content,
      messageType: payload.messageType,
      attachment: payload.attachment,
      postId: payload.postId || payload.attachment?.postId,
      reelId: payload.reelId || payload.attachment?.reelId,
      replyTo: replyToId || null,
      receiverId: undefined,
      readBy: [{ userId, readAt: new Date() }],
    });
    const preview = payload.content || payload.attachment?.name || payload.attachment?.caption || `${payload.messageType} message`;
    group.lastMessage = preview;
    group.lastMessageType = payload.messageType;
    group.lastMessageTime = message.createdAt;
    group.updatedAt = new Date();
    await group.save();
    await publishGroupUpdate(group);
    const mentionedUsernames = [...new Set(
      [...String(payload.content || '').matchAll(/@([A-Za-z0-9._]{3,30})/g)]
        .map((match) => match[1]),
    )];
    if (mentionedUsernames.length) {
      const mentionedUsers = await User.find({
        username: { $in: mentionedUsernames },
        _id: { $in: (group.groupMembers || []).map((entry) => entry.userId) },
      }).select('_id');
      await Promise.all(mentionedUsers.map((mentionedUser) => createNotification({
        userId: mentionedUser._id,
        fromUserId: userId,
        type: 'GROUP_MENTION',
        groupId: group._id,
        message: 'Someone mentioned you in a group.',
        idempotencyKey: `group-mention:${message._id}:${mentionedUser._id}`,
      })));
    }
    return res.status(201).json({ success: true, data: message });
  } catch (error) {
    console.error('Send group message error:', error.message);
    return res.status(500).json({ error: 'Unable to send group message' });
  }
};

export const setGroupTyping = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group || !memberOf(group, req.user.id)) {
      return res.status(404).json({ error: 'Group not found' });
    }
    const isTyping = req.body?.isTyping === true;
    const user = await User.findById(req.user.id).select('username').lean();
    publishGroupTyping(group.participants, {
      groupId: String(group._id),
      userId: String(req.user.id),
      username: user?.username ?? 'A group member',
      isTyping,
    });
    return res.status(200).json({ success: true });
  } catch (error) {
    console.error('Set group typing state error:', error.message);
    return res.status(500).json({ error: 'Unable to update typing state' });
  }
};

export const updateGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const actor = memberOf(group, req.user.id);
    if (!actor) return res.status(403).json({ error: 'You are not a group member' });
    const updates = req.body?.settings;
    const editingInfo = req.body?.groupName !== undefined || req.body?.groupDescription !== undefined || req.body?.groupImage !== undefined;
    if (editingInfo && group.groupSettings?.whoCanEditInfo !== 'members' && !isAdmin(actor)) return res.status(403).json({ error: 'Only group admins can edit group information' });
    if (req.body?.groupName !== undefined) {
      const name = String(req.body.groupName).trim();
      if (!name || name.length > 80) return res.status(400).json({ error: 'Group name must be between 1 and 80 characters' });
      group.groupName = name;
    }
    if (req.body?.groupDescription !== undefined) {
      const description = String(req.body.groupDescription ?? '').trim();
      if (description.length > 500) return res.status(400).json({ error: 'Group description must be 500 characters or fewer' });
      group.groupDescription = description;
    }
    if (req.body?.groupImage !== undefined) group.groupImage = req.body.groupImage ? String(req.body.groupImage).trim() : null;
    if (updates !== undefined) {
      if (!isAdmin(actor)) return res.status(403).json({ error: 'Only group admins can change group settings' });
      const allowed = {
        whoCanAddMembers: ['admins', 'members'],
        whoCanEditInfo: ['admins', 'members'],
        whoCanSendMessages: ['everyone', 'admins'],
        whoCanShareMedia: ['everyone', 'admins'],
        whoCanApproveJoinRequests: ['admins', 'members'],
        isPrivate: [true, false],
      };
      for (const [key, value] of Object.entries(updates)) {
        if (!Object.prototype.hasOwnProperty.call(allowed, key)) return res.status(400).json({ error: `Unsupported group setting: ${key}` });
        if (!allowed[key].includes(value)) return res.status(400).json({ error: `Invalid value for group setting: ${key}` });
        group.groupSettings[key] = value;
      }
    }
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Update group error:', error.message);
    return res.status(400).json({ error: 'Unable to update group information or settings' });
  }
};

export const addGroupMember = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const targetId = String(req.body?.userId || '');
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const actor = memberOf(group, req.user.id);
    if (!actor || (group.groupSettings?.whoCanAddMembers !== 'members' && !isAdmin(actor))) return res.status(403).json({ error: 'You cannot add members to this group' });
    if (!validId(targetId) || memberOf(group, targetId)) return res.status(400).json({ error: 'Invalid or existing group member' });
    if (await hasBlockedGroup(targetId, group._id)) return res.status(403).json({ error: 'This user has blocked the group' });
    if (group.groupMembers.length >= MAX_MEMBERS) return res.status(409).json({ error: 'Group has reached its member limit' });
    if (!(await canAddUser(req.user.id, targetId))) return res.status(403).json({ error: 'This user does not allow group invitations from you' });
    const target = await User.findById(targetId).select('_id accountStatus');
    if (!target || target.accountStatus === 'deactivated') return res.status(404).json({ error: 'User not found or unavailable' });
    group.groupMembers.push({ userId: targetId, role: 'member', lastReadAt: new Date() });
    group.participants.push(targetId);
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Add group member error:', error.message);
    return res.status(500).json({ error: 'Unable to add group member' });
  }
};

export const removeGroupMember = async (req, res) => {
  try {
    const { groupId, memberId } = req.params;
    const group = await findGroup(groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const actor = memberOf(group, req.user.id);
    const target = memberOf(group, memberId);
    if (!actor || !target || !validId(memberId)) return res.status(404).json({ error: 'Group member not found' });
    if (String(req.user.id) !== String(memberId) && (!isAdmin(actor) || target.role === 'main_admin')) return res.status(403).json({ error: 'You cannot remove this member' });
    if (String(req.user.id) === String(memberId) && target.role === 'main_admin') return res.status(409).json({ error: 'Transfer group ownership before leaving' });
    group.groupMembers = group.groupMembers.filter((entry) => normalizeId(entry.userId) !== String(memberId));
    group.participants = group.participants.filter((id) => normalizeId(id) !== String(memberId));
    await group.save();
    await publishGroupUpdate(group);
    await publishConversationUpdate(memberId, group.conversationId);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Remove group member error:', error.message);
    return res.status(500).json({ error: 'Unable to remove group member' });
  }
};

export const setGroupMemberRole = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const target = group && memberOf(group, req.params.memberId);
    const actor = group && memberOf(group, req.user.id);
    const role = String(req.body?.role || '');
    if (!group || !target) return res.status(404).json({ error: 'Group member not found' });
    if (actor?.role !== 'main_admin' || !['acting_admin', 'member'].includes(role) || target.role === 'main_admin') return res.status(403).json({ error: 'Only the main admin can change member roles' });
    target.role = role;
    await group.save();
    await publishGroupUpdate(group);
    await createNotification({
      userId: target.userId,
      fromUserId: req.user.id,
      type: 'GROUP_ROLE_CHANGED',
      groupId: group._id,
      message: 'Your role in a group has changed.',
      idempotencyKey: `group-role:${group._id}:${target.userId}:${Date.now()}`,
    });
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Set group role error:', error.message);
    return res.status(500).json({ error: 'Unable to change member role' });
  }
};

export const transferGroupOwnership = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const current = memberOf(group, req.user.id);
    const next = memberOf(group, req.body?.userId);
    if (current?.role !== 'main_admin' || !next || normalizeId(next.userId) === String(req.user.id)) return res.status(403).json({ error: 'Only the main admin can transfer ownership to another member' });
    current.role = 'acting_admin';
    next.role = 'main_admin';
    group.groupCreator = next.userId;
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Transfer group ownership error:', error.message);
    return res.status(500).json({ error: 'Unable to transfer group ownership' });
  }
};

export const leaveGroup = async (req, res) => removeGroupMember({ ...req, params: { ...req.params, memberId: req.user.id } }, res);

export const createGroupInviteLink = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const actor = group && memberOf(group, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    if (!actor || (group.groupSettings?.whoCanAddMembers !== 'members' && !isAdmin(actor))) return res.status(403).json({ error: 'You cannot create invite links for this group' });
    const token = crypto.randomBytes(32).toString('base64url');
    group.groupInviteTokenHash = crypto.createHash('sha256').update(token).digest('hex');
    await group.save();
    return res.status(200).json({ success: true, inviteToken: token, inviteLink: `${process.env.APP_DEEP_LINK_BASE || 'yaarox://groups/join'}/${token}` });
  } catch (error) {
    console.error('Create group invite link error:', error.message);
    return res.status(500).json({ error: 'Unable to create invite link' });
  }
};

export const joinGroupByLink = async (req, res) => {
  try {
    const token = String(req.params.token || '');
    if (token.length < 32 || token.length > 128) return res.status(400).json({ error: 'Invalid invite link' });
    const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
    const group = await Message.findOne({ isGroup: true, groupInviteTokenHash: tokenHash }).select('+groupInviteTokenHash');
    if (!group) return res.status(404).json({ error: 'Invite link is invalid or has expired' });
    if (await hasBlockedGroup(req.user.id, group._id)) return res.status(403).json({ error: 'You have blocked this group' });
    if (memberOf(group, req.user.id)) return res.status(200).json({ success: true, group: groupPayload(group) });
    if (group.groupMembers.length >= MAX_MEMBERS) return res.status(409).json({ error: 'Group has reached its member limit' });
    if (group.groupSettings?.isPrivate) {
      if (!group.groupJoinRequests.some((request) => normalizeId(request.userId) === String(req.user.id))) group.groupJoinRequests.push({ userId: req.user.id });
      await group.save();
      await publishGroupUpdate(group);
      return res.status(202).json({ success: true, requestPending: true, message: 'Your request to join has been sent' });
    }
    group.groupMembers.push({ userId: req.user.id, role: 'member', lastReadAt: new Date() });
    group.participants.push(req.user.id);
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Join group by link error:', error.message);
    return res.status(500).json({ error: 'Unable to join group' });
  }
};

export const requestGroupJoin = async (req, res) => {
  try {
    const group = await Message.findOne({ _id: req.params.groupId, isGroup: true });
    if (!group) return res.status(404).json({ error: 'Group not found' });
    if (await hasBlockedGroup(req.user.id, group._id)) return res.status(403).json({ error: 'You have blocked this group' });
    if (memberOf(group, req.user.id)) return res.status(409).json({ error: 'You are already a group member' });
    if (!group.groupSettings?.isPrivate) return res.status(400).json({ error: 'This group allows joining by invite link' });
    if (!group.groupJoinRequests.some((request) => normalizeId(request.userId) === String(req.user.id))) group.groupJoinRequests.push({ userId: req.user.id });
    await group.save();
    await publishGroupUpdate(group);
    return res.status(202).json({ success: true, message: 'Your request to join has been sent' });
  } catch (error) {
    console.error('Request group join error:', error.message);
    return res.status(500).json({ error: 'Unable to request group access' });
  }
};

export const reviewGroupJoinRequest = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const actor = memberOf(group, req.user.id);
    if (!actor || (group.groupSettings?.whoCanApproveJoinRequests !== 'members' && !isAdmin(actor))) return res.status(403).json({ error: 'You cannot approve join requests' });
    const requesterId = req.params.memberId;
    const requestIndex = group.groupJoinRequests.findIndex((request) => normalizeId(request.userId) === requesterId);
    if (requestIndex < 0) return res.status(404).json({ error: 'Join request not found' });
    group.groupJoinRequests.splice(requestIndex, 1);
    if (req.body?.action === 'approve') {
      if (await hasBlockedGroup(requesterId, group._id)) return res.status(403).json({ error: 'This user has blocked the group' });
      if (group.groupMembers.length >= MAX_MEMBERS) return res.status(409).json({ error: 'Group has reached its member limit' });
      group.groupMembers.push({ userId: requesterId, role: 'member', lastReadAt: new Date() });
      group.participants.push(requesterId);
    } else if (req.body?.action !== 'reject') {
      return res.status(400).json({ error: 'Action must be approve or reject' });
    }
    await group.save();
    await publishGroupUpdate(group);
    if (req.body?.action === 'approve') {
      await createNotification({
        userId: requesterId,
        fromUserId: req.user.id,
        type: 'GROUP_JOIN_APPROVED',
        groupId: group._id,
        message: 'Your request to join a group was approved.',
        idempotencyKey: `group-approved:${group._id}:${requesterId}:${Date.now()}`,
      });
    }
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Review group join request error:', error.message);
    return res.status(500).json({ error: 'Unable to review join request' });
  }
};

export const inviteGroupMember = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const targetId = String(req.body?.userId || '');
    const actor = group && memberOf(group, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    if (!actor || (group.groupSettings?.whoCanAddMembers !== 'members' && !isAdmin(actor))) return res.status(403).json({ error: 'You cannot invite members' });
    if (!validId(targetId) || memberOf(group, targetId)) return res.status(400).json({ error: 'Invalid or existing group member' });
    if (await hasBlockedGroup(targetId, group._id)) return res.status(403).json({ error: 'This user has blocked the group' });
    if (!(await canAddUser(req.user.id, targetId))) return res.status(403).json({ error: 'This user does not allow group invitations from you' });
    const existing = group.groupInvitations.find((invite) => normalizeId(invite.userId) === targetId && invite.status === 'pending');
    if (!existing) group.groupInvitations.push({ userId: targetId, invitedBy: req.user.id });
    await group.save();
    await publishConversationUpdate(targetId, group.conversationId);
    if (!existing) {
      await createNotification({
        userId: targetId,
        fromUserId: req.user.id,
        type: 'GROUP_INVITATION',
        groupId: group._id,
        message: 'You were invited to join a group.',
        idempotencyKey: `group-invitation:${group._id}:${targetId}:${Date.now()}`,
      });
    }
    return res.status(201).json({ success: true, message: 'Invitation sent' });
  } catch (error) {
    console.error('Invite group member error:', error.message);
    return res.status(500).json({ error: 'Unable to send group invitation' });
  }
};

export const respondToGroupInvitation = async (req, res) => {
  try {
    const group = await Message.findOne({ _id: req.params.groupId, isGroup: true });
    if (!group) return res.status(404).json({ error: 'Group invitation not found' });
    const invitation = group.groupInvitations.find((item) => normalizeId(item.userId) === String(req.user.id) && item.status === 'pending');
    if (!invitation) return res.status(404).json({ error: 'Pending group invitation not found' });
    if (!['accept', 'decline'].includes(req.body?.action)) return res.status(400).json({ error: 'Action must be accept or decline' });
    if (req.body?.action === 'accept' && await hasBlockedGroup(req.user.id, group._id)) return res.status(403).json({ error: 'You have blocked this group' });
    invitation.status = req.body.action === 'accept' ? 'accepted' : 'declined';
    if (req.body.action === 'accept') {
      if (group.groupMembers.length >= MAX_MEMBERS) return res.status(409).json({ error: 'Group has reached its member limit' });
      group.groupMembers.push({ userId: req.user.id, role: 'member', lastReadAt: new Date() });
      group.participants.push(req.user.id);
    }
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, group: groupPayload(group) });
  } catch (error) {
    console.error('Respond to group invitation error:', error.message);
    return res.status(500).json({ error: 'Unable to respond to group invitation' });
  }
};

export const listGroupInvitations = async (req, res) => {
  try {
    const groups = await Message.find({
      isGroup: true,
      groupInvitations: {
        $elemMatch: { userId: req.user.id, status: 'pending' },
      },
    })
      .select('groupName groupImage groupMembers groupInvitations')
      .lean();
    const invitations = groups.map((group) => ({
      groupId: group._id,
      groupName: group.groupName,
      groupImage: group.groupImage,
      invitedBy: group.groupInvitations.find((invite) => normalizeId(invite.userId) === String(req.user.id) && invite.status === 'pending')?.invitedBy,
    }));
    return res.status(200).json({ success: true, invitations });
  } catch (error) {
    console.error('List group invitations error:', error.message);
    return res.status(500).json({ error: 'Unable to load group invitations' });
  }
};

export const muteGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const member = group && memberOf(group, req.user.id);
    if (!group || !member) return res.status(404).json({ error: 'Group not found' });
    const duration = Number(req.body?.durationHours);
    if (!Number.isFinite(duration) || duration < 0 || duration > 8760) return res.status(400).json({ error: 'Mute duration must be from 0 to 8760 hours' });
    member.mutedUntil = duration === 0 ? null : new Date(Date.now() + duration * 3600000);
    await group.save();
    return res.status(200).json({ success: true, mutedUntil: member.mutedUntil });
  } catch (error) {
    console.error('Mute group error:', error.message);
    return res.status(500).json({ error: 'Unable to update group mute settings' });
  }
};

export const reportGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const reason = String(req.body?.reason || 'Other').trim().slice(0, 100);
    const details = String(req.body?.details || '').trim().slice(0, 1000);
    const report = await Report.create({
      contentType: 'group',
      contentId: String(group._id),
      reporterUserId: req.user.id,
      reason,
      details: details || `Reported group: ${group.groupName}`,
    });
    return res.status(201).json({ success: true, message: 'Group reported', report });
  } catch (error) {
    console.error('Report group error:', error.message);
    return res.status(500).json({ error: 'Unable to report group' });
  }
};

export const blockGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    const member = memberOf(group, req.user.id);
    if (member?.role === 'main_admin') return res.status(409).json({ error: 'Transfer group ownership before blocking this group' });
    const user = await User.findById(req.user.id).select('+blockedGroupIds');
    if (!user) return res.status(404).json({ error: 'User not found' });
    user.blockedGroupIds ??= [];
    if (!user.blockedGroupIds.some((id) => normalizeId(id) === String(group._id))) {
      user.blockedGroupIds.push(group._id);
    }
    group.groupMembers = group.groupMembers.filter((entry) => normalizeId(entry.userId) !== String(req.user.id));
    group.groupInvitations = group.groupInvitations.filter((entry) => normalizeId(entry.userId) !== String(req.user.id));
    group.groupJoinRequests = group.groupJoinRequests.filter((entry) => normalizeId(entry.userId) !== String(req.user.id));
    group.participants = group.participants.filter((id) => normalizeId(id) !== String(req.user.id));
    await group.save();
    await user.save();
    await publishGroupUpdate(group);
    await publishConversationUpdate(req.user.id, group.conversationId);
    return res.status(200).json({ success: true, message: 'Group blocked' });
  } catch (error) {
    console.error('Block group error:', error.message);
    return res.status(500).json({ error: 'Unable to block group' });
  }
};

export const updateGroupPrivacy = async (req, res) => {
  try {
    const preference = String(req.body?.canBeAddedBy || '');
    if (!['everyone', 'following', 'nobody'].includes(preference)) {
      return res.status(400).json({ error: 'canBeAddedBy must be everyone, following, or nobody' });
    }
    await User.updateOne(
      { _id: req.user.id },
      { $set: { 'groupPrivacy.canBeAddedBy': preference } },
    );
    return res.status(200).json({ success: true, groupPrivacy: { canBeAddedBy: preference } });
  } catch (error) {
    console.error('Update group privacy error:', error.message);
    return res.status(500).json({ error: 'Unable to update group privacy settings' });
  }
};

export const getGroupPrivacy = async (req, res) => {
  try {
    const user = await User.findById(req.user.id).select('groupPrivacy').lean();
    return res.status(200).json({
      success: true,
      groupPrivacy: { canBeAddedBy: user?.groupPrivacy?.canBeAddedBy ?? 'everyone' },
    });
  } catch (error) {
    console.error('Get group privacy error:', error.message);
    return res.status(500).json({ error: 'Unable to load group privacy settings' });
  }
};

export const pinGroupMessage = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    const member = group && memberOf(group, req.user.id);
    if (!group || !member) return res.status(404).json({ error: 'Group not found' });
    if (!isAdmin(member)) return res.status(403).json({ error: 'Only group admins can pin messages' });
    if (!validId(req.params.messageId)) return res.status(400).json({ error: 'Invalid message ID' });
    const message = await ChatMessage.findOne({ _id: req.params.messageId, conversationId: group.conversationId });
    if (!message) return res.status(404).json({ error: 'Message not found in this group' });
    const pinned = group.groupPinnedMessageIds.some((id) => normalizeId(id) === req.params.messageId);
    if (pinned) group.groupPinnedMessageIds = group.groupPinnedMessageIds.filter((id) => normalizeId(id) !== req.params.messageId);
    else group.groupPinnedMessageIds.push(req.params.messageId);
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, pinned: !pinned, groupPinnedMessageIds: group.groupPinnedMessageIds });
  } catch (error) {
    console.error('Pin group message error:', error.message);
    return res.status(500).json({ error: 'Unable to pin group message' });
  }
};

export const toggleGroupMessageReaction = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group || !memberOf(group, req.user.id)) {
      return res.status(404).json({ error: 'Group not found' });
    }
    if (!validId(req.params.messageId)) {
      return res.status(400).json({ error: 'Invalid message ID' });
    }
    const emoji = String(req.body?.emoji || '');
    if (!GROUP_REACTIONS.has(emoji)) {
      return res.status(400).json({ error: 'Unsupported message reaction' });
    }
    const message = await ChatMessage.findOne({
      _id: req.params.messageId,
      conversationId: group.conversationId,
    });
    if (!message) return res.status(404).json({ error: 'Message not found in this group' });
    const existing = message.reactions.find(
      (reaction) => normalizeId(reaction.userId) === String(req.user.id),
    );
    if (existing?.emoji === emoji) {
      message.reactions = message.reactions.filter(
        (reaction) => normalizeId(reaction.userId) !== String(req.user.id),
      );
    } else if (existing) {
      existing.emoji = emoji;
    } else {
      message.reactions.push({ userId: req.user.id, emoji });
    }
    await message.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, reactions: message.reactions });
  } catch (error) {
    console.error('Toggle group message reaction error:', error.message);
    return res.status(500).json({ error: 'Unable to update message reaction' });
  }
};

export const deleteGroupMessage = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group || !memberOf(group, req.user.id)) {
      return res.status(404).json({ error: 'Group not found' });
    }
    if (!validId(req.params.messageId)) {
      return res.status(400).json({ error: 'Invalid message ID' });
    }
    const message = await ChatMessage.findOne({
      _id: req.params.messageId,
      conversationId: group.conversationId,
    });
    if (!message) return res.status(404).json({ error: 'Message not found in this group' });
    if (normalizeId(message.senderId) !== String(req.user.id)) {
      return res.status(403).json({ error: 'You can only delete your own messages' });
    }

    await ChatMessage.deleteOne({ _id: message._id });
    group.groupPinnedMessageIds = group.groupPinnedMessageIds.filter(
      (id) => normalizeId(id) !== String(message._id),
    );
    const latestMessage = await ChatMessage.findOne({
      conversationId: group.conversationId,
    }).sort({ createdAt: -1, _id: -1 });
    group.lastMessage = latestMessage
      ? latestMessage.content ||
        latestMessage.attachment?.name ||
        latestMessage.attachment?.caption ||
        `${latestMessage.messageType} message`
      : '';
    group.lastMessageType = latestMessage?.messageType ?? 'text';
    group.lastMessageTime = latestMessage?.createdAt ?? new Date();
    group.updatedAt = new Date();
    await group.save();
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, message: 'Message deleted' });
  } catch (error) {
    console.error('Delete group message error:', error.message);
    return res.status(500).json({ error: 'Unable to delete group message' });
  }
};

export const deleteGroup = async (req, res) => {
  try {
    const group = await findGroup(req.params.groupId, req.user.id);
    if (!group) return res.status(404).json({ error: 'Group not found' });
    if (memberOf(group, req.user.id)?.role !== 'main_admin') return res.status(403).json({ error: 'Only the main admin can delete this group' });
    await Promise.all([
      ChatMessage.deleteMany({ conversationId: group.conversationId }),
      Message.deleteOne({ _id: group._id, isGroup: true }),
    ]);
    await publishGroupUpdate(group);
    return res.status(200).json({ success: true, message: 'Group deleted' });
  } catch (error) {
    console.error('Delete group error:', error.message);
    return res.status(500).json({ error: 'Unable to delete group' });
  }
};
