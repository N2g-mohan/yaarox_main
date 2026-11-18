import mongoose from "mongoose";

const roxTransactionSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    type: {
      type: String,
      enum: [
        'challenge_reward',
        'task_reward',
        'reward_redemption',
        'creator_boost',
        'streak_freeze',
        'admin_adjustment',
        'refund',
      ],
      required: true,
      index: true,
    },

    amount: {
      type: Number,
      required: true,
    },

    sourceId: {
      type: mongoose.Schema.Types.ObjectId,
      default: null,
    },

    sourceType: {
      type: String,
      default: null,
    },

    balanceAfter: {
      type: Number,
      required: true,
      min: 0,
    },

    description: {
      type: String,
      default: '',
      trim: true,
    },

    idempotencyKey: {
      type: String,
      required: true,
      unique: true,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

const RoxTransaction = mongoose.model(
  'RoxTransaction',
  roxTransactionSchema
);

export default RoxTransaction;
