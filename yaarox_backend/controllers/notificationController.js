import Notification from '../models/Notification.js';
import User from '../models/User.js';

// ✅ CREATE NOTIFICATION
export const createNotification = async (userId, fromUserId, type, postId = null, reelId = null, message = '') => {
  try {
    if (userId === fromUserId.toString()) {
      return; // Don't notify user about their own actions
    }

    const activeSender = await User.exists({ _id: fromUserId });
    if (!activeSender) return;

    const notification = await Notification.create({
      userId,
      fromUserId,
      type,
      postId,
      reelId,
      message,
    });

    return notification;
  } catch (error) {
    console.error('❌ Create notification error:', error.message);
  }
};

// ✅ GET NOTIFICATIONS
export const getNotifications = async (req, res) => {
  try {
    const userId = req.user.id;

    const notifications = await Notification.find({ userId })
      .populate('fromUserId', 'username profilePicture')
      .populate('postId', 'title image')
      .populate('reelId', 'title')
      .sort({ createdAt: -1 })
      .limit(50);

    res.status(200).json({
      success: true,
      notifications: notifications.map((notification) => {
        const value = notification.toObject();
        if (!value.fromUserId) {
          value.fromUserId = {
            username: 'Deactivated Account',
            profilePicture: null,
            isDeactivated: true,
          };
        }
        return value;
      }),
    });
  } catch (error) {
    console.error('❌ Get notifications error:', error.message);
    res.status(500).json({ error: 'Error fetching notifications' });
  }
};

// ✅ MARK NOTIFICATION AS READ
export const markNotificationAsRead = async (req, res) => {
  try {
    const { notificationId } = req.params;

    const notification = await Notification.findByIdAndUpdate(
      notificationId,
      { isRead: true },
      { new: true }
    );

    if (!notification) {
      return res.status(404).json({ error: 'Notification not found' });
    }

    res.status(200).json({
      success: true,
      notification,
    });
  } catch (error) {
    console.error('❌ Mark notification read error:', error.message);
    res.status(500).json({ error: 'Error marking notification as read' });
  }
};

// ✅ DELETE NOTIFICATION
export const deleteNotification = async (req, res) => {
  try {
    const { notificationId } = req.params;
    const userId = req.user.id;

    const notification = await Notification.findOne({
      _id: notificationId,
      userId,
    });

    if (!notification) {
      return res.status(404).json({ error: 'Notification not found' });
    }

    await Notification.findByIdAndDelete(notificationId);

    res.status(200).json({
      success: true,
      message: 'Notification deleted successfully',
    });
  } catch (error) {
    console.error('❌ Delete notification error:', error.message);
    res.status(500).json({ error: 'Error deleting notification' });
  }
};

// ✅ GET UNREAD COUNT
export const getUnreadCount = async (req, res) => {
  try {
    const userId = req.user.id;

    const count = await Notification.countDocuments({
      userId,
      isRead: false,
    });

    res.status(200).json({
      success: true,
      unreadCount: count,
    });
  } catch (error) {
    console.error('❌ Get unread count error:', error.message);
    res.status(500).json({ error: 'Error fetching unread count' });
  }
};
