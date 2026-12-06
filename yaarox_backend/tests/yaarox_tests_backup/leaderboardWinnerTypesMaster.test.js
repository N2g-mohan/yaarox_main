import 'dotenv/config';

import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import ChallengeWinner from '../models/ChallengeWinner.js';

import {
  selectWinner,
  getWinner,
  WINNER_TYPES,
} from '../services/winnerService.js';

/*
|--------------------------------------------------------------------------
| TEST CONFIG
|--------------------------------------------------------------------------
*/

const TEST_USER_ID =
  '6a917061fcca9b3265a41563';

const ONE_DAY_MS =
  24 * 60 * 60 * 1000;

/*
|--------------------------------------------------------------------------
| ASSERT
|--------------------------------------------------------------------------
*/

const assert = (
  condition,
  message
) => {
  if (!condition) {
    throw new Error(message);
  }
};

/*
|--------------------------------------------------------------------------
| SECTION LOGGER
|--------------------------------------------------------------------------
*/

const section = (title) => {
  console.log(
    '\n' + '='.repeat(70)
  );

  console.log(title);

  console.log(
    '='.repeat(70)
  );
};

/*
|--------------------------------------------------------------------------
| EXPECT ERROR
|--------------------------------------------------------------------------
*/

const expectError = async (
  fn,
  expectedText
) => {
  try {
    await fn();
  } catch (error) {
    assert(
      error?.message?.includes(
        expectedText
      ),
      `Expected error containing "${expectedText}", got "${error?.message}"`
    );

    console.log(
      `✅ Expected error: ${error.message}`
    );

    return;
  }

  throw new Error(
    `Expected error containing "${expectedText}", but no error was thrown`
  );
};

/*
|--------------------------------------------------------------------------
| CREATE TEMPORARY CHALLENGE
|--------------------------------------------------------------------------
*/

const createTemporaryChallenge = async ({
  title,
  duration,
  durationUnit,
}) => {
  const now =
    new Date();

  const challenge =
    await ChallengeTemplate.create({
      title,

      category:
        'Daily',

      description:
        'Temporary winner master test challenge',

      difficulty:
        'easy',

      type:
        'fixed',

      status:
        'expired',

      duration,

      durationUnit,

      startAt:
        new Date(
          now.getTime() -
            20 * ONE_DAY_MS
        ),

      endAt:
        new Date(
          now.getTime() -
            ONE_DAY_MS
        ),

      totalRoxReward:
        100,

      totalXpReward:
        50,

      dailySteps: [],

      image:
        '',

      isFeatured:
        false,

      createdBy:
        TEST_USER_ID,
    });

  return challenge;
};

/*
|--------------------------------------------------------------------------
| CREATE TEMPORARY USER CHALLENGE
|--------------------------------------------------------------------------
*/

const createTemporaryUserChallenge =
  async ({
    challengeId,
    joinedAt,
  }) => {
    return UserChallenge.create({
      userId:
        TEST_USER_ID,

      challengeId,

      status:
        'completed',

      joinedAt,

      completedAt:
        new Date(),

      expiresAt:
        new Date(
          joinedAt.getTime() +
            100 * ONE_DAY_MS
        ),

      totalRoxEarned:
        0,

      totalXpEarned:
        0,

      completedTaskCount:
        0,

      totalTaskCount:
        0,

      rewardClaimed:
        false,

      rewardClaimedAt:
        null,
    });
  };

/*
|--------------------------------------------------------------------------
| CREATE DAILY PROGRESS
|--------------------------------------------------------------------------
|
| Weekly  -> 7 records
| Monthly -> 30 records
|
|--------------------------------------------------------------------------
*/

