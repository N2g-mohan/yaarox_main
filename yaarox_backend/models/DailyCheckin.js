import mongoose from 'mongoose';

const dailyCheckinSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    checkinDate: {
      type: Date,
      required: true,
      index: true,
    },

    checkedInAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
  }
);

/*
 * One check-in per user per calendar day.
 */
dailyCheckinSchema.index(
  {
    userId: 1,
    checkinDate: 1,
  },
  {
    unique: true,
  }
);

const DailyCheckin = mongoose.model(
  'DailyCheckin',
  dailyCheckinSchema
);

export default DailyCheckin;