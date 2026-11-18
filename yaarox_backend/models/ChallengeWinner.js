import mongoose from 'mongoose';

const { Schema } = mongoose;

/*
|--------------------------------------------------------------------------
| Challenge Winner
|--------------------------------------------------------------------------
|
| Stores the officially selected winner for a challenge/winner category.
|
| Winner selection must be idempotent:
| one challenge + one winnerType = one winner record.
|
*/

const challengeWinnerSchema = new Schema(
  {
    challengeId: {
      type: Schema.Types.ObjectId,
      ref: 'ChallengeTemplate',
      required: true,
      index: true,
    },

    winnerUserId: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    winnerUserChallengeId: {
      type: Schema.Types.ObjectId,
      ref: 'UserChallenge',
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Winner Type
    |--------------------------------------------------------------------------
    |
    | challenge      → challenge-specific winner
    | weekly         → weekly winner
    | monthly        → monthly winner
    | highest_streak → highest streak winner
    | luckiest       → luckiest user
    | top_creator    → top creator
    |
    */

    winnerType: {
      type: String,
      enum: [
        'challenge',
        'weekly',
        'monthly',
        'highest_streak',
        'luckiest',
        'top_creator',
      ],
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Final Rank
    |--------------------------------------------------------------------------
    */

    rank: {
      type: Number,
      required: true,
      min: 1,
    },

    /*
    |--------------------------------------------------------------------------
    | Winning Metrics
    |--------------------------------------------------------------------------
    |
    | Stores the metrics used at the exact moment of winner selection.
    | This gives us an immutable audit snapshot.
    |
    */

    winningMetrics: {
      completedDays: {
        type: Number,
        min: 0,
      },

      missedDays: {
        type: Number,
        min: 0,
      },

      completionPercentage: {
        type: Number,
        min: 0,
        max: 100,
      },

      earnedRox: {
        type: Number,
        min: 0,
      },

      earnedXp: {
        type: Number,
        min: 0,
      },

      streak: {
        type: Number,
        min: 0,
      },

      score: {
        type: Number,
        min: 0,
      },
    },

    /*
    |--------------------------------------------------------------------------
    | Selection Metadata
    |--------------------------------------------------------------------------
    */

    selectedAt: {
      type: Date,
      required: true,
      default: Date.now,
      immutable: true,
    },

    status: {
      type: String,
      enum: ['selected', 'revoked'],
      default: 'selected',
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

/*
|--------------------------------------------------------------------------
| Idempotency / Duplicate Protection
|--------------------------------------------------------------------------
|
| Only one winner can exist for the same challenge + winner type.
|
*/

challengeWinnerSchema.index(
  {
    challengeId: 1,
    winnerType: 1,
  },
  {
    unique: true,
  }
);

/*
|--------------------------------------------------------------------------
| Winner Lookup
|--------------------------------------------------------------------------
*/

challengeWinnerSchema.index({
  winnerUserId: 1,
  winnerType: 1,
  selectedAt: -1,
});

/*
|--------------------------------------------------------------------------
| Challenge Winner History / Audit
|--------------------------------------------------------------------------
*/

challengeWinnerSchema.index({
  challengeId: 1,
  selectedAt: -1,
});

const ChallengeWinner =
  mongoose.models.ChallengeWinner ||
  mongoose.model(
    'ChallengeWinner',
    challengeWinnerSchema
  );

export default ChallengeWinner;