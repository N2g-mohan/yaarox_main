import mongoose from "mongoose";

const userChallengeTaskSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    userChallengeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'UserChallenge',
      required: true,
      index: true,
    },

    taskId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'ChallengeTask',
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
      index: true,
    },

    currentProgress: {
      type: Number,
      default: 0,
      min: 0,
    },

    targetProgress: {
      type: Number,
      default: 1,
      min: 1,
    },

    status: {
      type: String,
      enum: [
        'locked',
        'available',
        'in_progress',
        'pending_verification',
        'completed',
        'failed',
      ],
      default: 'available',
      index: true,
    },

    startedAt: {
      type: Date,
      default: null,
    },

    completedAt: {
      type: Date,
      default: null,
    },

    verifiedAt: {
      type: Date,
      default: null,
    },

    // Reference to the action/evidence used for verification
    evidenceType: {
      type: String,
      default: null,
    },

    evidenceId: {
      type: mongoose.Schema.Types.ObjectId,
      default: null,
    },

    rewardIssued: {
      type: Boolean,
      default: false,
    },

    rewardIssuedAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

userChallengeTaskSchema.index(
  {
    userChallengeId: 1,
    taskId: 1,
    dayNumber: 1,
  },
  {
    unique: true,
  }
);

userChallengeTaskSchema.index({
  userId: 1,
  taskId: 1,
  dayNumber: 1,
});

const UserChallengeTask = mongoose.model(
  'UserChallengeTask',
  userChallengeTaskSchema
);

export default UserChallengeTask;
