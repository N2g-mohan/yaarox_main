import express from 'express';
import {
  getNotifications,
  markNotificationAsRead,
  markAllNotificationsAsRead,
  deleteNotification,
  getUnreadCount,
  getNotificationPreferences,
  updateNotificationPreferences,
  registerNotificationDevice,
  removeNotificationDevice,
  streamNotifications,
} from '../controllers/notificationController.js';
import { protect } from '../middlewares/auth.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';

const router = express.Router();

// 🔔 Notification Routes
router.get('/', protect, getNotifications);
router.get('/unread-count', protect, getUnreadCount);
router.get('/preferences', protect, getNotificationPreferences);
router.put('/preferences', protect, updateNotificationPreferences);
router.get('/stream', protect, streamNotifications);
router.post('/devices', protect, registerNotificationDevice);
router.delete('/devices', protect, removeNotificationDevice);
router.put('/read-all', protect, markAllNotificationsAsRead);
router.put('/:notificationId/read', validateObjectId('notificationId'), protect, markNotificationAsRead);
router.delete('/:notificationId', validateObjectId('notificationId'), protect, deleteNotification);

export default router;
