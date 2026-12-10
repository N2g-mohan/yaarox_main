import express from 'express';
import {
  sendMessage,
  uploadChatMedia,
  getConversation,
  getAllConversations,
  deleteConversation,
  deleteMessage,
  hideChatMedia,
  markAsRead,
  updateConversationPrivacy,
  getUnreadMessageCount,
  acknowledgeUnreadMessageInbox,
  streamUnreadMessageCount,
  setConversationTyping,
  muteConversation,
  reportChatUser,
} from '../controllers/messageController.js';
import { protect } from '../middlewares/auth.js';
import { uploadAudio, uploadImage, uploadVideo } from '../middlewares/multer.js';
import {
  sendMessageRateLimiter,
  chatListRateLimiter,
  readMessageRateLimiter,
} from '../middlewares/rateLimiter.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import {
  addGroupMember,
  blockGroup,
  createGroup,
  createGroupInviteLink,
  deleteGroupMessage,
  deleteGroup,
  getGroup,
  inviteGroupMember,
  joinGroupByLink,
  leaveGroup,
  listGroupInvitations,
  muteGroup,
  pinGroupMessage,
  removeGroupMember,
  reportGroup,
  requestGroupJoin,
  respondToGroupInvitation,
  reviewGroupJoinRequest,
  sendGroupMessage,
  setGroupTyping,
  setGroupMemberRole,
  toggleGroupMessageReaction,
  transferGroupOwnership,
  updateGroupPrivacy,
  getGroupPrivacy,
  updateGroup,
} from '../controllers/groupChatController.js';

const router = express.Router();

// 💬 MESSAGE Routes
router.post('/upload', protect, (req, res, next) => {
  const type = String(req.query?.type || req.body?.type || '').toLowerCase();
  if (type === 'video') {
    return uploadVideo(req, res, next);
  }
  if (type === 'audio') {
    return uploadAudio(req, res, next);
  }
  return uploadImage(req, res, next);
}, uploadChatMedia);
router.post('/', protect, sendMessageRateLimiter, sendMessage); // Send message
router.get('/unread/events', protect, streamUnreadMessageCount);
router.get('/unread/count', protect, getUnreadMessageCount);
router.post('/unread/acknowledge', protect, acknowledgeUnreadMessageInbox);
router.get('/groups/invitations', protect, listGroupInvitations);
router.get('/groups/privacy', protect, getGroupPrivacy);
router.put('/groups/privacy', protect, sendMessageRateLimiter, updateGroupPrivacy);
router.post('/groups/join/:token', protect, sendMessageRateLimiter, joinGroupByLink);
router.post('/groups', protect, sendMessageRateLimiter, createGroup);
router.get('/groups/:groupId', protect, chatListRateLimiter, getGroup);
router.post('/groups/:groupId/messages', protect, sendMessageRateLimiter, sendGroupMessage);
router.put('/groups/:groupId/typing', protect, setGroupTyping);
router.patch('/groups/:groupId', protect, sendMessageRateLimiter, updateGroup);
router.post('/groups/:groupId/members', protect, sendMessageRateLimiter, addGroupMember);
router.delete('/groups/:groupId/members/:memberId', protect, sendMessageRateLimiter, removeGroupMember);
router.patch('/groups/:groupId/members/:memberId/role', protect, sendMessageRateLimiter, setGroupMemberRole);
router.post('/groups/:groupId/leave', protect, sendMessageRateLimiter, leaveGroup);
router.post('/groups/:groupId/ownership', protect, sendMessageRateLimiter, transferGroupOwnership);
router.post('/groups/:groupId/invite-link', protect, sendMessageRateLimiter, createGroupInviteLink);
router.post('/groups/:groupId/invitations', protect, sendMessageRateLimiter, inviteGroupMember);
router.post('/groups/:groupId/invitations/respond', protect, sendMessageRateLimiter, respondToGroupInvitation);
router.post('/groups/:groupId/join-requests', protect, sendMessageRateLimiter, requestGroupJoin);
router.post('/groups/:groupId/join-requests/:memberId', protect, sendMessageRateLimiter, reviewGroupJoinRequest);
router.put('/groups/:groupId/mute', protect, sendMessageRateLimiter, muteGroup);
router.post('/groups/:groupId/report', protect, sendMessageRateLimiter, reportGroup);
router.post('/groups/:groupId/block', protect, sendMessageRateLimiter, blockGroup);
router.put('/groups/:groupId/messages/:messageId/pin', protect, sendMessageRateLimiter, pinGroupMessage);
router.post('/groups/:groupId/messages/:messageId/reactions', protect, sendMessageRateLimiter, toggleGroupMessageReaction);
router.delete('/groups/:groupId/messages/:messageId', protect, sendMessageRateLimiter, deleteGroupMessage);
router.delete('/groups/:groupId', protect, sendMessageRateLimiter, deleteGroup);
router.get('/conversations', protect, chatListRateLimiter, getAllConversations); // Get all conversations
router.put('/:otherUserId/mute', validateObjectId('otherUserId'), protect, sendMessageRateLimiter, muteConversation);
router.post('/users/:userId/report', validateObjectId('userId'), protect, sendMessageRateLimiter, reportChatUser);
router.post('/:otherUserId/privacy', validateObjectId('otherUserId'), protect, sendMessageRateLimiter, updateConversationPrivacy);
router.put('/:otherUserId/typing', validateObjectId('otherUserId'), protect, setConversationTyping);
router.get('/:otherUserId', validateObjectId('otherUserId'), protect, chatListRateLimiter, getConversation); // Get conversation with specific user
router.delete('/:messageId', validateObjectId('messageId'), protect, sendMessageRateLimiter, deleteMessage); // Delete message
router.post('/:messageId/hide-media', validateObjectId('messageId'), protect, sendMessageRateLimiter, hideChatMedia);
router.delete('/conversation/:otherUserId', validateObjectId('otherUserId'), protect, sendMessageRateLimiter, deleteConversation); // Delete entire chat conversation
router.put('/:messageId/read', validateObjectId('messageId'), protect, readMessageRateLimiter, markAsRead); // Mark message as read

export default router;
