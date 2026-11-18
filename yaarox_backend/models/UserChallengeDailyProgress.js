import mongoose from 'mongoose';

const userChallengeDailyProgressSchema =
  new mongoose.Schema(
    {
      userChallengeId: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'UserChallenge',
        required: true,
        index: true,
      },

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

      dayNumber: {
        type: Number,
        required: true,
        min: 1,
        max: 30,
        validate: {
          validator: Number.isInteger,
          message: 'dayNumber must be an integer',
        },
      },

      date: {
        type: Date,
        required: true,
      },

      status: {
        type: String,
        enum: [
          'pending',
          'completed',
          'missed',
        ],
        default: 'pending',
        index: true,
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

      completedAt: {
        type: Date,
        default: null,
      },
    },
    {
      timestamps: true,
    }
  );

userChallengeDailyProgressSchema.index(
  {
    userChallengeId: 1,
    dayNumber: 1,
  },
  {
    unique: true,
  }
);

userChallengeDailyProgressSchema.index(
  {
    challengeId: 1,
    date: 1,
  }
);

const UserChallengeDailyProgress =
  mongoose.model(
    'UserChallengeDailyProgress',
    userChallengeDailyProgressSchema
  );

export default UserChallengeDailyProgress;