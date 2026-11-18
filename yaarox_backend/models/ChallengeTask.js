import mongoose from 'mongoose';
const challengeTaskSchema = new mongoose.Schema(
  {
    challengeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'ChallengeTemplate',
      required: true,
      index: true,
    },

    type: {
      type: String,
      required: true,
      enum: [
        'PROFILE_NAME',
        'PROFILE_BIO',
        'PROFILE_PHOTO',

        'CREATE_POST',
        'CREATE_REEL',

        'LIKE_CONTENT',
        'COMMENT_CONTENT',
        'SHARE_CONTENT',
        'SAVE_CONTENT',

        'FOLLOW_USERS',
        'GAIN_FOLLOWERS',

        'QUIZ_COMPLETE',
        'QUIZ_SCORE',

        'LEARNING_COMPLETE',

        'DAILY_CHECKIN',
        'STREAK',

        'BATTLE_PARTICIPATION',
        'BATTLE_WIN',

        'TEAM_JOIN',
        'TEAM_CONTRIBUTION',
      ],
      index: true,
    },

    title: {
      type: String,
      required: true,
      trim: true,
    },

    description: {
      type: String,
      default: '',
      trim: true,
    },

    // Example:
    // 1 reel
    // 5 followers
    // 10 likes
    target: {
      type: Number,
      default: 1,
      min: 1,
    },

    unit: {
      type: String,
      default: 'count',
      trim: true,
    },

    // Server-side verification configuration
    verificationRule: {
      type: String,
      required: true,
      trim: true,
    },

    roxReward: {
      type: Number,
      default: 0,
      min: 0,
    },

    xpReward: {
      type: Number,
      default: 0,
      min: 0,
    },

    isRequired: {
      type: Boolean,
      default: true,
    },

    order: {
      type: Number,
      default: 0,
      min: 0,
    },

    isActive: {
      type: Boolean,
      default: true,
    },
  },
  {
    timestamps: true,
  }
);

challengeTaskSchema.index({
  challengeId: 1,
  order: 1,
});

const ChallengeTask = mongoose.model(
  'ChallengeTask',
  challengeTaskSchema
);

export default ChallengeTask;