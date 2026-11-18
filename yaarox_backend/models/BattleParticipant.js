import mongoose from 'mongoose';

const battleParticipantSchema = new mongoose.Schema(
  {
    battleId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Battle',
      required: true,
      index: true,
    },

    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    status: {
      type: String,
      enum: [
        'joined',
        'active',
        'completed',
        'withdrawn',
      ],
      default: 'joined',
      index: true,
    },

    result: {
      type: String,
      enum: [
        'pending',
        'winner',
        'loser',
        'draw',
      ],
      default: 'pending',
    },

    score: {
      type: Number,
      default: 0,
      min: 0,
    },

    joinedAt: {
      type: Date,
      default: Date.now,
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

battleParticipantSchema.index(
  {
    battleId: 1,
    userId: 1,
  },
  {
    unique: true,
  }
);

const BattleParticipant = mongoose.model(
  'BattleParticipant',
  battleParticipantSchema
);

export default BattleParticipant;