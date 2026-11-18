import mongoose from 'mongoose';

const teamSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      required: true,
      trim: true,
      minlength: 1,
      maxlength: 100,
    },

    createdBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    maxMembers: {
      type: Number,
      default: 3,
      min: 1,
    },

    status: {
      type: String,
      enum: [
        'forming',
        'active',
        'completed',
        'disbanded',
      ],
      default: 'forming',
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

teamSchema.index({
  createdBy: 1,
  createdAt: -1,
});

const Team = mongoose.model(
  'Team',
  teamSchema
);

export default Team;
