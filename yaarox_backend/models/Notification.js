import mongoose from 'mongoose';

export const NOTIFICATION_TYPES = Object.freeze([
  'FOLLOW',
  'FOLLOW_REQUEST',
  'FOLLOW_ACCEPTED',
  'POST_LIKE',
  'POST_COMMENT',
  'COMMENT_REPLY',
  'POST_MENTION',
  'POST_SHARE',
  'REEL_LIKE',
  'REEL_COMMENT',
  'STORY_MENTION',
  'STORY_REPLY',
  'STORY_REACTION',
  'GROUP_INVITATION',
  'GROUP_JOIN_APPROVED',
  'GROUP_MENTION',
  'GROUP_ROLE_CHANGED',
  'ACCOUNT_VERIFIED',
  'SECURITY_ALERT',
  'SYSTEM_ANNOUNCEMENT',
]);

const NotificationSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    fromUserId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    type: {
      type: String,
      enum: [
        ...NOTIFICATION_TYPES,
        'like',
        'comment',
        'follow',
        'share',
        'mention',
      ],
      required: true,
    },
    postId: { type: mongoose.Schema.Types.ObjectId, ref: 'Post', default: null },
    reelId: { type: mongoose.Schema.Types.ObjectId, ref: 'Reel', default: null },
    storyId: { type: mongoose.Schema.Types.ObjectId, ref: 'Story', default: null },
    groupId: { type: mongoose.Schema.Types.ObjectId, ref: 'Message', default: null },
    commentId: { type: mongoose.Schema.Types.ObjectId, default: null },
    title: { type: String, default: '', maxlength: 120 },
    message: { type: String, default: '', maxlength: 500 },
    data: { type: mongoose.Schema.Types.Mixed, default: () => ({}) },
    idempotencyKey: { type: String, default: undefined, maxlength: 200 },
    isRead: { type: Boolean, default: false },
    pushStatus: {
      type: String,
      enum: ['pending', 'sending', 'delivered', 'failed', 'disabled'],
      default: 'pending',
    },
    pushAttempts: { type: Number, default: 0 },
    pushLastAttemptAt: { type: Date, default: null },
  },
  { timestamps: true },
);

NotificationSchema.index({ userId: 1, createdAt: -1 });
NotificationSchema.index({ userId: 1, isRead: 1, createdAt: -1 });
NotificationSchema.index(
  { userId: 1, idempotencyKey: 1 },
  { unique: true, partialFilterExpression: { idempotencyKey: { $type: 'string' } } },
);

const Notification = mongoose.model('Notification', NotificationSchema);
export default Notification;
