import mongoose from 'mongoose';
import { randomInt } from 'node:crypto';

import ChallengeWinner from '../models/ChallengeWinner.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';

import {
  getFullLeaderboard,
} from './leaderboardService.js';

/*
|--------------------------------------------------------------------------
| Constants
|--------------------------------------------------------------------------
*/

const MAX_MONTHLY_DAYS = 30;

/*
|--------------------------------------------------------------------------
| Winner Types
|--------------------------------------------------------------------------
*/

export const WINNER_TYPES = Object.freeze({
  CHALLENGE: 'challenge',
  WEEKLY: 'weekly',
  MONTHLY: 'monthly',
  HIGHEST_STREAK: 'highest_streak',
  LUCKIEST: 'luckiest',
  TOP_CREATOR: 'top_creator',
});

/*
|--------------------------------------------------------------------------
| Validation
|--------------------------------------------------------------------------
*/

const validateObjectId = (
  value,
  fieldName
) => {
  if (!mongoose.Types.ObjectId.isValid(value)) {
    throw new Error(`Invalid ${fieldName}`);
  }
};

const validateWinnerType = (
  winnerType
) => {
  if (
    !Object.values(WINNER_TYPES).includes(
      winnerType
    )
  ) {
    throw new Error('Invalid winner type');
  }
};

/*
|--------------------------------------------------------------------------
| Supported Winner Types
|--------------------------------------------------------------------------
*/

const SUPPORTED_SELECTION_WINNER_TYPES =
  new Set([
    WINNER_TYPES.CHALLENGE,
    WINNER_TYPES.WEEKLY,
    WINNER_TYPES.MONTHLY,
    WINNER_TYPES.HIGHEST_STREAK,
    WINNER_TYPES.LUCKIEST,
    WINNER_TYPES.TOP_CREATOR,
  ]);

/*
|--------------------------------------------------------------------------
| Resolve Effective Challenge Days
|--------------------------------------------------------------------------
|
| Monthly challenge = exactly 30 days.
|
*/

const resolveEffectiveDays = (
  challenge
) => {
  if (
    challenge.durationUnit === 'monthly'
  ) {
    return MAX_MONTHLY_DAYS;
  }

  if (
    challenge.durationUnit === 'days'
  ) {
    const days = Number(
      challenge.duration
    );

    return Number.isInteger(days) &&
      days > 0
      ? days
      : null;
  }

  return null;
};

/*
|--------------------------------------------------------------------------
| Winner Type Rules
|--------------------------------------------------------------------------
*/

