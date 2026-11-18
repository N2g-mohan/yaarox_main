import mongoose from 'mongoose';
const challengeTemplateSchema = new mongoose.Schema(
  {
    title: {
      type: String,
      required: true,
      trim: true,
    },

    category: {
      type: String,
      required: true,
      index: true,
    },

    description: {
      type: String,
      default: '',
      trim: true,
    },

    difficulty: {
      type: String,
      enum: ['easy', 'medium', 'hard', 'expert'],
      default: 'easy',
    },

    // NEW
    type: {
      type: String,
      enum: ['fixed', 'personalized', 'ai_recommended'],
      default: 'fixed',
      index: true,
    },

    // Challenge lifecycle
    status: {
      type: String,
      enum: ['draft', 'published', 'active', 'completed', 'expired', 'archived'],
      default: 'draft',
      index: true,
    },

    duration: {
      type: Number,
      default: 1,
      min: 1,
    },

    durationUnit: {
      type: String,
      enum: ['hours', 'days', 'weeks', 'monthly'],
      default: 'days',
    },

    taskMode: {
      type: String,
      enum: ['single', 'daily'],
      default: 'single',
      index: true,
    },

    startAt: {
      type: Date,
      default: null,
    },

    endAt: {
      type: Date,
      default: null,
    },

    // Total reward shown by challenge
    totalRoxReward: {
      type: Number,
      default: 0,
      min: 0,
    },

    totalXpReward: {
      type: Number,
      default: 0,
      min: 0,
    },

    // Existing quiz/daily fields can remain
    quizQuestions: {
      type: [
        {
          questionId: {
            type: String,
            required: true,
            trim: true,
          },

          question: {
            type: String,
            required: true,
            trim: true,
          },

          options: {
            type: [String],
            required: true,
            validate: {
              validator: (value) => value.length >= 2,
              message: 'A quiz question must have at least 2 options',
            },
          },

          correctAnswer: {
            type: String,
            required: true,
            trim: true,
          },
        },
      ],
      default: [],
    },

    dailySteps: {
      type: Array,
      default: [],
    },

    image: {
      type: String,
      default: '',
    },

    isFeatured: {
      type: Boolean,
      default: false,
    },

    createdBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

const ChallengeTemplate = mongoose.model(
  'ChallengeTemplate',
  challengeTemplateSchema
);

export default ChallengeTemplate;