const createCompletedDailyProgress =
  async ({
    challengeId,
    userChallengeId,
    totalDays,
    joinedAt,
  }) => {
    const records = [];

    for (
      let dayNumber = 1;
      dayNumber <= totalDays;
      dayNumber++
    ) {
      const date =
        new Date(
          joinedAt.getTime() +
            (dayNumber - 1) *
              ONE_DAY_MS
        );

      records.push({
        userChallengeId,

        userId:
          TEST_USER_ID,

        challengeId,

        dayNumber,

        date,

        status:
          'completed',

        completedTaskCount:
          0,

        totalTaskCount:
          0,

        completedAt:
          date,
      });
    }

    await UserChallengeDailyProgress.insertMany(
      records
    );
  };

/*
|--------------------------------------------------------------------------
| CLEANUP
|--------------------------------------------------------------------------
*/

const cleanup = async ({
  challengeIds = [],
  userChallengeIds = [],
}) => {
  if (
    userChallengeIds.length
  ) {
    await ChallengeWinner.deleteMany({
      winnerUserChallengeId: {
        $in:
          userChallengeIds,
      },
    });

    await UserChallengeDailyProgress.deleteMany({
      userChallengeId: {
        $in:
          userChallengeIds,
      },
    });

    await UserChallenge.deleteMany({
      _id: {
        $in:
          userChallengeIds,
      },
    });
  }

  if (
    challengeIds.length
  ) {
    await ChallengeWinner.deleteMany({
      challengeId: {
        $in:
          challengeIds,
      },
    });

    await ChallengeTemplate.deleteMany({
      _id: {
        $in:
          challengeIds,
      },
    });
  }
};

/*
|--------------------------------------------------------------------------
| MAIN TEST
|--------------------------------------------------------------------------
*/

