import mongoose from 'mongoose';
const userChallengeSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    challengeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'ChallengeTemplate',
      required: true,
      index: true,
    },

    status: {
      type: String,
      enum: [
        'joined',
        'in_progress',
        'completed',
        'expired',
        'abandoned',
      ],
      default: 'joined',
      index: true,
    },

    joinedAt: {
      type: Date,
      default: Date.now,
    },

    completedAt: {
      type: Date,
      default: null,
    },

    expiresAt: {
      type: Date,
      default: null,
    },

    totalRoxEarned: {
      type: Number,
      default: 0,
      min: 0,
    },

    totalXpEarned: {
      type: Number,
      default: 0,
      min: 0,
    },

    completedTaskCount: {
      type: Number,
      default: 0,
      min: 0,
    },

    totalTaskCount: {
      type: Number,
      default: 0,
      min: 0,
    },

    rewardClaimed: {
      type: Boolean,
      default: false,
    },

    rewardClaimedAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

userChallengeSchema.index(
  { userId: 1, challengeId: 1 },
  { unique: true }
);

const UserChallenge = mongoose.model(
  'UserChallenge',
  userChallengeSchema
);

export default UserChallenge;
