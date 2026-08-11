import mongoose from 'mongoose';

const ChallengeProgressSchema = new mongoose.Schema(
  {
    challengeId: {
      type: String,
      required: true,
      trim: true,
    },
    category: {
      type: String,
      required: true,
      trim: true,
    },
    title: String,
    description: String,
    icon: String,
    type: String,
    currentProgress: {
      type: Number,
      default: 0,
      min: 0,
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
    },
    isCompleted: {
      type: Boolean,
      default: false,
    },
    isClaimed: {
      type: Boolean,
      default: false,
    },
    isUnlocked: {
      type: Boolean,
      default: true,
    },
    metadata: {
      type: mongoose.Schema.Types.Mixed,
      default: {},
    },
  },
  { _id: false },
);

const UserChallengeSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      unique: true,
    },
    xp: {
      type: Number,
      default: 0,
      min: 0,
    },
    coins: {
      type: Number,
      default: 0,
      min: 0,
    },
    level: {
      type: Number,
      default: 1,
      min: 1,
    },
    rank: {
      type: String,
      default: 'Rookie',
      trim: true,
    },
    rankPoints: {
      type: Number,
      default: 0,
      min: 0,
    },
    items: {
      type: [ChallengeProgressSchema],
      default: [],
    },
  },
  { timestamps: true },
);

const UserChallenge = mongoose.model('UserChallenge', UserChallengeSchema);
export default UserChallenge;
