import mongoose from 'mongoose';

const teamContributionSchema = new mongoose.Schema(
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

    contributionType: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
      index: true,
    },

    referenceId: {
      type: mongoose.Schema.Types.ObjectId,
      default: null,
      index: true,
    },

    value: {
      type: Number,
      default: 1,
      min: 0,
    },

    contributedAt: {
      type: Date,
      default: Date.now,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

teamContributionSchema.index({
  teamId: 1,
  userId: 1,
  contributedAt: -1,
});

const TeamContribution = mongoose.model(
  'TeamContribution',
  teamContributionSchema
);

export default TeamContribution;