import mongoose from 'mongoose';

const quizAnswerSchema = new mongoose.Schema(
  {
    questionId: {
      type: String,
      required: true,
      trim: true,
    },

    selectedAnswer: {
      type: String,
      default: null,
      trim: true,
    },

    isCorrect: {
      type: Boolean,
      default: false,
    },
  },
  {
    _id: false,
  }
);

const quizAttemptSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    userChallengeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'UserChallenge',
      required: true,
      index: true,
    },

    challengeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'ChallengeTemplate',
      required: true,
      index: true,
    },

    taskId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'ChallengeTask',
      required: true,
      index: true,
    },

    answers: {
      type: [quizAnswerSchema],
      default: [],
    },

    totalQuestions: {
      type: Number,
      required: true,
      min: 1,
    },

    answeredQuestions: {
      type: Number,
      default: 0,
      min: 0,
    },

    correctAnswers: {
      type: Number,
      default: 0,
      min: 0,
    },

    score: {
      type: Number,
      default: 0,
      min: 0,
      max: 100,
    },

    status: {
      type: String,
      enum: [
        'started',
        'completed',
        'abandoned',
      ],
      default: 'started',
      index: true,
    },

    startedAt: {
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

quizAttemptSchema.index({
  userId: 1,
  challengeId: 1,
});

quizAttemptSchema.index({
  userChallengeId: 1,
  taskId: 1,
});

/*
|--------------------------------------------------------------------------
| Active Attempt Concurrency Protection
|--------------------------------------------------------------------------
|
| A user can have multiple COMPLETED attempts over time,
| but only ONE active STARTED attempt for the same challenge task.
|
| This prevents:
|   Request A -> no active attempt
|   Request B -> no active attempt
|   Request A -> create
|   Request B -> create
|
| while still allowing a new attempt after the previous one
| has been completed.
|
*/
quizAttemptSchema.index(
  {
    userChallengeId: 1,
    taskId: 1,
  },
  {
    unique: true,
    partialFilterExpression: {
      status: 'started',
    },
  }
);

const QuizAttempt = mongoose.model(
  'QuizAttempt',
  quizAttemptSchema
);

export default QuizAttempt;