const validateWinnerTypeChallenge = (
  challenge,
  winnerType
) => {
  if (
    !SUPPORTED_SELECTION_WINNER_TYPES.has(
      winnerType
    )
  ) {
    throw new Error(
      `Winner type '${winnerType}' is not implemented yet`
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Challenge Winner
  |--------------------------------------------------------------------------
  */

  if (
    winnerType === WINNER_TYPES.CHALLENGE
  ) {
    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Weekly Winner
  |--------------------------------------------------------------------------
  */

  if (
    winnerType === WINNER_TYPES.WEEKLY
  ) {
    const actualDays =
      challenge.durationUnit === 'days'
        ? Number(challenge.duration)
        : null;

    if (actualDays !== 7) {
      throw new Error(
        'Weekly winner requires a 7-day challenge'
      );
    }

    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Monthly Winner
  |--------------------------------------------------------------------------
  */

  if (
    winnerType === WINNER_TYPES.MONTHLY
  ) {
    if (
      challenge.durationUnit !== 'monthly'
    ) {
      throw new Error(
        'Monthly winner requires a monthly challenge'
      );
    }

    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Highest Streak Winner
  |--------------------------------------------------------------------------
  |
  | Requires a day-based challenge because
  | streak is calculated from daily progress.
  |
  */

  if (
    winnerType ===
    WINNER_TYPES.HIGHEST_STREAK
  ) {
    const totalDays =
      resolveEffectiveDays(challenge);

    if (!totalDays) {
      throw new Error(
        'Highest streak winner requires a day-based challenge'
      );
    }

    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Luckiest Winner
  |--------------------------------------------------------------------------
  |
  | Luckiest is a random participant selected
  | using cryptographically secure randomness.
  |
  */

  if (
    winnerType ===
    WINNER_TYPES.LUCKIEST
  ) {
    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Top Creator Winner
  |--------------------------------------------------------------------------
  |
  | Creator score is calculated from:
  |
  | - non-deleted posts
  | - published reels
  |
  | created during the challenge window.
  |
  */

  if (
    winnerType ===
    WINNER_TYPES.TOP_CREATOR
  ) {
    if (
      !challenge.startAt ||
      !challenge.endAt
    ) {
      throw new Error(
        'Top creator winner requires challenge start and end dates'
      );
    }

    return;
  }
};

/*
|--------------------------------------------------------------------------
| Get Challenge
|--------------------------------------------------------------------------
*/

const getChallenge = async (
  challengeId
) => {
  validateObjectId(
    challengeId,
    'challenge ID'
  );

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    ).lean();

  if (!challenge) {
    throw new Error(
      'Challenge not found'
    );
  }

  return challenge;
};

/*
|--------------------------------------------------------------------------
| Build Winning Metrics
|--------------------------------------------------------------------------
|
| Immutable snapshot saved inside ChallengeWinner.
|
*/

const buildWinningMetrics = (
  winner
) => {
  return {
    completedDays:
      Number(
        winner.completedDays
      ) || 0,

    missedDays:
      Number(
        winner.missedDays
      ) || 0,

    completionPercentage:
      Number(
        winner.completionPercentage
      ) || 0,

    earnedRox:
      Number(
        winner.totalRoxEarned
      ) || 0,

    earnedXp:
      Number(
        winner.totalXpEarned
      ) || 0,

    streak:
      Number(
        winner.streak
      ) || 0,

    score:
      Number(
        winner.score
      ) || 0,
  };
};

/*
|--------------------------------------------------------------------------
| Get Existing Winner
|--------------------------------------------------------------------------
*/

export const getWinner = async ({
  challengeId,
  winnerType,
}) => {
  validateObjectId(
    challengeId,
    'challenge ID'
  );

  validateWinnerType(
    winnerType
  );

  return ChallengeWinner.findOne({
    challengeId,
    winnerType,
    status: 'selected',
  })
    .populate(
      'winnerUserId',
      'name username profilePicture avatar'
    )
    .populate(
      'winnerUserChallengeId'
    )
    .lean();
};

/*
|--------------------------------------------------------------------------
| Calculate Highest Completed-Day Streak
|--------------------------------------------------------------------------
*/

const calculateHighestStreak = (
  dayNumbers
) => {
  if (!Array.isArray(dayNumbers)) {
    return 0;
  }

  const uniqueSortedDays = [
    ...new Set(
      dayNumbers
        .map(Number)
        .filter(
          (day) =>
            Number.isInteger(day) &&
            day > 0
        )
    ),
  ].sort((a, b) => a - b);

  if (!uniqueSortedDays.length) {
    return 0;
  }

  let highestStreak = 1;
  let currentStreak = 1;

  for (
    let i = 1;
    i < uniqueSortedDays.length;
    i += 1
  ) {
    if (
      uniqueSortedDays[i] ===
      uniqueSortedDays[i - 1] + 1
    ) {
      currentStreak += 1;

      if (
        currentStreak >
        highestStreak
      ) {
        highestStreak =
          currentStreak;
      }
    } else {
      currentStreak = 1;
    }
  }

  return highestStreak;
};

/*
|--------------------------------------------------------------------------
| Get Highest Streak Map
|--------------------------------------------------------------------------
|
| Returns:
|
| Map<UserChallengeId, highestCompletedDayStreak>
|
*/

const getHighestStreakMap = async ({
  challengeId,
}) => {
  const progressRows =
    await UserChallengeDailyProgress.find({
      challengeId,
      status: 'completed',
    })
      .select(
        'userChallengeId dayNumber'
      )
      .lean();

  const daysByUserChallenge =
    new Map();

  for (const row of progressRows) {
    if (
      !row.userChallengeId
    ) {
      continue;
    }

    const key =
      String(
        row.userChallengeId
      );

    if (
      !daysByUserChallenge.has(key)
    ) {
      daysByUserChallenge.set(
        key,
        []
      );
    }

    daysByUserChallenge
      .get(key)
      .push(row.dayNumber);
  }

  const streakMap =
    new Map();

  for (
    const [
      userChallengeId,
      dayNumbers,
    ] of daysByUserChallenge
  ) {
    streakMap.set(
      userChallengeId,
      calculateHighestStreak(
        dayNumbers
      )
    );
  }

  return streakMap;
};

/*
|--------------------------------------------------------------------------
| Get Participant User IDs
|--------------------------------------------------------------------------
*/

const getParticipantUserIds = (
  leaderboard
) => {
  return leaderboard
    .map(
      (entry) =>
        entry.user?._id
    )
    .filter(
      (userId) =>
        mongoose.Types.ObjectId.isValid(
          userId
        )
    )
    .map(
      (userId) =>
        String(userId)
    );
};

/*
|--------------------------------------------------------------------------
| Get Top Creator Scores
|--------------------------------------------------------------------------
|
| Score:
|
| published reels + non-deleted posts
|
| Only content created inside the challenge
| window is counted.
|
*/

const getTopCreatorScoreMap = async ({
  participantUserIds,
  startAt,
  endAt,
}) => {
  const validParticipantIds =
    participantUserIds
      .filter(
        (id) =>
          mongoose.Types.ObjectId.isValid(
            id
          )
      )
      .map(
        (id) =>
          new mongoose.Types.ObjectId(
            id
          )
      );

  if (
    !validParticipantIds.length
  ) {
    return new Map();
  }

  const [
    postCounts,
    reelCounts,
  ] = await Promise.all([
    Post.aggregate([
      {
        $match: {
          userId: {
            $in:
              validParticipantIds,
          },

          createdAt: {
            $gte: startAt,
            $lt: endAt,
          },

          isDeleted: {
            $ne: true,
          },
        },
      },

      {
        $group: {
          _id: '$userId',
          count: {
            $sum: 1,
          },
        },
      },
    ]),

    Reel.aggregate([
      {
        $match: {
          userId: {
            $in:
              validParticipantIds,
          },

          createdAt: {
            $gte: startAt,
            $lt: endAt,
          },

          status: 'published',
        },
      },

      {
        $group: {
          _id: '$userId',
          count: {
            $sum: 1,
          },
        },
      },
    ]),
  ]);

  const scoreMap =
    new Map();

  for (const row of postCounts) {
    if (!row._id) {
      continue;
    }

    scoreMap.set(
      String(row._id),
      Number(row.count) || 0
    );
  }

  for (const row of reelCounts) {
    if (!row._id) {
      continue;
    }

    const userId =
      String(row._id);

    const existing =
      scoreMap.get(userId) || 0;

    scoreMap.set(
      userId,
      existing +
        (Number(row.count) || 0)
    );
  }

  return scoreMap;
};

/*
|--------------------------------------------------------------------------
| Select Highest Streak Winner
|--------------------------------------------------------------------------
*/

const selectHighestStreakWinner = ({
  leaderboard,
  streakMap,
}) => {
  const candidates =
    leaderboard
      .map((entry) => ({
        ...entry,

        streak:
          Number(
            streakMap.get(
              String(
                entry.userChallengeId
              )
            )
          ) || 0,
      }))
      .filter(
        (entry) =>
          entry.streak > 0
      );

  candidates.sort(
    (a, b) => {
      if (
        b.streak !==
        a.streak
      ) {
        return (
          b.streak -
          a.streak
        );
      }

      if (
        b.completedDays !==
        a.completedDays
      ) {
        return (
          b.completedDays -
          a.completedDays
        );
      }

      if (
        a.missedDays !==
        b.missedDays
      ) {
        return (
          a.missedDays -
          b.missedDays
        );
      }

      if (
        b.completionPercentage !==
        a.completionPercentage
      ) {
        return (
          b.completionPercentage -
          a.completionPercentage
        );
      }

      const joinedA =
        new Date(
          a.joinedAt
        ).getTime();

      const joinedB =
        new Date(
          b.joinedAt
        ).getTime();

      if (
        joinedA !==
        joinedB
      ) {
        return (
          joinedA -
          joinedB
        );
      }

      return String(
        a.userChallengeId
      ).localeCompare(
        String(
          b.userChallengeId
        )
      );
    }
  );

  if (!candidates.length) {
    return null;
  }

  return {
    ...candidates[0],

    rank: 1,

    streak:
      candidates[0].streak,

    score:
      candidates[0].streak,
  };
};

/*
|--------------------------------------------------------------------------
| Select Luckiest Winner
|--------------------------------------------------------------------------
|
| Secure random selection among actual
| challenge participants.
|
*/

const selectLuckiestWinner = (
  leaderboard
) => {
  if (
    !leaderboard.length
  ) {
    return null;
  }

  const randomIndex =
    randomInt(
      leaderboard.length
    );

  const winner =
    leaderboard[
      randomIndex
    ];

  if (!winner) {
    return null;
  }

  return {
    ...winner,

    rank: 1,

    streak: 0,

    /*
    | Audit snapshot only.
    | This represents the selected position
    | in the participant array, not a quality
    | score.
    */
    score:
      randomIndex + 1,
  };
};

/*
|--------------------------------------------------------------------------
| Select Top Creator Winner
|--------------------------------------------------------------------------
*/

const selectTopCreatorWinner = ({
  leaderboard,
  creatorScoreMap,
}) => {
  const candidates =
    leaderboard
      .map((entry) => ({
        ...entry,

        score:
          Number(
            creatorScoreMap.get(
              String(
                entry.user?._id
              )
            )
          ) || 0,
      }))
      .filter(
        (entry) =>
          entry.score > 0
      );

  candidates.sort(
    (a, b) => {
      /*
      | Creator score DESC
      */
      if (
        b.score !==
        a.score
      ) {
        return (
          b.score -
          a.score
        );
      }

      /*
      | Completed days DESC
      */
      if (
        b.completedDays !==
        a.completedDays
      ) {
        return (
          b.completedDays -
          a.completedDays
        );
      }

      /*
      | Completion percentage DESC
      */
      if (
        b.completionPercentage !==
        a.completionPercentage
      ) {
        return (
          b.completionPercentage -
          a.completionPercentage
        );
      }

      /*
      | Earlier participant wins
      */
      const joinedA =
        new Date(
          a.joinedAt
        ).getTime();

      const joinedB =
        new Date(
          b.joinedAt
        ).getTime();

      if (
        joinedA !==
        joinedB
      ) {
        return (
          joinedA -
          joinedB
        );
      }

      /*
      | Stable final tie-breaker
      */
      return String(
        a.userChallengeId
      ).localeCompare(
        String(
          b.userChallengeId
        )
      );
    }
  );

  if (!candidates.length) {
    return null;
  }

  return {
    ...candidates[0],

    rank: 1,

    streak: 0,

    score:
      candidates[0].score,
  };
};

/*
|--------------------------------------------------------------------------
| Select Winner
|--------------------------------------------------------------------------
*/

export const selectWinner = async ({
  challengeId,
  winnerType = WINNER_TYPES.CHALLENGE,
}) => {
  /*
  |--------------------------------------------------------------------------
  | Get and validate challenge
  |--------------------------------------------------------------------------
  */

  const challenge =
    await getChallenge(
      challengeId
    );

  validateWinnerType(
    winnerType
  );

  validateWinnerTypeChallenge(
    challenge,
    winnerType
  );

  /*
  |--------------------------------------------------------------------------
  | Idempotency Check
  |--------------------------------------------------------------------------
  */

  const existingWinner =
    await getWinner({
      challengeId,
      winnerType,
    });

  if (existingWinner) {
    return {
      hasWinner: true,
      alreadySelected: true,
      winner:
        existingWinner,
      challenge,
      message:
        'Winner already selected',
    };
  }

  /*
  |--------------------------------------------------------------------------
  | Challenge Window
  |--------------------------------------------------------------------------
  */

  const now =
    new Date();

  const startAt =
    challenge.startAt
      ? new Date(
          challenge.startAt
        )
      : null;

  const endAt =
    challenge.endAt
      ? new Date(
          challenge.endAt
        )
      : null;

  /*
  |--------------------------------------------------------------------------
  | Validate Dates
  |--------------------------------------------------------------------------
  */

  if (
    startAt &&
    Number.isNaN(
      startAt.getTime()
    )
  ) {
    throw new Error(
      'Invalid challenge start date'
    );
  }

  if (
    endAt &&
    Number.isNaN(
      endAt.getTime()
    )
  ) {
    throw new Error(
      'Invalid challenge end date'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Challenge Must Have Started
  |--------------------------------------------------------------------------
  */

  if (
    startAt &&
    now < startAt
  ) {
    throw new Error(
      'Challenge has not started yet'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Challenge Must Be Finished
  |--------------------------------------------------------------------------
  */

  if (
    endAt &&
    now < endAt
  ) {
    throw new Error(
      'Challenge is still active. Winner cannot be selected yet'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Complete Leaderboard
  |--------------------------------------------------------------------------
  */

  const leaderboardResult =
    await getFullLeaderboard(
      challengeId
    );

  const leaderboard =
    leaderboardResult
      ?.leaderboard || [];

  /*
  |--------------------------------------------------------------------------
  | No Participants
  |--------------------------------------------------------------------------
  */

  if (!leaderboard.length) {
    return {
      hasWinner: false,
      alreadySelected: false,
      winner: null,
      challenge,
      message:
        'No participants found',
    };
  }

  /*
  |--------------------------------------------------------------------------
  | Special Winner Data
  |--------------------------------------------------------------------------
  */

  let winner = null;

  /*
  |--------------------------------------------------------------------------
  | Highest Streak
  |--------------------------------------------------------------------------
  */

  if (
    winnerType ===
    WINNER_TYPES.HIGHEST_STREAK
  ) {
    const streakMap =
      await getHighestStreakMap({
        challengeId,
      });

    winner =
      selectHighestStreakWinner({
        leaderboard,
        streakMap,
      });
  }

  /*
  |--------------------------------------------------------------------------
  | Luckiest
  |--------------------------------------------------------------------------
  */

  else if (
    winnerType ===
    WINNER_TYPES.LUCKIEST
  ) {
    winner =
      selectLuckiestWinner(
        leaderboard
      );
  }

  /*
  |--------------------------------------------------------------------------
  | Top Creator
  |--------------------------------------------------------------------------
  */

  else if (
    winnerType ===
    WINNER_TYPES.TOP_CREATOR
  ) {
    const participantUserIds =
      getParticipantUserIds(
        leaderboard
      );

    const creatorScoreMap =
      await getTopCreatorScoreMap({
        participantUserIds,
        startAt,
        endAt,
      });

    winner =
      selectTopCreatorWinner({
        leaderboard,
        creatorScoreMap,
      });
  }

  /*
  |--------------------------------------------------------------------------
  | Normal Challenge / Weekly / Monthly
  |--------------------------------------------------------------------------
  */

  else {
    winner =
      leaderboard.find(
        (entry) => {
          /*
          |--------------------------------------------------------------------------
          | Challenge Winner
          |--------------------------------------------------------------------------
          */

          if (
            winnerType ===
            WINNER_TYPES.CHALLENGE
          ) {
            /*
            | Day-based challenge
            */

            if (
              entry.totalDays &&
              entry.completedDays >=
                entry.totalDays &&
              entry.missedDays ===
                0 &&
              entry.pendingDays ===
                0
            ) {
              return true;
            }

            /*
            | Non-day challenge
            */

            if (
              !entry.totalDays &&
              entry.totalTaskCount >
                0 &&
              entry.completedTaskCount >=
                entry.totalTaskCount
            ) {
              return true;
            }

            return false;
          }

          /*
          |--------------------------------------------------------------------------
          | Weekly Winner
          |--------------------------------------------------------------------------
          */

          if (
            winnerType ===
            WINNER_TYPES.WEEKLY
          ) {
            return (
              entry.totalDays === 7 &&
              entry.completedDays ===
                7 &&
              entry.missedDays ===
                0 &&
              entry.pendingDays ===
                0
            );
          }

          /*
          |--------------------------------------------------------------------------
          | Monthly Winner
          |--------------------------------------------------------------------------
          */

          if (
            winnerType ===
            WINNER_TYPES.MONTHLY
          ) {
            return (
              entry.totalDays ===
                MAX_MONTHLY_DAYS &&
              entry.completedDays ===
                MAX_MONTHLY_DAYS &&
              entry.missedDays ===
                0 &&
              entry.pendingDays ===
                0
            );
          }

          return false;
        }
      );
  }

  /*
  |--------------------------------------------------------------------------
  | No Eligible Winner
  |--------------------------------------------------------------------------
  */

  if (!winner) {
    return {
      hasWinner: false,
      alreadySelected: false,
      winner: null,
      challenge,
      message:
        `No participant is eligible for ${winnerType} winner`,
    };
  }

  /*
  |--------------------------------------------------------------------------
  | Safety Validation Before Persisting
  |--------------------------------------------------------------------------
  */

  if (
    !winner.user?._id
  ) {
    throw new Error(
      'Winner user could not be resolved'
    );
  }

  if (
    !winner.userChallengeId
  ) {
    throw new Error(
      'Winner user challenge could not be resolved'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Persist Official Winner
  |--------------------------------------------------------------------------
  |
  | ChallengeWinner has a unique index:
  |
  | challengeId + winnerType
  |
  | This makes concurrent selection safe.
  |
  */

  try {
    const winnerDocument =
      await ChallengeWinner.create({
        challengeId,

        winnerUserId:
          winner.user._id,

        winnerUserChallengeId:
          winner.userChallengeId,

        winnerType,

        rank:
          Number(
            winner.rank
          ) || 1,

        winningMetrics:
          buildWinningMetrics(
            winner
          ),

        selectedAt:
          new Date(),

        status:
          'selected',
      });

    /*
    |--------------------------------------------------------------------------
    | Return Populated Winner
    |--------------------------------------------------------------------------
    */

    const populatedWinner =
      await ChallengeWinner.findById(
        winnerDocument._id
      )
        .populate(
          'winnerUserId',
          'username profilePicture'
        )
        .populate(
          'winnerUserChallengeId'
        )
        .lean();

    return {
      hasWinner: true,
      alreadySelected: false,
      winner:
        populatedWinner,
      challenge,
      message:
        `${winnerType} winner selected successfully`,
    };
  } catch (error) {
    /*
    |--------------------------------------------------------------------------
    | Concurrent Winner Selection
    |--------------------------------------------------------------------------
    */

    if (
      error?.code === 11000
    ) {
      const concurrentWinner =
        await getWinner({
          challengeId,
          winnerType,
        });

      if (concurrentWinner) {
        return {
          hasWinner: true,
          alreadySelected: true,
          winner:
            concurrentWinner,
          challenge,
          message:
            'Winner already selected',
        };
      }
    }

    throw error;
  }
};

/*
|--------------------------------------------------------------------------
| Get Challenge Winner
|--------------------------------------------------------------------------
|
| Backward-compatible helper used by the existing
| generic challenge winner API.
|
*/

export const getChallengeWinner =
  async (
    challengeId
  ) => {
    return getWinner({
      challengeId,
      winnerType:
        WINNER_TYPES.CHALLENGE,
    });
  };