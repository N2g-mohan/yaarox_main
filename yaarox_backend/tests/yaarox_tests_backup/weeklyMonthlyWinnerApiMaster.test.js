import dotenv from 'dotenv';
dotenv.config();

import mongoose from 'mongoose';
import jwt from 'jsonwebtoken';

import connectDB from '../config/db.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import ChallengeWinner from '../models/ChallengeWinner.js';

import app from '../app.js';

const TEST_USER_ID =
  '6a917061fcca9b3265a41563';

const WEEKLY_DAYS = 7;
const MONTHLY_DAYS = 30;

let server;

let weeklyChallenge;
let monthlyChallenge;

let weeklyUserChallenge;
let monthlyUserChallenge;

let weeklyWinner;
let monthlyWinner;

const createdIds = {
  challenges: [],
  userChallenges: [],
  progress: [],
  winners: [],
};

const assert = (
  condition,
  message
) => {
  if (!condition) {
    throw new Error(message);
  }
};

const sleep = (ms) =>
  new Promise((resolve) =>
    setTimeout(resolve, ms)
  );

/*
|--------------------------------------------------------------------------
| HTTP Helper
|--------------------------------------------------------------------------
*/

const request = async (
  method,
  path,
  {
    token,
    body,
  } = {}
) => {
  const headers = {
    'Content-Type': 'application/json',
  };

  if (token) {
    headers.Authorization =
      `Bearer ${token}`;
  }

  const response = await fetch(
    `http://127.0.0.1:${server.address().port}${path}`,
    {
      method,
      headers,
      body:
        body !== undefined
          ? JSON.stringify(body)
          : undefined,
    }
  );

  let data = null;

  try {
    data = await response.json();
  } catch {
    data = null;
  }

  return {
    status: response.status,
    data,
  };
};

/*
|--------------------------------------------------------------------------
| JWT Helpers
|--------------------------------------------------------------------------
*/

const getJWTSecret = () => {
  const secret =
    process.env.JWT_SECRET;

  assert(
    secret,
    'JWT_SECRET is not configured'
  );

  return secret;
};

const createToken = (user) => {
  return jwt.sign(
    {
      id: String(user._id),
    },
    getJWTSecret(),
    {
      expiresIn: '15m',
    }
  );
};

const getTestUser = async () => {
  const user =
    await User.findById(
      TEST_USER_ID
    ).select(
      '_id name username role status'
    );

  assert(
    user,
    `Test user not found: ${TEST_USER_ID}`
  );

  assert(
    user.status === 'active',
    `Test user is not active: ${user.status}`
  );

  return user;
};

const getAdminUser = async () => {
  const user =
    await User.findOne({
      role: {
        $in: [
          'moderator',
          'admin',
          'super_admin',
        ],
      },
      status: 'active',
    }).select(
      '_id name username role status'
    );

  assert(
    user,
    'No active admin/moderator/super_admin user found'
  );

  return user;
};

/*
|--------------------------------------------------------------------------
| Challenge Factory
|--------------------------------------------------------------------------
*/

const createExpiredChallenge = async ({
  title,
  duration,
  durationUnit,
}) => {
  const endAt = new Date(
    Date.now() - 60 * 60 * 1000
  );

  const startAt = new Date(
    endAt.getTime() -
      10 * 24 * 60 * 60 * 1000
  );

  const challenge =
    await ChallengeTemplate.create({
      title,
      category: 'consistency',
      description:
        'Temporary API master test challenge',
      difficulty: 'easy',
      type: 'fixed',
      status: 'expired',
      duration,
      durationUnit,
      startAt,
      endAt,
      totalRoxReward:
        durationUnit === 'monthly'
          ? 3000
          : 700,
      totalXpReward:
        durationUnit === 'monthly'
          ? 1500
          : 350,
      quizQuestions: [],
      dailySteps: [],
      image: '',
      isFeatured: false,
      createdBy: TEST_USER_ID,
    });

  createdIds.challenges.push(
    challenge._id
  );

  return challenge;
};

/*
|--------------------------------------------------------------------------
| User Challenge Factory
|--------------------------------------------------------------------------
*/

