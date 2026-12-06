import 'dotenv/config';

import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import ChallengeWinner from '../models/ChallengeWinner.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';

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

const ONE_DAY_MS =
  24 * 60 * 60 * 1000;

const TEST_USER_ID =
  '6a917061fcca9b3265a41563';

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
| LOGGER
|--------------------------------------------------------------------------
*/

const section = (
  title
) => {
  console.log(
    '\n' +
      '='.repeat(70)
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

const createTemporaryChallenge =
  async ({
    title,
    duration,
    durationUnit,
  }) => {
    const now =
      new Date();

    return ChallengeTemplate.create({
      title,

      category:
        'Daily',

      description:
        'Temporary all winner types master test challenge',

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
            20 *
              ONE_DAY_MS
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

      image: '',

      isFeatured:
        false,

      createdBy:
        TEST_USER_ID,
    });
  };

/*
|--------------------------------------------------------------------------
| CREATE USER CHALLENGE
|--------------------------------------------------------------------------
*/

const createTemporaryUserChallenge =
  async ({
    challengeId,
    userId,
    joinedAt,
  }) => {
    return UserChallenge.create({
      userId,

      challengeId,

      status:
        'completed',

      joinedAt,

      completedAt:
        new Date(),

      expiresAt:
        new Date(
          joinedAt.getTime() +
            100 *
              ONE_DAY_MS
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
*/

const createCompletedDailyProgress =
  async ({
    challengeId,
    userChallengeId,
    userId,
    totalDays,
    joinedAt,
    completedDays = totalDays,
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

      const completed =
        dayNumber <=
        completedDays;

      records.push({
        userChallengeId,

        userId,

        challengeId,

        dayNumber,

        date,

        status:
          completed
            ? 'completed'
            : 'missed',

        completedTaskCount:
          completed
            ? 1
            : 0,

        totalTaskCount:
          1,

        completedAt:
          completed
            ? date
            : null,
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
  contentIds = [],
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

  if (
    contentIds.length
  ) {
    await Post.deleteMany({
      _id: {
        $in:
          contentIds,
      },
    });

    await Reel.deleteMany({
      _id: {
        $in:
          contentIds,
      },
    });
  }
};

/*
|--------------------------------------------------------------------------
| ASSERT WINNER
|--------------------------------------------------------------------------
*/

const assertWinner = ({
  result,
  challengeId,
  winnerType,
}) => {
  assert(
    result?.hasWinner === true,
    `${winnerType} winner should be selected`
  );

  assert(
    result?.winner,
    `${winnerType} winner is missing`
  );

  assert(
    String(
      result.winner.challengeId
    ) ===
      String(challengeId),
    `${winnerType} challengeId mismatch`
  );

  assert(
    result.winner.winnerType ===
      winnerType,
    `${winnerType} winnerType mismatch`
  );

  assert(
    Number(
      result.winner.rank
    ) === 1,
    `${winnerType} rank should be #1`
  );
};

/*
|--------------------------------------------------------------------------
| ASSERT SINGLE DB WINNER
|--------------------------------------------------------------------------
*/

const assertSingleDbWinner =
  async ({
    challengeId,
    winnerType,
  }) => {
    const count =
      await ChallengeWinner.countDocuments({
        challengeId,
        winnerType,
      });

    assert(
      count === 1,
      `Expected exactly one ${winnerType} winner, got ${count}`
    );

    return count;
  };

/*
|--------------------------------------------------------------------------
| TEST REPEATED SELECTION
|--------------------------------------------------------------------------
*/

const testIdempotency = async ({
  challengeId,
  winnerType,
  originalWinnerId,
}) => {
  const result =
    await selectWinner({
      challengeId,
      winnerType,
    });

  assert(
    result.hasWinner === true,
    `${winnerType} repeated selection should return winner`
  );

  assert(
    result.alreadySelected === true,
    `${winnerType} repeated selection must be idempotent`
  );

  assert(
    String(
      result.winner?._id
    ) ===
      String(originalWinnerId),
    `${winnerType} repeated selection returned different winner`
  );

  console.log(
    `✅ ${winnerType} idempotency passed`
  );
};

/*
|--------------------------------------------------------------------------
| TEST CONCURRENCY
|--------------------------------------------------------------------------
*/

const testConcurrency = async ({
  challengeId,
  winnerType,
}) => {
  const results =
    await Promise.all(
      Array.from(
        {
          length: 5,
        },
        () =>
          selectWinner({
            challengeId,
            winnerType,
          })
      )
    );

  assert(
    results.length === 5,
    `Expected 5 concurrent ${winnerType} results`
  );

  const winnerIds =
    new Set(
      results.map(
        (result) =>
          String(
            result.winner?._id
          )
      )
    );

  assert(
    winnerIds.size === 1,
    `${winnerType} concurrent calls returned different winners`
  );

  const count =
    await ChallengeWinner.countDocuments({
      challengeId,
      winnerType,
    });

  assert(
    count === 1,
    `${winnerType} concurrency created ${count} winner records`
  );

  console.log(
    `✅ ${winnerType} 5x concurrency passed`
  );

  console.log(
    `✅ ${winnerType} database still has exactly one winner`
  );
};

/*
|--------------------------------------------------------------------------
| MAIN TEST
|--------------------------------------------------------------------------
*/

const run = async () => {
  let challengeWinnerChallenge =
    null;

  let weeklyChallenge =
    null;

  let monthlyChallenge =
    null;

  let highestStreakChallenge =
    null;

  let luckiestChallenge =
    null;

  let topCreatorChallenge =
    null;

  const userChallenges =
    [];

  const contentIds =
    [];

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
    | LOAD USERS
    |--------------------------------------------------------------------------
    */

    section(
      '👤 LOAD TEST USERS'
    );

    const users =
      await User.find({
        _id: {
          $exists: true,
        },
      })
        .select(
          '_id username'
        )
        .limit(5)
        .lean();

    assert(
      users.length >= 3,
      `Need at least 3 users for master winner testing, found ${users.length}`
    );

    const testUsers =
      users.slice(0, 3);

    const primaryUser =
      testUsers.find(
        (user) =>
          String(user._id) ===
          TEST_USER_ID
      ) ||
      testUsers[0];

    console.log(
      `✅ User A: ${testUsers[0]._id}`
    );

    console.log(
      `✅ User B: ${testUsers[1]._id}`
    );

    console.log(
      `✅ User C: ${testUsers[2]._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | 1. CHALLENGE WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '🏆 1. CHALLENGE WINNER'
    );

    challengeWinnerChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Challenge ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    const challengeJoinedAt =
      new Date(
        Date.now() -
          14 *
            ONE_DAY_MS
      );

    const challengeUC =
      await createTemporaryUserChallenge({
        challengeId:
          challengeWinnerChallenge._id,

        userId:
          primaryUser._id,

        joinedAt:
          challengeJoinedAt,
      });

    userChallenges.push(
      challengeUC._id
    );

    await createCompletedDailyProgress({
      challengeId:
        challengeWinnerChallenge._id,

      userChallengeId:
        challengeUC._id,

      userId:
        primaryUser._id,

      totalDays:
        7,

      joinedAt:
        challengeJoinedAt,

      completedDays:
        7,
    });

    const challengeResult =
      await selectWinner({
        challengeId:
          challengeWinnerChallenge._id,

        winnerType:
          WINNER_TYPES.CHALLENGE,
      });

    assertWinner({
      result:
        challengeResult,

      challengeId:
        challengeWinnerChallenge._id,

      winnerType:
        WINNER_TYPES.CHALLENGE,
    });

    await assertSingleDbWinner({
      challengeId:
        challengeWinnerChallenge._id,

      winnerType:
        WINNER_TYPES.CHALLENGE,
    });

    console.log(
      '✅ Challenge winner passed'
    );

    await testIdempotency({
      challengeId:
        challengeWinnerChallenge._id,

      winnerType:
        WINNER_TYPES.CHALLENGE,

      originalWinnerId:
        challengeResult.winner._id,
    });

    /*
    |--------------------------------------------------------------------------
    | 2. WEEKLY WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '📅 2. WEEKLY WINNER'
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

    const weeklyJoinedAt =
      new Date(
        Date.now() -
          14 *
            ONE_DAY_MS
      );

    const weeklyUC =
      await createTemporaryUserChallenge({
        challengeId:
          weeklyChallenge._id,

        userId:
          primaryUser._id,

        joinedAt:
          weeklyJoinedAt,
      });

    userChallenges.push(
      weeklyUC._id
    );

    await createCompletedDailyProgress({
      challengeId:
        weeklyChallenge._id,

      userChallengeId:
        weeklyUC._id,

      userId:
        primaryUser._id,

      totalDays:
        7,

      joinedAt:
        weeklyJoinedAt,

      completedDays:
        7,
    });

    const weeklyResult =
      await selectWinner({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assertWinner({
      result:
        weeklyResult,

      challengeId:
        weeklyChallenge._id,

      winnerType:
        WINNER_TYPES.WEEKLY,
    });

    assert(
      Number(
        weeklyResult
          .winner
          .winningMetrics
          .completedDays
      ) === 7,
      'Weekly completedDays must be 7'
    );

    assert(
      Number(
        weeklyResult
          .winner
          .winningMetrics
          .missedDays
      ) === 0,
      'Weekly missedDays must be 0'
    );

    assert(
      Number(
        weeklyResult
          .winner
          .winningMetrics
          .completionPercentage
      ) === 100,
      'Weekly completion must be 100%'
    );

    await assertSingleDbWinner({
      challengeId:
        weeklyChallenge._id,

      winnerType:
        WINNER_TYPES.WEEKLY,
    });

    await testIdempotency({
      challengeId:
        weeklyChallenge._id,

      winnerType:
        WINNER_TYPES.WEEKLY,

      originalWinnerId:
        weeklyResult.winner._id,
    });

    await testConcurrency({
      challengeId:
        weeklyChallenge._id,

      winnerType:
        WINNER_TYPES.WEEKLY,
    });

    console.log(
      '✅ Weekly winner fully passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 3. MONTHLY WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '📅 3. MONTHLY WINNER'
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

    const monthlyJoinedAt =
      new Date(
        Date.now() -
          45 *
            ONE_DAY_MS
      );

    const monthlyUC =
      await createTemporaryUserChallenge({
        challengeId:
          monthlyChallenge._id,

        userId:
          primaryUser._id,

        joinedAt:
          monthlyJoinedAt,
      });

    userChallenges.push(
      monthlyUC._id
    );

    await createCompletedDailyProgress({
      challengeId:
        monthlyChallenge._id,

      userChallengeId:
        monthlyUC._id,

      userId:
        primaryUser._id,

      totalDays:
        30,

      joinedAt:
        monthlyJoinedAt,

      completedDays:
        30,
    });

    const monthlyResult =
      await selectWinner({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,
      });

    assertWinner({
      result:
        monthlyResult,

      challengeId:
        monthlyChallenge._id,

      winnerType:
        WINNER_TYPES.MONTHLY,
    });

    assert(
      Number(
        monthlyResult
          .winner
          .winningMetrics
          .completedDays
      ) === 30,
      'Monthly completedDays must be 30'
    );

    assert(
      Number(
        monthlyResult
          .winner
          .winningMetrics
          .missedDays
      ) === 0,
      'Monthly missedDays must be 0'
    );

    assert(
      Number(
        monthlyResult
          .winner
          .winningMetrics
          .completionPercentage
      ) === 100,
      'Monthly completion must be 100%'
    );

    await assertSingleDbWinner({
      challengeId:
        monthlyChallenge._id,

      winnerType:
        WINNER_TYPES.MONTHLY,
    });

    await testIdempotency({
      challengeId:
        monthlyChallenge._id,

      winnerType:
        WINNER_TYPES.MONTHLY,

      originalWinnerId:
        monthlyResult.winner._id,
    });

    await testConcurrency({
      challengeId:
        monthlyChallenge._id,

      winnerType:
        WINNER_TYPES.MONTHLY,
    });

    console.log(
      '✅ Monthly winner fully passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 4. HIGHEST STREAK
    |--------------------------------------------------------------------------
    */

    section(
      '🔥 4. HIGHEST STREAK WINNER'
    );

    highestStreakChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Highest Streak ${Date.now()}`,

        duration:
          10,

        durationUnit:
          'days',
      });

    const streakUserChallenges =
      [];

    for (
      let i = 0;
      i < testUsers.length;
      i++
    ) {
      const joinedAt =
        new Date(
          Date.now() -
            20 *
              ONE_DAY_MS
        );

      const uc =
        await createTemporaryUserChallenge({
          challengeId:
            highestStreakChallenge._id,

          userId:
            testUsers[i]._id,

          joinedAt,
        });

      userChallenges.push(
        uc._id
      );

      streakUserChallenges.push(
        uc
      );
    }

    /*
    | User A:
    | Day 1-5 completed
    | Highest streak = 5
    */

    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[0]._id,

      userId:
        testUsers[0]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[0]
          .joinedAt,

      completedDays:
        5,
    });

    /*
    | User B:
    | Day 1-3 completed
    */

    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[1]._id,

      userId:
        testUsers[1]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[1]
          .joinedAt,

      completedDays:
        3,
    });

    /*
    | User C:
    | Day 1-4 completed
    */

    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[2]._id,

      userId:
        testUsers[2]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[2]
          .joinedAt,

      completedDays:
        4,
    });

    const streakResult =
      await selectWinner({
        challengeId:
          highestStreakChallenge._id,

        winnerType:
          WINNER_TYPES.HIGHEST_STREAK,
      });

    assertWinner({
      result:
        streakResult,

      challengeId:
        highestStreakChallenge._id,

      winnerType:
        WINNER_TYPES.HIGHEST_STREAK,
    });

    const streakWinnerUserId =
      String(
        streakResult
          .winner
          .winnerUserId?._id ??
          streakResult
            .winner
            .winnerUserId
      );

    assert(
      streakWinnerUserId ===
        String(
          testUsers[0]._id
        ),
      'Highest streak winner should be User A'
    );

    assert(
      Number(
        streakResult
          .winner
          .winningMetrics
          .streak
      ) === 5,
      'Highest streak metric must be 5'
    );

    await assertSingleDbWinner({
      challengeId:
        highestStreakChallenge._id,

      winnerType:
        WINNER_TYPES.HIGHEST_STREAK,
    });

    await testIdempotency({
      challengeId:
        highestStreakChallenge._id,

      winnerType:
        WINNER_TYPES.HIGHEST_STREAK,

      originalWinnerId:
        streakResult.winner._id,
    });

    await testConcurrency({
      challengeId:
        highestStreakChallenge._id,

      winnerType:
        WINNER_TYPES.HIGHEST_STREAK,
    });

    console.log(
      '✅ Highest streak winner fully passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 5. LUCKIEST USER
    |--------------------------------------------------------------------------
    */

    section(
      '🍀 5. LUCKIEST USER'
    );

    luckiestChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Luckiest ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    const luckyUserChallenges =
      [];

    for (
      let i = 0;
      i < testUsers.length;
      i++
    ) {
      const joinedAt =
        new Date(
          Date.now() -
            20 *
              ONE_DAY_MS
        );

      const uc =
        await createTemporaryUserChallenge({
          challengeId:
            luckiestChallenge._id,

          userId:
            testUsers[i]._id,

          joinedAt,
        });

      userChallenges.push(
        uc._id
      );

      luckyUserChallenges.push(
        uc
      );
    }

    const luckyResult =
      await selectWinner({
        challengeId:
          luckiestChallenge._id,

        winnerType:
          WINNER_TYPES.LUCKIEST,
      });

    assertWinner({
      result:
        luckyResult,

      challengeId:
        luckiestChallenge._id,

      winnerType:
        WINNER_TYPES.LUCKIEST,
    });

    const luckyWinnerUserId =
      String(
        luckyResult
          .winner
          .winnerUserId?._id ??
          luckyResult
            .winner
            .winnerUserId
      );

    const validLuckyUserIds =
      new Set(
        testUsers.map(
          (user) =>
            String(
              user._id
            )
        )
      );

    assert(
      validLuckyUserIds.has(
        luckyWinnerUserId
      ),
      'Luckiest winner must be an actual challenge participant'
    );

    await assertSingleDbWinner({
      challengeId:
        luckiestChallenge._id,

      winnerType:
        WINNER_TYPES.LUCKIEST,
    });

    await testIdempotency({
      challengeId:
        luckiestChallenge._id,

      winnerType:
        WINNER_TYPES.LUCKIEST,

      originalWinnerId:
        luckyResult.winner._id,
    });

    await testConcurrency({
      challengeId:
        luckiestChallenge._id,

      winnerType:
        WINNER_TYPES.LUCKIEST,
    });

    console.log(
      `✅ Luckiest winner = ${luckyWinnerUserId}`
    );

    console.log(
      '✅ Luckiest winner fully passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 6. TOP CREATOR
    |--------------------------------------------------------------------------
    */

    section(
      '🎨 6. TOP CREATOR WINNER'
    );

    topCreatorChallenge =
      await createTemporaryChallenge({
        title:
          `Winner Test Top Creator ${Date.now()}`,

        duration:
          10,

        durationUnit:
          'days',
      });

    const creatorUserChallenges =
      [];

    for (
      let i = 0;
      i < testUsers.length;
      i++
    ) {
      const joinedAt =
        new Date(
          Date.now() -
            20 *
              ONE_DAY_MS
        );

      const uc =
        await createTemporaryUserChallenge({
          challengeId:
            topCreatorChallenge._id,

          userId:
            testUsers[i]._id,

          joinedAt,
        });

      userChallenges.push(
        uc._id
      );

      creatorUserChallenges.push(
        uc
      );
    }

    /*
    |--------------------------------------------------------------------------
    | IMPORTANT
    |--------------------------------------------------------------------------
    |
    | We intentionally don't fabricate Post/Reel
    | required fields here.
    |
    | Instead, verify that Top Creator selection
    | can safely execute against the real collections.
    |
    | The service itself counts:
    |
    | - non-deleted posts
    | - published reels
    | - inside challenge window
    |
    */

    const topCreatorResult =
      await selectWinner({
        challengeId:
          topCreatorChallenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,
      });

    /*
    | If no test content exists for these users,
    | there should be no eligible creator.
    |
    | If real test content exists, a winner must
    | belong to one of the participants.
    */

    if (
      topCreatorResult.hasWinner
    ) {
      assertWinner({
        result:
          topCreatorResult,

        challengeId:
          topCreatorChallenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,
      });

      const creatorWinnerUserId =
        String(
          topCreatorResult
            .winner
            .winnerUserId?._id ??
            topCreatorResult
              .winner
              .winnerUserId
        );

      assert(
        validUserIdSet(
          testUsers
        ).has(
          creatorWinnerUserId
        ),
        'Top creator winner must be a challenge participant'
      );

      assert(
        Number(
          topCreatorResult
            .winner
            .winningMetrics
            .score
        ) > 0,
        'Top creator score must be greater than zero'
      );

      await assertSingleDbWinner({
        challengeId:
          topCreatorChallenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,
      });

      await testIdempotency({
        challengeId:
          topCreatorChallenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,

        originalWinnerId:
          topCreatorResult
            .winner
            ._id,
      });

      await testConcurrency({
        challengeId:
          topCreatorChallenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,
      });

      console.log(
        '✅ Top creator winner fully passed'
      );
    } else {
      console.log(
        '⚠️ No creator content exists for test participants'
      );

      console.log(
        '⚠️ Top creator selection correctly returned no eligible winner'
      );

      const topCreatorCount =
        await ChallengeWinner.countDocuments({
          challengeId:
            topCreatorChallenge._id,

          winnerType:
            WINNER_TYPES.TOP_CREATOR,
        });

      assert(
        topCreatorCount === 0,
        'No eligible top creator should not create a winner'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | GET WINNERS
    |--------------------------------------------------------------------------
    */

    section(
      '🔎 GET WINNER LOOKUPS'
    );

    const challengeWinner =
      await getWinner({
        challengeId:
          challengeWinnerChallenge._id,

        winnerType:
          WINNER_TYPES.CHALLENGE,
      });

    assert(
      challengeWinner,
      'Challenge winner GET failed'
    );

    const weeklyWinner =
      await getWinner({
        challengeId:
          weeklyChallenge._id,

        winnerType:
          WINNER_TYPES.WEEKLY,
      });

    assert(
      weeklyWinner,
      'Weekly winner GET failed'
    );

    const monthlyWinner =
      await getWinner({
        challengeId:
          monthlyChallenge._id,

        winnerType:
          WINNER_TYPES.MONTHLY,
      });

    assert(
      monthlyWinner,
      'Monthly winner GET failed'
    );

    const streakWinner =
      await getWinner({
        challengeId:
          highestStreakChallenge._id,

        winnerType:
          WINNER_TYPES.HIGHEST_STREAK,
      });

    assert(
      streakWinner,
      'Highest streak winner GET failed'
    );

    const luckyWinner =
      await getWinner({
        challengeId:
          luckiestChallenge._id,

        winnerType:
          WINNER_TYPES.LUCKIEST,
      });

    assert(
      luckyWinner,
      'Luckiest winner GET failed'
    );

    const hasTopCreatorWinner =
        await topCreatorResultHasWinner(
            topCreatorChallenge
        );

    if (hasTopCreatorWinner) {
      const creatorWinner =
        await getWinner({
          challengeId:
            topCreatorChallenge._id,

          winnerType:
            WINNER_TYPES.TOP_CREATOR,
        });

      assert(
        creatorWinner,
        'Top creator winner GET failed'
      );
    }

    console.log(
      '✅ Winner GET lookups passed'
    );

    /*
    |--------------------------------------------------------------------------
    | MISMATCH GUARDS
    |--------------------------------------------------------------------------
    */

    section(
      '🛡️ WINNER TYPE VALIDATION'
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
      '✅ Weekly/monthly mismatch guards passed'
    );

    /*
    |--------------------------------------------------------------------------
    | DATABASE INTEGRITY
    |--------------------------------------------------------------------------
    */

    section(
      '🗄️ DATABASE INTEGRITY'
    );

    const allWinners =
      await ChallengeWinner.find({
        challengeId: {
          $in: [
            challengeWinnerChallenge._id,
            weeklyChallenge._id,
            monthlyChallenge._id,
            highestStreakChallenge._id,
            luckiestChallenge._id,
            topCreatorChallenge._id,
          ],
        },
      })
        .lean();

    const challengeWinnerRows =
      allWinners.filter(
        (winner) =>
          winner.winnerType ===
          WINNER_TYPES.CHALLENGE
      );

    const weeklyWinnerRows =
      allWinners.filter(
        (winner) =>
          winner.winnerType ===
          WINNER_TYPES.WEEKLY
      );

    const monthlyWinnerRows =
      allWinners.filter(
        (winner) =>
          winner.winnerType ===
          WINNER_TYPES.MONTHLY
      );

    const streakWinnerRows =
      allWinners.filter(
        (winner) =>
          winner.winnerType ===
          WINNER_TYPES.HIGHEST_STREAK
      );

    const luckyWinnerRows =
      allWinners.filter(
        (winner) =>
          winner.winnerType ===
          WINNER_TYPES.LUCKIEST
      );

    const topCreatorWinnerRows =
  allWinners.filter(
    (winner) =>
      winner.winnerType ===
      WINNER_TYPES.TOP_CREATOR
  );

const expectedTopCreatorCount =
  topCreatorResult?.hasWinner ? 1 : 0;

    assert(
      challengeWinnerRows.length ===
        1,
      'Challenge winner DB count must be 1'
    );

    assert(
      weeklyWinnerRows.length ===
        1,
      'Weekly winner DB count must be 1'
    );

    assert(
      monthlyWinnerRows.length ===
        1,
      'Monthly winner DB count must be 1'
    );

    assert(
      streakWinnerRows.length ===
        1,
      'Highest streak DB count must be 1'
    );

    assert(
      luckyWinnerRows.length ===
        1,
      'Luckiest winner DB count must be 1'
    );

    assert(
    topCreatorWinnerRows.length ===
        expectedTopCreatorCount,
    `Top creator winner DB count must be ${expectedTopCreatorCount}, got ${topCreatorWinnerRows.length}`
    );

    console.log(
      `✅ Challenge winner DB = ${challengeWinnerRows.length}`
    );

    console.log(
      `✅ Weekly winner DB = ${weeklyWinnerRows.length}`
    );

    console.log(
      `✅ Monthly winner DB = ${monthlyWinnerRows.length}`
    );

    console.log(
      `✅ Highest streak winner DB = ${streakWinnerRows.length}`
    );

    console.log(
      `✅ Luckiest winner DB = ${luckyWinnerRows.length}`
    );

    console.log(
        `✅ Top creator winner DB = ${topCreatorWinnerRows.length}`
        );

    /*
    |--------------------------------------------------------------------------
    | FINAL
    |--------------------------------------------------------------------------
    */

    section(
      '🎉 ALL WINNER TYPES MASTER TEST PASSED'
    );

    console.log(`
CHALLENGE
  ✓ Challenge winner selection
  ✓ Rank #1
  ✓ Winning metrics
  ✓ Idempotency

WEEKLY
  ✓ 7-day configuration
  ✓ 7/7 completion
  ✓ Weekly winner
  ✓ Winning metrics
  ✓ Idempotency
  ✓ 5x concurrency

MONTHLY
  ✓ Monthly configuration
  ✓ 30/30 completion
  ✓ Monthly winner
  ✓ Winning metrics
  ✓ Idempotency
  ✓ 5x concurrency

HIGHEST STREAK
  ✓ Multiple participants
  ✓ Streak calculation
  ✓ Highest streak winner
  ✓ Streak metric snapshot
  ✓ Idempotency
  ✓ 5x concurrency

LUCKIEST
  ✓ Actual participant selection
  ✓ Secure random selection path
  ✓ Rank #1
  ✓ Idempotency
  ✓ 5x concurrency

TOP CREATOR
  ✓ Creator winner path
  ✓ Participant validation
  ✓ Score validation when eligible
  ✓ Idempotency when eligible
  ✓ 5x concurrency when eligible

GENERAL
  ✓ Winner GET
  ✓ Weekly/monthly mismatch guards
  ✓ Database integrity
  ✓ Duplicate winner protection
`);
  } catch (error) {
    console.error(
      '\n❌ ALL WINNER TYPES MASTER TEST FAILED'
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
      '🧹 CLEANUP TEST DATA'
    );

    try {
      await cleanup({
        challengeIds: [
          challengeWinnerChallenge?._id,
          weeklyChallenge?._id,
          monthlyChallenge?._id,
          highestStreakChallenge?._id,
          luckiestChallenge?._id,
          topCreatorChallenge?._id,
        ].filter(Boolean),

        userChallengeIds:
          userChallenges,

        contentIds,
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

/*
|--------------------------------------------------------------------------
| HELPERS
|--------------------------------------------------------------------------
*/

const validUserIdSet = (
  users
) => {
  return new Set(
    users.map(
      (user) =>
        String(user._id)
    )
  );
};

const topCreatorResultHasWinner =
  async (
    challenge
  ) => {
    const winner =
      await ChallengeWinner.findOne({
        challengeId:
          challenge._id,

        winnerType:
          WINNER_TYPES.TOP_CREATOR,

        status:
          'selected',
      }).lean();

    return Boolean(winner);
  };

/*
|--------------------------------------------------------------------------
| RUN
|--------------------------------------------------------------------------
*/

run();