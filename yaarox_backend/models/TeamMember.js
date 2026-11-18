import mongoose from 'mongoose';

const teamMemberSchema = new mongoose.Schema(
  {
    teamId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Team',
      required: true,
      index: true,
    },

    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    role: {
      type: String,
      enum: [
        'leader',
        'member',
      ],
      default: 'member',
    },

    status: {
      type: String,
      enum: [
        'active',
        'left',
        'removed',
      ],
      default: 'active',
      index: true,
    },

    joinedAt: {
      type: Date,
      default: Date.now,
    },

    leftAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

teamMemberSchema.index(
  {
    teamId: 1,
    userId: 1,
  },
  {
    unique: true,
  }
);

const TeamMember = mongoose.model(
  'TeamMember',
  teamMemberSchema
);

export default TeamMember;