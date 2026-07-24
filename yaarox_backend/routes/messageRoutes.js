import express from 'express';
import {
  sendMessage,
  getConversation,
  getAllConversations,
  deleteConversation,
  deleteMessage,
  markAsRead,
} from '../controllers/messageController.js';
import { protect } from '../middlewares/auth.js';

const router = express.Router();

// 💬 MESSAGE Routes
router.post('/', protect, sendMessage); // Send message
router.get('/conversations', protect, getAllConversations); // Get all conversations
router.get('/:otherUserId', protect, getConversation); // Get conversation with specific user
router.delete('/:messageId', protect, deleteMessage); // Delete message
router.delete('/conversation/:otherUserId', protect, deleteConversation); // Delete entire chat conversation
router.put('/:messageId/read', protect, markAsRead); // Mark message as read

export default router;