const run = async () => {
  let weeklyChallenge = null;

  let monthlyChallenge = null;

  let weeklyUserChallenge =
    null;

  let monthlyUserChallenge =
    null;

  try {
    /*
    |--------------------------------------------------------------------------
    | CONNECT
    |--------------------------------------------------------------------------
    */

    section(
      '🔌 CONNECT DATABASE'
    );

    const connected =
      await connectDB();

    assert(
      connected !== false,
      'MongoDB connection failed'
    );

    console.log(
      '✅ MongoDB connected'
    );

    /*
    |--------------------------------------------------------------------------
    | TEST USER
    |--------------------------------------------------------------------------
    */

    section(
      '👤 LOAD TEST USER'
    );

    const user =
      await User.findById(
        TEST_USER_ID
      )
        .select(
          '_id username'
        )
        .lean();

    assert(
      user,
      `Test user not found: ${TEST_USER_ID}`
    );

    console.log(
      `✅ Test user exists: ${user._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | WEEKLY CHALLENGE
    |--------------------------------------------------------------------------
    */

    section(
      '📅 CREATE TEMPORARY WEEKLY CHALLENGE'
    );

    weeklyChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Weekly ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    console.log(
      `✅ Weekly challenge created: ${weeklyChallenge._id}`
    );

    console.log(
      `   duration = ${weeklyChallenge.duration}`
    );

    console.log(
      `   durationUnit = ${weeklyChallenge.durationUnit}`
    );

    /*
    |--------------------------------------------------------------------------
    | WEEKLY USER CHALLENGE
    |--------------------------------------------------------------------------
    */

    const weeklyJoinedAt =
      new Date(
        Date.now() -
          14 * ONE_DAY_MS
      );

    weeklyUserChallenge =
      await createTemporaryUserChallenge({
        challengeId:
          weeklyChallenge._id,

        joinedAt:
          weeklyJoinedAt,
      });

    console.log(
      `✅ Weekly UserChallenge created: ${weeklyUserChallenge._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | WEEKLY DAILY PROGRESS
    |--------------------------------------------------------------------------
    */

    await createCompletedDailyProgress({
      challengeId:
        weeklyChallenge._id,

      userChallengeId:
        weeklyUserChallenge._id,

      totalDays:
        7,

      joinedAt:
        weeklyJoinedAt,
    });

    const weeklyProgressCount =
      await UserChallengeDailyProgress.countDocuments(
        {
          userChallengeId:
            weeklyUserChallenge._id,
        }
      );

    assert(
      weeklyProgressCount === 7,
      `Expected 7 weekly progress records, got ${weeklyProgressCount}`
    );

    console.log(
      '✅ Weekly progress = 7/7 completed'
    );

    /*
    |--------------------------------------------------------------------------
    | MONTHLY CHALLENGE
    |--------------------------------------------------------------------------
    */

    section(
      '📅 CREATE TEMPORARY MONTHLY CHALLENGE'
    );

    monthlyChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Monthly ${Date.now()}`,

        duration:
          1,

        durationUnit:
          'monthly',
      });

    console.log(
      `✅ Monthly challenge created: ${monthlyChallenge._id}`
    );

    console.log(
      `   duration = ${monthlyChallenge.duration}`
    );

    console.log(
      `   durationUnit = ${monthlyChallenge.durationUnit}`
    );

    /*
    |--------------------------------------------------------------------------
    | MONTHLY USER CHALLENGE
    |--------------------------------------------------------------------------
    */

    const monthlyJoinedAt =
      new Date(
        Date.now() -
          45 * ONE_DAY_MS
      );

    monthlyUserChallenge =
      await createTemporaryUserChallenge({
        challengeId:
          monthlyChallenge._id,

        joinedAt:
          monthlyJoinedAt,
      });

    console.log(
      `✅ Monthly UserChallenge created: ${monthlyUserChallenge._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | MONTHLY DAILY PROGRESS
    |--------------------------------------------------------------------------
    */

    await createCompletedDailyProgress({
      challengeId:
        monthlyChallenge._id,

      userChallengeId:
        monthlyUserChallenge._id,

      totalDays:
        30,

      joinedAt:
        monthlyJoinedAt,
    });

    const monthlyProgressCount =
      await UserChallengeDailyProgress.countDocuments(
        {
          userChallengeId:
            monthlyUserChallenge._id,
        }
      );

    assert(
      monthlyProgressCount === 30,
      `Expected 30 monthly progress records, got ${monthlyProgressCount}`
    );

    console.log(
      '✅ Monthly progress = 30/30 completed'
    );

    /*
    |--------------------------------------------------------------------------
    | WEEKLY WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '🏆 WEEKLY WINNER'
    );

    const weeklyResult =
      await selectWinner({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      weeklyResult.hasWinner ===
        true,
      'Weekly winner should be selected'
    );

    assert(
      weeklyResult.alreadySelected ===
        false,
      'First weekly selection must not be alreadySelected'
    );

    assert(
      weeklyResult.winner,
      'Weekly winner missing'
    );

    const weeklyWinner =
      weeklyResult.winner;

    assert(
      String(
        weeklyWinner.challengeId
      ) ===
        String(
          weeklyChallenge._id
        ),
      'Weekly challengeId mismatch'
    );

    assert(
      weeklyWinner.winnerType ===
        WINNER_TYPES.WEEKLY,
      `Expected weekly winnerType, got ${weeklyWinner.winnerType}`
    );

    assert(
      String(
        weeklyWinner
          .winnerUserChallengeId?._id ??
          weeklyWinner
            .winnerUserChallengeId
      ) ===
        String(
          weeklyUserChallenge._id
        ),
      'Weekly UserChallenge mismatch'
    );

    assert(
      Number(
        weeklyWinner.rank
      ) === 1,
      `Expected weekly rank #1, got ${weeklyWinner.rank}`
    );

    assert(
      Number(
        weeklyWinner
          .winningMetrics
          ?.completedDays
      ) === 7,
      'Weekly completedDays metric must be 7'
    );

    assert(
      Number(
        weeklyWinner
          .winningMetrics
          ?.missedDays
      ) === 0,
      'Weekly missedDays metric must be 0'
    );

    assert(
      Number(
        weeklyWinner
          .winningMetrics
          ?.completionPercentage
      ) === 100,
      'Weekly completionPercentage must be 100'
    );

    const weeklyWinnerCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      weeklyWinnerCount === 1,
      `Expected exactly 1 weekly winner, got ${weeklyWinnerCount}`
    );

    console.log(
      '✅ Weekly winner selected'
    );

    console.log(
      '✅ Weekly rank = #1'
    );

    console.log(
      '✅ Weekly metrics = 7/7, 0 missed, 100%'
    );

    console.log(
      '✅ Exactly one weekly winner exists'
    );

    /*
    |--------------------------------------------------------------------------
    | MONTHLY WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '🏆 MONTHLY WINNER'
    );

    const monthlyResult =
      await selectWinner({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,
      });

    assert(
      monthlyResult.hasWinner ===
        true,
      'Monthly winner should be selected'
    );

    assert(
      monthlyResult.alreadySelected ===
        false,
      'First monthly selection must not be alreadySelected'
    );

    assert(
      monthlyResult.winner,
      'Monthly winner missing'
    );

    const monthlyWinner =
      monthlyResult.winner;

    assert(
      String(
        monthlyWinner.challengeId
      ) ===
        String(
          monthlyChallenge._id
        ),
      'Monthly challengeId mismatch'
    );

    assert(
      monthlyWinner.winnerType ===
        WINNER_TYPES.MONTHLY,
      `Expected monthly winnerType, got ${monthlyWinner.winnerType}`
    );

    assert(
      String(
        monthlyWinner
          .winnerUserChallengeId?._id ??
          monthlyWinner
            .winnerUserChallengeId
      ) ===
        String(
          monthlyUserChallenge._id
        ),
      'Monthly UserChallenge mismatch'
    );

    assert(
      Number(
        monthlyWinner.rank
      ) === 1,
      `Expected monthly rank #1, got ${monthlyWinner.rank}`
    );

    assert(
      Number(
        monthlyWinner
          .winningMetrics
          ?.completedDays
      ) === 30,
      'Monthly completedDays metric must be 30'
    );

    assert(
      Number(
        monthlyWinner
          .winningMetrics
          ?.missedDays
      ) === 0,
      'Monthly missedDays metric must be 0'
    );

    assert(
      Number(
        monthlyWinner
          .winningMetrics
          ?.completionPercentage
      ) === 100,
      'Monthly completionPercentage must be 100'
    );

    const monthlyWinnerCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,
      });

    assert(
      monthlyWinnerCount === 1,
      `Expected exactly 1 monthly winner, got ${monthlyWinnerCount}`
    );

    console.log(
      '✅ Monthly winner selected'
    );

    console.log(
      '✅ Monthly rank = #1'
    );

    console.log(
      '✅ Monthly metrics = 30/30, 0 missed, 100%'
    );

    console.log(
      '✅ Exactly one monthly winner exists'
    );

    /*
    |--------------------------------------------------------------------------
    | TYPE MISMATCH GUARDS
    |--------------------------------------------------------------------------
    */

    section(
      '🛡️ WINNER TYPE MISMATCH GUARDS'
    );

    await expectError(
      () =>
        selectWinner({
          challengeId:
            monthlyChallenge._id,

          winnerType:
            WINNER_TYPES.WEEKLY,
        }),
      'Weekly winner requires a 7-day challenge'
    );

    await expectError(
      () =>
        selectWinner({
          challengeId:
            weeklyChallenge._id,

          winnerType:
            WINNER_TYPES.MONTHLY,
        }),
      'Monthly winner requires a monthly challenge'
    );

    console.log(
      '✅ Winner type mismatch guards work'
    );

    /*
    |--------------------------------------------------------------------------
    | UNSUPPORTED TYPES
    |--------------------------------------------------------------------------
    */

    section(
      '🚫 UNSUPPORTED WINNER TYPES'
    );

    await expectError(
      () =>
        selectWinner({
          challengeId:
            monthlyChallenge._id,

          winnerType:
            WINNER_TYPES.HIGHEST_STREAK,
        }),
      "Winner type 'highest_streak' is not implemented yet"
    );

    await expectError(
      () =>
        selectWinner({
          challengeId:
            monthlyChallenge._id,

          winnerType:
            WINNER_TYPES.LUCKIEST,
        }),
      "Winner type 'luckiest' is not implemented yet"
    );

    await expectError(
      () =>
        selectWinner({
          challengeId:
            monthlyChallenge._id,

          winnerType:
            WINNER_TYPES.TOP_CREATOR,
        }),
      "Winner type 'top_creator' is not implemented yet"
    );

    console.log(
      '✅ Future winner types explicitly blocked'
    );

    /*
    |--------------------------------------------------------------------------
    | WEEKLY IDEMPOTENCY
    |--------------------------------------------------------------------------
    */

    section(
      '🔁 WEEKLY IDEMPOTENCY'
    );

    const weeklySecondResult =
      await selectWinner({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      weeklySecondResult.hasWinner ===
        true,
      'Second weekly selection should return winner'
    );

    assert(
      weeklySecondResult.alreadySelected ===
        true,
      'Second weekly selection must be alreadySelected'
    );

    assert(
      String(
        weeklySecondResult
          .winner?._id
      ) ===
        String(
          weeklyWinner._id
        ),
      'Second weekly selection returned different winner'
    );

    console.log(
      '✅ Weekly repeated selection is idempotent'
    );

    /*
    |--------------------------------------------------------------------------
    | MONTHLY IDEMPOTENCY
    |--------------------------------------------------------------------------
    */

    section(
      '🔁 MONTHLY IDEMPOTENCY'
    );

    const monthlySecondResult =
      await selectWinner({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,
      });

    assert(
      monthlySecondResult.hasWinner ===
        true,
      'Second monthly selection should return winner'
    );

    assert(
      monthlySecondResult.alreadySelected ===
        true,
      'Second monthly selection must be alreadySelected'
    );

    assert(
      String(
        monthlySecondResult
          .winner?._id
      ) ===
        String(
          monthlyWinner._id
        ),
      'Second monthly selection returned different winner'
    );

    console.log(
      '✅ Monthly repeated selection is idempotent'
    );

    /*
    |--------------------------------------------------------------------------
    | CONCURRENT WEEKLY SELECTION
    |--------------------------------------------------------------------------
    */

    section(
      '⚡ CONCURRENT WEEKLY WINNER SELECTION'
    );

    const concurrentResults =
      await Promise.all(
        Array.from(
          {
            length: 5,
          },
          () =>
            selectWinner({
              challengeId:
                weeklyChallenge._id,

              winnerType:
                WINNER_TYPES.WEEKLY,
            })
        )
      );

    assert(
      concurrentResults.length ===
        5,
      `Expected 5 concurrent results, got ${concurrentResults.length}`
    );

    const concurrentWinnerIds =
      new Set(
        concurrentResults.map(
          (result) =>
            String(
              result
                .winner?._id
            )
        )
      );

    assert(
      concurrentWinnerIds.size ===
        1,
      'Concurrent requests resolved to different winners'
    );

    const concurrentWinnerCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      concurrentWinnerCount ===
        1,
      `Concurrent selection created ${concurrentWinnerCount} winners`
    );

    console.log(
      '✅ 5 concurrent selections completed'
    );

    console.log(
      '✅ All concurrent requests resolved to same winner'
    );

    console.log(
      '✅ Database contains exactly one weekly winner'
    );

    /*
    |--------------------------------------------------------------------------
    | GET WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '🔎 GET WINNER'
    );

    const fetchedWeeklyWinner =
      await getWinner({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      fetchedWeeklyWinner,
      'GET weekly winner returned no winner'
    );

    assert(
      fetchedWeeklyWinner.winnerType ===
        WINNER_TYPES.WEEKLY,
      'GET weekly winner type mismatch'
    );

    assert(
      fetchedWeeklyWinner.status ===
        'selected',
      `Expected selected status, got ${fetchedWeeklyWinner.status}`
    );

    assert(
      String(
        fetchedWeeklyWinner
          .winnerUserChallengeId?._id ??
          fetchedWeeklyWinner
            .winnerUserChallengeId
      ) ===
        String(
          weeklyUserChallenge._id
        ),
      'GET weekly winner UserChallenge mismatch'
    );

    console.log(
      '✅ GET winner works'
    );

    /*
    |--------------------------------------------------------------------------
    | DATABASE INTEGRITY
    |--------------------------------------------------------------------------
    */

    section(
      '🗄️ DATABASE INTEGRITY'
    );

    const weeklyDbWinner =
      await ChallengeWinner.findOne({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,

        status:
          'selected',
      }).lean();

    const monthlyDbWinner =
      await ChallengeWinner.findOne({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,

        status:
          'selected',
      }).lean();

    assert(
      weeklyDbWinner,
      'Weekly winner missing from database'
    );

    assert(
      monthlyDbWinner,
      'Monthly winner missing from database'
    );

    assert(
      String(
        weeklyDbWinner.winnerUserId
      ) ===
        String(
          TEST_USER_ID
        ),
      'Weekly DB winner user mismatch'
    );

    assert(
      String(
        monthlyDbWinner.winnerUserId
      ) ===
        String(
          TEST_USER_ID
        ),
      'Monthly DB winner user mismatch'
    );

    assert(
      Number(
        weeklyDbWinner
          .winningMetrics
          .completedDays
      ) === 7,
      'Weekly DB metrics incorrect'
    );

    assert(
      Number(
        monthlyDbWinner
          .winningMetrics
          .completedDays
      ) === 30,
      'Monthly DB metrics incorrect'
    );

    console.log(
      '✅ Weekly winner DB integrity verified'
    );

    console.log(
      '✅ Monthly winner DB integrity verified'
    );

    /*
    |--------------------------------------------------------------------------
    | FINAL
    |--------------------------------------------------------------------------
    */

    section(
      '🎉 MASTER TEST PASSED'
    );

    console.log(`
Leaderboard Winner Types Master Test PASSED

WEEKLY
  ✓ 7-day configuration
  ✓ 7/7 daily progress
  ✓ Weekly winner selection
  ✓ Correct winner type
  ✓ Rank #1
  ✓ Winning metrics
  ✓ Repeated selection idempotency
  ✓ Concurrent selection idempotency

MONTHLY
  ✓ Monthly configuration
  ✓ 30/30 daily progress
  ✓ Monthly winner selection
  ✓ Correct winner type
  ✓ Rank #1
  ✓ Winning metrics
  ✓ Repeated selection idempotency

GUARDS
  ✓ Weekly/monthly mismatch validation
  ✓ highest_streak blocked
  ✓ luckiest blocked
  ✓ top_creator blocked

DATABASE
  ✓ Exactly one weekly winner
  ✓ Exactly one monthly winner
  ✓ GET winner
  ✓ Winner DB integrity
`);
  } catch (error) {
    console.error(
      '\n❌ MASTER TEST FAILED'
    );

    console.error(error);

    process.exitCode = 1;
  } finally {
    /*
    |--------------------------------------------------------------------------
    | CLEANUP
    |--------------------------------------------------------------------------
    */

    section(
      '🧹 CLEANUP TEMPORARY TEST DATA'
    );

    try {
      await cleanup({
        challengeIds: [
          weeklyChallenge?._id,
          monthlyChallenge?._id,
        ].filter(Boolean),

        userChallengeIds: [
          weeklyUserChallenge?._id,
          monthlyUserChallenge?._id,
        ].filter(Boolean),
      });

      console.log(
        '✅ Temporary winner-test data cleaned'
      );
    } catch (
      cleanupError
    ) {
      console.error(
        '❌ Cleanup failed:',
        cleanupError
      );

      process.exitCode = 1;
    }

    /*
    |--------------------------------------------------------------------------
    | CLOSE DATABASE
    |--------------------------------------------------------------------------
    */

    try {
      await mongoose.connection.close();

      console.log(
        '✅ MongoDB connection closed'
      );
    } catch (
      closeError
    ) {
      console.error(
        '❌ MongoDB close failed:',
        closeError
      );

      process.exitCode = 1;
    }
  }
};

run();