import mongoose from 'mongoose';

const battleSchema = new mongoose.Schema(
  {
    challengerId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    opponentId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    status: {
      type: String,
      enum: [
        'pending',
        'active',
        'completed',
        'cancelled',
      ],
      default: 'pending',
      index: true,
    },

    winnerId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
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
  },
  {
    timestamps: true,
  }
);

battleSchema.index({
  challengerId: 1,
  opponentId: 1,
  createdAt: -1,
});

const Battle = mongoose.model(
  'Battle',
  battleSchema
);

export default Battle;