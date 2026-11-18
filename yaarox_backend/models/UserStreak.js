import mongoose from 'mongoose';

const userStreakSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      unique: true,
      index: true,
    },

    currentStreak: {
      type: Number,
      default: 0,
      min: 0,
    },

    bestStreak: {
      type: Number,
      default: 0,
      min: 0,
    },

    lastCheckinDate: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

const UserStreak = mongoose.model(
  'UserStreak',
  userStreakSchema
);

export default UserStreak;