import mongoose from 'mongoose';

const PostViewAnalyticsSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    postId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Post',
      required: true,
      index: true,
    },
    sessionId: {
      type: String,
      default: '',
      index: true,
    },
    duration: {
      type: Number,
      default: 0,
    },
    watchDuration: {
      type: Number,
      default: 0,
    },
    watchPercentage: {
      type: Number,
      default: 0,
    },
    completed: {
      type: Boolean,
      default: false,
    },
    replay: {
      type: Boolean,
      default: false,
    },
    firstViewedAt: {
      type: Date,
      default: Date.now,
    },
    lastViewedAt: {
      type: Date,
      default: Date.now,
    },
    source: {
      type: String,
      default: 'feed',
    },
    createdAt: {
      type: Date,
      default: Date.now,
      index: true,
    },
  },
  { timestamps: true }
);

PostViewAnalyticsSchema.index({ postId: 1, userId: 1, createdAt: 1 });

export default mongoose.model('PostViewAnalytics', PostViewAnalyticsSchema);
