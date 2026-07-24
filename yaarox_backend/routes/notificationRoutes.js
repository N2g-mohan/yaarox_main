import express from 'express';
import {
  getNotifications,
  markNotificationAsRead,
  deleteNotification,
  getUnreadCount,
} from '../controllers/notificationController.js';
import { protect } from '../middlewares/auth.js';

const router = express.Router();

// 🔔 Notification Routes
router.get('/', protect, getNotifications);
router.get('/unread-count', protect, getUnreadCount);
router.put('/:notificationId/read', protect, markNotificationAsRead);
router.delete('/:notificationId', protect, deleteNotification);

export default router;
