import mongoose from 'mongoose';

const userLearningProgressSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    learningId: {
      type: mongoose.Schema.Types.ObjectId,
      required: true,
      index: true,
    },

    status: {
      type: String,
      enum: ['not_started', 'in_progress', 'completed'],
      default: 'not_started',
      index: true,
    },

    progress: {
      type: Number,
      default: 0,
      min: 0,
    },

    startedAt: {
      type: Date,
      default: null,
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

userLearningProgressSchema.index(
  {
    userId: 1,
    learningId: 1,
  },
  {
    unique: true,
  }
);

const UserLearningProgress = mongoose.model(
  'UserLearningProgress',
  userLearningProgressSchema
);

export default UserLearningProgress;