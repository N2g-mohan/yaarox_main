import mongoose from 'mongoose';

const ChallengeTemplateSchema = new mongoose.Schema(
  {
    slug: {
      type: String,
      required: [true, 'Slug is required'],
      unique: true,
      trim: true,
    },
    category: {
      type: String,
      enum: ['daily', 'weekly', 'monthly', 'side', 'gamepass', 'adventure', 'mega'],
      required: true,
    },
    title: {
      type: String,
      required: [true, 'Title is required'],
      trim: true,
    },
    description: {
      type: String,
      default: '',
      trim: true,
    },
    icon: {
      type: String,
      default: 'auto_awesome_rounded',
    },
    type: {
      type: String,
      enum: ['upload', 'watch', 'engagement', 'social', 'challenge', 'streak', 'growth'],
      default: 'challenge',
    },
    targetProgress: {
      type: Number,
      default: 1,
      min: 0,
    },
    xpReward: {
      type: Number,
      default: 0,
      min: 0,
    },
    coinReward: {
      type: Number,
      default: 0,
      min: 0,
    },
    rewardText: {
      type: String,
      default: '',
      trim: true,
    },
    isSecret: {
      type: Boolean,
      default: false,
    },
    isActive: {
      type: Boolean,
      default: true,
    },
    isUnlocked: {
      type: Boolean,
      default: true,
    },
    theme: {
      type: String,
      default: null,
    },
    metadata: {
      type: mongoose.Schema.Types.Mixed,
      default: {},
    },
    order: {
      type: Number,
      default: 0,
    },
  },
  { timestamps: true },
);

const ChallengeTemplate = mongoose.model('ChallengeTemplate', ChallengeTemplateSchema);
export default ChallengeTemplate;