const createCompletedParticipant = async ({
  challengeId,
  totalDays,
}) => {
  const userChallenge =
    await UserChallenge.create({
      userId: TEST_USER_ID,
      challengeId,

      status: 'completed',

      joinedAt: new Date(
        Date.now() -
          10 * 24 * 60 * 60 * 1000
      ),

      completedAt: new Date(
        Date.now() -
          2 * 60 * 60 * 1000
      ),

      expiresAt: new Date(
        Date.now() -
          60 * 60 * 1000
      ),

      totalRoxEarned:
        totalDays === MONTHLY_DAYS
          ? 3000
          : 700,

      totalXpEarned:
        totalDays === MONTHLY_DAYS
          ? 1500
          : 350,

      completedTaskCount:
        totalDays,

      totalTaskCount:
        totalDays,

      rewardClaimed: true,

      rewardClaimedAt: new Date(
        Date.now() -
          60 * 60 * 1000
      ),
    });

  createdIds.userChallenges.push(
    userChallenge._id
  );

  return userChallenge;
};

/*
|--------------------------------------------------------------------------
| Daily Progress Factory
|--------------------------------------------------------------------------
*/

const createCompletedProgress = async ({
  challengeId,
  userChallengeId,
  totalDays,
}) => {
  const startDate = new Date(
    Date.now() -
      (
        totalDays + 2
      ) *
        24 *
        60 *
        60 *
        1000
  );

  const records = [];

  for (
    let day = 1;
    day <= totalDays;
    day += 1
  ) {
    const date = new Date(
      startDate.getTime() +
        (
          day - 1
        ) *
          24 *
          60 *
          60 *
          1000
    );

    records.push({
      userChallengeId,
      userId: TEST_USER_ID,
      challengeId,
      dayNumber: day,
      date,
      status: 'completed',
      completedTaskCount: 1,
      totalTaskCount: 1,
      completedAt: date,
    });
  }

  const inserted =
    await UserChallengeDailyProgress.insertMany(
      records
    );

  createdIds.progress.push(
    ...inserted.map(
      (record) => record._id
    )
  );

  return inserted;
};

/*
|--------------------------------------------------------------------------
| Setup
|--------------------------------------------------------------------------
*/

const setup = async () => {
  await connectDB();

  const [
    testUser,
    adminUser,
  ] = await Promise.all([
    getTestUser(),
    getAdminUser(),
  ]);

  /*
  |--------------------------------------------------------------------------
  | Temporary Weekly Challenge
  |--------------------------------------------------------------------------
  */

  weeklyChallenge =
    await createExpiredChallenge({
      title:
        `API TEST Weekly Winner ${Date.now()}`,
      duration: WEEKLY_DAYS,
      durationUnit: 'days',
    });

  weeklyUserChallenge =
    await createCompletedParticipant({
      challengeId:
        weeklyChallenge._id,
      totalDays:
        WEEKLY_DAYS,
    });

  await createCompletedProgress({
    challengeId:
      weeklyChallenge._id,
    userChallengeId:
      weeklyUserChallenge._id,
    totalDays:
      WEEKLY_DAYS,
  });

  /*
  |--------------------------------------------------------------------------
  | Temporary Monthly Challenge
  |--------------------------------------------------------------------------
  */

  monthlyChallenge =
    await createExpiredChallenge({
      title:
        `API TEST Monthly Winner ${Date.now()}`,
      duration: 1,
      durationUnit: 'monthly',
    });

  monthlyUserChallenge =
    await createCompletedParticipant({
      challengeId:
        monthlyChallenge._id,
      totalDays:
        MONTHLY_DAYS,
    });

  await createCompletedProgress({
    challengeId:
      monthlyChallenge._id,
    userChallengeId:
      monthlyUserChallenge._id,
    totalDays:
      MONTHLY_DAYS,
  });

  return {
    testUser,
    adminUser,
    userToken:
      createToken(testUser),
    adminToken:
      createToken(adminUser),
  };
};

/*
|--------------------------------------------------------------------------
| Cleanup
|--------------------------------------------------------------------------
*/

