import express from 'express';
import {
  sendMessage,
  uploadChatMedia,
  getConversation,
  getAllConversations,
  deleteConversation,
  deleteMessage,
  markAsRead,
} from '../controllers/messageController.js';
import { protect } from '../middlewares/auth.js';
import { uploadImage, uploadVideo } from '../middlewares/multer.js';
import {
  sendMessageRateLimiter,
  chatListRateLimiter,
  readMessageRateLimiter,
} from '../middlewares/rateLimiter.js';

const router = express.Router();

// 💬 MESSAGE Routes
router.post('/upload', protect, (req, res, next) => {
  const type = String(req.body?.type || req.query?.type || '').toLowerCase();
  if (type === 'video') {
    return uploadVideo(req, res, next);
  }
  return uploadImage(req, res, next);
}, uploadChatMedia);
router.post('/', protect, sendMessageRateLimiter, sendMessage); // Send message
router.get('/conversations', protect, chatListRateLimiter, getAllConversations); // Get all conversations
router.get('/:otherUserId', protect, chatListRateLimiter, getConversation); // Get conversation with specific user
router.delete('/:messageId', protect, sendMessageRateLimiter, deleteMessage); // Delete message
router.delete('/conversation/:otherUserId', protect, sendMessageRateLimiter, deleteConversation); // Delete entire chat conversation
router.put('/:messageId/read', protect, readMessageRateLimiter, markAsRead); // Mark message as read

export default router;
