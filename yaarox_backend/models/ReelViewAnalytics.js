import mongoose from 'mongoose';

const ReelViewAnalyticsSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    reelId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Reel',
      required: true,
      index: true,
    },
    sessionId: {
      type: String,
      default: '',
      index: true,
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

ReelViewAnalyticsSchema.index({ reelId: 1, userId: 1, createdAt: 1 });

export default mongoose.model('ReelViewAnalytics', ReelViewAnalyticsSchema);