const cleanup = async () => {
  /*
  | Delete winners first because they reference
  | temporary challenge/userChallenge records.
  */

  if (
    createdIds.challenges.length
  ) {
    await ChallengeWinner.deleteMany({
      challengeId: {
        $in: createdIds.challenges,
      },
    });
  }

  if (
    createdIds.winners.length
  ) {
    await ChallengeWinner.deleteMany({
      _id: {
        $in: createdIds.winners,
      },
    });
  }

  if (
    createdIds.progress.length
  ) {
    await UserChallengeDailyProgress.deleteMany({
      _id: {
        $in: createdIds.progress,
      },
    });
  }

  if (
    createdIds.userChallenges.length
  ) {
    await UserChallenge.deleteMany({
      _id: {
        $in: createdIds.userChallenges,
      },
    });
  }

  if (
    createdIds.challenges.length
  ) {
    await ChallengeTemplate.deleteMany({
      _id: {
        $in: createdIds.challenges,
      },
    });
  }
};

/*
|--------------------------------------------------------------------------
| Test Runner
|--------------------------------------------------------------------------
*/

const run = async () => {
  console.log(
    '========================================'
  );

  console.log(
    '🚀 WEEKLY + MONTHLY WINNER API MASTER TEST'
  );

  console.log(
    '========================================'
  );

  const {
    userToken,
    adminToken,
  } = await setup();

  /*
  |--------------------------------------------------------------------------
  | WEEKLY WINNER
  |--------------------------------------------------------------------------
  */

  {
    const challengeId =
      String(
        weeklyChallenge._id
      );

    /*
    | GET before selection
    */

    const before =
      await request(
        'GET',
        `/api/challenges/${challengeId}/weekly/winner`,
        {
          token: userToken,
        }
      );

    assert(
      before.status === 200,
      `GET weekly winner before selection failed: ${JSON.stringify(before.data)}`
    );

    assert(
      before.data?.data?.hasWinner ===
        false,
      'Weekly winner should not exist before selection'
    );

    console.log(
      '✅ GET weekly winner before selection passed'
    );

    /*
    | Normal user must not select
    */

    const unauthorizedSelection =
      await request(
        'POST',
        `/api/challenges/${challengeId}/weekly/winner/select`,
        {
          token: userToken,
        }
      );

    assert(
      [401, 403].includes(
        unauthorizedSelection.status
      ),
      `Normal user should not select weekly winner: ${unauthorizedSelection.status}`
    );

    console.log(
      '✅ Weekly winner admin protection passed'
    );

    /*
    | Admin selection
    */

    const selected =
      await request(
        'POST',
        `/api/challenges/${challengeId}/weekly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      selected.status === 200,
      `Weekly winner selection failed: ${JSON.stringify(selected.data)}`
    );

    assert(
      selected.data?.data?.hasWinner ===
        true,
      'Weekly selection should return hasWinner=true'
    );

    assert(
      selected.data?.data?.alreadySelected ===
        false,
      'First weekly selection must not be marked alreadySelected'
    );

    assert(
      selected.data?.data?.winner?.winnerType ===
        'weekly',
      'Winner type must be weekly'
    );

    assert(
      selected.data?.data?.winner?.rank ===
        1,
      'Weekly winner rank must be 1'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.completedDays ===
        WEEKLY_DAYS,
      'Weekly winner must have 7 completed days'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.missedDays ===
        0,
      'Weekly winner must have 0 missed days'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.completionPercentage ===
        100,
      'Weekly winner completion must be 100%'
    );

    weeklyWinner =
      selected.data.data.winner;

    createdIds.winners.push(
      weeklyWinner._id
    );

    console.log(
      '✅ POST weekly winner selection passed'
    );

    /*
    | GET after selection
    */

    const after =
      await request(
        'GET',
        `/api/challenges/${challengeId}/weekly/winner`,
        {
          token: userToken,
        }
      );

    assert(
      after.status === 200,
      `GET weekly winner after selection failed: ${JSON.stringify(after.data)}`
    );

    assert(
      after.data?.data?.hasWinner ===
        true,
      'Weekly winner should exist after selection'
    );

    assert(
      String(
        after.data.data.winner._id
      ) ===
        String(
          weeklyWinner._id
        ),
      'GET weekly winner returned different winner'
    );

    console.log(
      '✅ GET weekly winner after selection passed'
    );

    /*
    | Idempotency
    */

    const repeated =
      await request(
        'POST',
        `/api/challenges/${challengeId}/weekly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      repeated.status === 200,
      `Repeated weekly selection failed: ${JSON.stringify(repeated.data)}`
    );

    assert(
      repeated.data?.data?.alreadySelected ===
        true,
      'Repeated weekly selection must be idempotent'
    );

    assert(
      String(
        repeated.data.data.winner._id
      ) ===
        String(
          weeklyWinner._id
        ),
      'Repeated weekly selection returned another winner'
    );

    console.log(
      '✅ Weekly winner idempotency passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | MONTHLY WINNER
  |--------------------------------------------------------------------------
  */

  {
    const challengeId =
      String(
        monthlyChallenge._id
      );

    /*
    | GET before selection
    */

    const before =
      await request(
        'GET',
        `/api/challenges/${challengeId}/monthly/winner`,
        {
          token: userToken,
        }
      );

    assert(
      before.status === 200,
      `GET monthly winner before selection failed: ${JSON.stringify(before.data)}`
    );

    assert(
      before.data?.data?.hasWinner ===
        false,
      'Monthly winner should not exist before selection'
    );

    console.log(
      '✅ GET monthly winner before selection passed'
    );

    /*
    | Normal user protection
    */

    const unauthorizedSelection =
      await request(
        'POST',
        `/api/challenges/${challengeId}/monthly/winner/select`,
        {
          token: userToken,
        }
      );

    assert(
      [401, 403].includes(
        unauthorizedSelection.status
      ),
      `Normal user should not select monthly winner: ${unauthorizedSelection.status}`
    );

    console.log(
      '✅ Monthly winner admin protection passed'
    );

    /*
    | Admin selection
    */

    const selected =
      await request(
        'POST',
        `/api/challenges/${challengeId}/monthly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      selected.status === 200,
      `Monthly winner selection failed: ${JSON.stringify(selected.data)}`
    );

    assert(
      selected.data?.data?.hasWinner ===
        true,
      'Monthly selection should return hasWinner=true'
    );

    assert(
      selected.data?.data?.alreadySelected ===
        false,
      'First monthly selection must not be alreadySelected'
    );

    assert(
      selected.data?.data?.winner?.winnerType ===
        'monthly',
      'Winner type must be monthly'
    );

    assert(
      selected.data?.data?.winner?.rank ===
        1,
      'Monthly winner rank must be 1'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.completedDays ===
        MONTHLY_DAYS,
      'Monthly winner must have exactly 30 completed days'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.missedDays ===
        0,
      'Monthly winner must have 0 missed days'
    );

    assert(
      selected.data?.data?.winner?.winningMetrics
        ?.completionPercentage ===
        100,
      'Monthly winner completion must be 100%'
    );

    monthlyWinner =
      selected.data.data.winner;

    createdIds.winners.push(
      monthlyWinner._id
    );

    console.log(
      '✅ POST monthly winner selection passed'
    );

    /*
    | GET after selection
    */

    const after =
      await request(
        'GET',
        `/api/challenges/${challengeId}/monthly/winner`,
        {
          token: userToken,
        }
      );

    assert(
      after.status === 200,
      `GET monthly winner after selection failed: ${JSON.stringify(after.data)}`
    );

    assert(
      after.data?.data?.hasWinner ===
        true,
      'Monthly winner should exist after selection'
    );

    assert(
      String(
        after.data.data.winner._id
      ) ===
        String(
          monthlyWinner._id
        ),
      'GET monthly winner returned different winner'
    );

    console.log(
      '✅ GET monthly winner after selection passed'
    );

    /*
    | Idempotency
    */

    const repeated =
      await request(
        'POST',
        `/api/challenges/${challengeId}/monthly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      repeated.status === 200,
      `Repeated monthly selection failed: ${JSON.stringify(repeated.data)}`
    );

    assert(
      repeated.data?.data?.alreadySelected ===
        true,
      'Repeated monthly selection must be idempotent'
    );

    assert(
      String(
        repeated.data.data.winner._id
      ) ===
        String(
          monthlyWinner._id
        ),
      'Repeated monthly selection returned another winner'
    );

    console.log(
      '✅ Monthly winner idempotency passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | WRONG CHALLENGE TYPE PROTECTION
  |--------------------------------------------------------------------------
  */

  {
    const weeklyId =
      String(
        weeklyChallenge._id
      );

    const monthlyId =
      String(
        monthlyChallenge._id
      );

    /*
    | Monthly endpoint on weekly challenge
    */

    const monthlyOnWeekly =
      await request(
        'POST',
        `/api/challenges/${weeklyId}/monthly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      monthlyOnWeekly.status ===
        400,
      'Monthly winner must reject weekly challenge'
    );

    assert(
      String(
        monthlyOnWeekly.data?.message ||
          monthlyOnWeekly.data?.error ||
          ''
      ).toLowerCase()
        .includes(
          'monthly'
        ),
      `Unexpected monthly-on-weekly error: ${JSON.stringify(monthlyOnWeekly.data)}`
    );

    console.log(
      '✅ Monthly-on-weekly protection passed'
    );

    /*
    | Weekly endpoint on monthly challenge
    */

    const weeklyOnMonthly =
      await request(
        'POST',
        `/api/challenges/${monthlyId}/weekly/winner/select`,
        {
          token: adminToken,
        }
      );

    assert(
      weeklyOnMonthly.status ===
        400,
      'Weekly winner must reject monthly challenge'
    );

    assert(
      String(
        weeklyOnMonthly.data?.message ||
          weeklyOnMonthly.data?.error ||
          ''
      ).toLowerCase()
        .includes(
          'weekly'
        ),
      `Unexpected weekly-on-monthly error: ${JSON.stringify(weeklyOnMonthly.data)}`
    );

    console.log(
      '✅ Weekly-on-monthly protection passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | CONCURRENT WEEKLY SELECTION
  |--------------------------------------------------------------------------
  |
  | Winner already exists, so all concurrent
  | calls must return the same winner.
  |
  */

  {
    const challengeId =
      String(
        weeklyChallenge._id
      );

    const results =
      await Promise.all(
        Array.from(
          {
            length: 5,
          },
          () =>
            request(
              'POST',
              `/api/challenges/${challengeId}/weekly/winner/select`,
              {
                token: adminToken,
              }
            )
        )
      );

    for (const result of results) {
      assert(
        result.status === 200,
        `Concurrent weekly selection failed: ${JSON.stringify(result.data)}`
      );

      assert(
        result.data?.data?.hasWinner ===
          true,
        'Concurrent weekly selection must return winner'
      );

      assert(
        String(
          result.data.data.winner._id
        ) ===
          String(
            weeklyWinner._id
          ),
        'Concurrent weekly requests returned different winner IDs'
      );
    }

    const dbCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          weeklyChallenge._id,
        winnerType: 'weekly',
      });

    assert(
      dbCount === 1,
      `Expected exactly 1 weekly winner, found ${dbCount}`
    );

    console.log(
      '✅ Concurrent weekly winner selection passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | CONCURRENT MONTHLY SELECTION
  |--------------------------------------------------------------------------
  */

  {
    const challengeId =
      String(
        monthlyChallenge._id
      );

    const results =
      await Promise.all(
        Array.from(
          {
            length: 5,
          },
          () =>
            request(
              'POST',
              `/api/challenges/${challengeId}/monthly/winner/select`,
              {
                token: adminToken,
              }
            )
        )
      );

    for (const result of results) {
      assert(
        result.status === 200,
        `Concurrent monthly selection failed: ${JSON.stringify(result.data)}`
      );

      assert(
        result.data?.data?.hasWinner ===
          true,
        'Concurrent monthly selection must return winner'
      );

      assert(
        String(
          result.data.data.winner._id
        ) ===
          String(
            monthlyWinner._id
          ),
        'Concurrent monthly requests returned different winner IDs'
      );
    }

    const dbCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          monthlyChallenge._id,
        winnerType: 'monthly',
      });

    assert(
      dbCount === 1,
      `Expected exactly 1 monthly winner, found ${dbCount}`
    );

    console.log(
      '✅ Concurrent monthly winner selection passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | DB INTEGRITY
  |--------------------------------------------------------------------------
  */

  {
    const weeklyDBWinner =
      await ChallengeWinner.findOne({
        challengeId:
          weeklyChallenge._id,
        winnerType:
          'weekly',
      }).lean();

    const monthlyDBWinner =
      await ChallengeWinner.findOne({
        challengeId:
          monthlyChallenge._id,
        winnerType:
          'monthly',
      }).lean();

    assert(
      weeklyDBWinner,
      'Weekly winner missing from DB'
    );

    assert(
      monthlyDBWinner,
      'Monthly winner missing from DB'
    );

    assert(
      String(
        weeklyDBWinner.winnerUserId
      ) ===
        TEST_USER_ID,
      'Weekly winner user mismatch'
    );

    assert(
      String(
        monthlyDBWinner.winnerUserId
      ) ===
        TEST_USER_ID,
      'Monthly winner user mismatch'
    );

    assert(
      weeklyDBWinner.winningMetrics
        .completedDays ===
        7,
      'Weekly DB metrics completedDays mismatch'
    );

    assert(
      monthlyDBWinner.winningMetrics
        .completedDays ===
        30,
      'Monthly DB metrics completedDays mismatch'
    );

    assert(
      weeklyDBWinner.winningMetrics
        .completionPercentage ===
        100,
      'Weekly DB completion percentage mismatch'
    );

    assert(
      monthlyDBWinner.winningMetrics
        .completionPercentage ===
        100,
      'Monthly DB completion percentage mismatch'
    );

    assert(
      weeklyDBWinner.status ===
        'selected',
      'Weekly winner status must be selected'
    );

    assert(
      monthlyDBWinner.status ===
        'selected',
      'Monthly winner status must be selected'
    );

    console.log(
      '✅ Weekly + Monthly winner DB integrity passed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | FINAL SUMMARY
  |--------------------------------------------------------------------------
  */

  console.log(
    '========================================'
  );

  console.log(
    '🎉 WEEKLY + MONTHLY WINNER API MASTER TEST PASSED'
  );

  console.log(
    '========================================'
  );

  console.log(
    `Weekly  → Rank=1, Completed=${WEEKLY_DAYS}, Missed=0, Completion=100%`
  );

  console.log(
    `Monthly → Rank=1, Completed=${MONTHLY_DAYS}, Missed=0, Completion=100%`
  );

  console.log(
    'Weekly Idempotency=PASS, Concurrency=PASS'
  );

  console.log(
    'Monthly Idempotency=PASS, Concurrency=PASS'
  );

  console.log(
    'Wrong Challenge Type Protection=PASS'
  );

  console.log(
    'Admin Protection=PASS'
  );

  console.log(
    'DB Integrity=PASS'
  );

  console.log(
    '========================================'
  );
};


/*
|--------------------------------------------------------------------------
| Main
|--------------------------------------------------------------------------
*/

try {
  server = app.listen(
    0,
    '127.0.0.1',
    async () => {
      try {
        await run();
      } catch (error) {
        console.error(
          '\n❌ WEEKLY + MONTHLY WINNER API MASTER TEST FAILED\n'
        );

        console.error(
          error?.stack ||
            error
        );

        process.exitCode = 1;
      } finally {
        try {
          await cleanup();
        } catch (cleanupError) {
          console.error(
            'Cleanup error:',
            cleanupError
          );

          process.exitCode = 1;
        }

        await sleep(100);

        if (server) {
          server.close();
        }

        if (
          mongoose.connection.readyState !==
          0
        ) {
          await mongoose.connection.close();
        }
      }
    }
  );
} catch (error) {
  console.error(
    error?.stack ||
      error
  );

  process.exitCode = 1;
}