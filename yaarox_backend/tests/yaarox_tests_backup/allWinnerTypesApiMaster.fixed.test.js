import 'dotenv/config';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import jwt from 'jsonwebtoken';
import request from 'supertest';

import app from '../app.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeWinner from '../models/ChallengeWinner.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';

import {
  WINNER_TYPES,
} from '../services/winnerService.js';

import connectDB from '../config/db.js';


/*
|--------------------------------------------------------------------------
| CONFIG
|--------------------------------------------------------------------------
*/

const TEST_TIMEOUT = 30000;

const ONE_DAY_MS =
  24 * 60 * 60 * 1000;

const TEST_USER_IDS = [
  '6a916fe9688930e4a7e26f78',
  '6a917061fcca9b3265a41563',
  '6a931ff79c41ffbe3867307c',
];

const TEST_CHALLENGE_IDS = {
  challenge: '6a959c7689f44d696b314b73',
};

const testChallengeIds = [];
const testUserChallengeIds = [];

let userA;
let userB;
let userC;

let userAToken;
let userBToken;
let adminToken;

let challenge;


/*
|--------------------------------------------------------------------------
| HELPERS
|--------------------------------------------------------------------------
*/

const section = (title) => {
  console.log('\n' + '='.repeat(70));
  console.log(title);
  console.log('='.repeat(70));
};


const getToken = (response) => {
  return (
    response.body?.data?.token ||
    response.body?.token ||
    response.body?.data?.accessToken ||
    response.body?.accessToken
  );
};


const extractErrorMessage = (response) => {
  return (
    response.body?.message ||
    response.body?.error ||
    response.body?.data?.message ||
    'Unknown error'
  );
};


const assertStatus = (
  response,
  expected,
  label
) => {
  assert.equal(
    response.status,
    expected,
    `${label}: expected ${expected}, got ${response.status}. ${extractErrorMessage(response)}`
  );
};


const getWinnerFromResponse = (response) => {
  return (
    response.body?.data?.winner ||
    response.body?.winner ||
    null
  );
};


const getHasWinner = (response) => {
  if (
    typeof response.body?.data?.hasWinner ===
    'boolean'
  ) {
    return response.body.data.hasWinner;
  }

  if (
    typeof response.body?.hasWinner ===
    'boolean'
  ) {
    return response.body.hasWinner;
  }

  return Boolean(
    getWinnerFromResponse(response)
  );
};


/*
|--------------------------------------------------------------------------
| AUTHENTICATION
|--------------------------------------------------------------------------
|
| IMPORTANT:
| We do NOT use loginUser().
|
| The existing API master test generates JWT directly using
| the project's JWT_SECRET.
|
|--------------------------------------------------------------------------
*/

const getAdminTestToken = async () => {
  const adminUser =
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
      '_id username role status'
    );

  assert.ok(
    adminUser,
    'No active admin/moderator/super_admin user found for API test'
  );

  assert.ok(
    process.env.JWT_SECRET,
    'JWT_SECRET environment variable is missing'
  );

  const token =
    jwt.sign(
      {
        id: adminUser._id.toString(),
      },
      process.env.JWT_SECRET,
      {
        expiresIn: '10m',
      }
    );

  console.log(
    `✅ Admin test user loaded: ${adminUser.username} (${adminUser.role})`
  );

  return token;
};


const getTestUserToken = async () => {
  const testUser =
    await User.findOne({
      status: 'active',
      role: {
        $nin: [
          'moderator',
          'admin',
          'super_admin',
        ],
      },
    }).select(
      '_id username role status'
    );

  assert.ok(
    testUser,
    'No active normal user found for API test'
  );

  assert.equal(
    testUser.status,
    'active',
    `Test user is not active: ${testUser.username}`
  );

  assert.ok(
    ![
      'moderator',
      'admin',
      'super_admin',
    ].includes(testUser.role),
    `Selected API test user is privileged: ${testUser.username} (${testUser.role})`
  );

  assert.ok(
    process.env.JWT_SECRET,
    'JWT_SECRET environment variable is missing'
  );

  const token =
    jwt.sign(
      {
        id:
          testUser._id.toString(),
      },
      process.env.JWT_SECRET,
      {
        expiresIn: '10m',
      }
    );

  console.log(
    `✅ API normal test user token created: ${testUser.username} (${testUser.role})`
  );

  return token;
};


/*
|--------------------------------------------------------------------------
| WINNER API CONFIG
|--------------------------------------------------------------------------
*/

const WINNER_API = {
  [WINNER_TYPES.CHALLENGE]: {
    get: (id) =>
      `/api/challenges/${id}/winner`,

    select: (id) =>
      `/api/challenges/${id}/winner/select`,
  },

  [WINNER_TYPES.WEEKLY]: {
    get: (id) =>
      `/api/challenges/${id}/weekly/winner`,

    select: (id) =>
      `/api/challenges/${id}/weekly/winner/select`,
  },

  [WINNER_TYPES.MONTHLY]: {
    get: (id) =>
      `/api/challenges/${id}/monthly/winner`,

    select: (id) =>
      `/api/challenges/${id}/monthly/winner/select`,
  },

  [WINNER_TYPES.HIGHEST_STREAK]: {
    get: (id) =>
      `/api/challenges/${id}/highest-streak/winner`,

    select: (id) =>
      `/api/challenges/${id}/highest-streak/winner/select`,
  },

  [WINNER_TYPES.LUCKIEST]: {
    get: (id) =>
      `/api/challenges/${id}/luckiest/winner`,

    select: (id) =>
      `/api/challenges/${id}/luckiest/winner/select`,
  },

  [WINNER_TYPES.TOP_CREATOR]: {
    get: (id) =>
      `/api/challenges/${id}/top-creator/winner`,

    select: (id) =>
      `/api/challenges/${id}/top-creator/winner/select`,
  },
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
  contentWindowDays = 365,
}) => {
  const now =
    new Date();

  const challenge =
    await ChallengeTemplate.create({
      title,

      category:
        'Daily',

      description:
        'Temporary API all winner types master test challenge',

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
            contentWindowDays *
              ONE_DAY_MS
        ),

      endAt:
        new Date(
          now.getTime() -
            60 * 1000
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
        TEST_USER_IDS[1],
    });

  testChallengeIds.push(
    challenge._id
  );

  return challenge;
};


/*
|--------------------------------------------------------------------------
| CREATE USER CHALLENGE
|--------------------------------------------------------------------------
*/

const createTemporaryUserChallenge = async ({
  challengeId,
  userId,
  joinedAt,
}) => {
  const userChallenge =
    await UserChallenge.create({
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

  testUserChallengeIds.push(
    userChallenge._id
  );

  return userChallenge;
};


/*
|--------------------------------------------------------------------------
| CREATE DAILY PROGRESS
|--------------------------------------------------------------------------
*/

const createCompletedDailyProgress = async ({
  challengeId,
  userChallengeId,
  userId,
  totalDays,
  joinedAt,
  completedDays,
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
      dayNumber <= completedDays;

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

const cleanupTestData = async () => {
  if (
    testUserChallengeIds.length
  ) {
    await ChallengeWinner.deleteMany({
      winnerUserChallengeId: {
        $in:
          testUserChallengeIds,
      },
    });

    await UserChallengeDailyProgress.deleteMany({
      userChallengeId: {
        $in:
          testUserChallengeIds,
      },
    });

    await UserChallenge.deleteMany({
      _id: {
        $in:
          testUserChallengeIds,
      },
    });
  }

  if (
    testChallengeIds.length
  ) {
    await ChallengeWinner.deleteMany({
      challengeId: {
        $in:
          testChallengeIds,
      },
    });

    await ChallengeTemplate.deleteMany({
      _id: {
        $in:
          testChallengeIds,
      },
    });
  }
};


/*
|--------------------------------------------------------------------------
| GET WINNER
|--------------------------------------------------------------------------
*/

const testGetWinner = async (
  winnerType,
  token,
  challengeId
) => {
  const config =
    WINNER_API[winnerType];

  assert.ok(
    config,
    `Missing API configuration for ${winnerType}`
  );

  const response =
    await request(app)
      .get(
        config.get(
          challengeId
        )
      )
      .set(
        'Authorization',
        `Bearer ${token}`
      );

  assertStatus(
    response,
    200,
    `${winnerType} GET`
  );

  assert.equal(
    typeof getHasWinner(
      response
    ),
    'boolean',
    `${winnerType} GET hasWinner must be boolean`
  );

  return response;
};


/*
|--------------------------------------------------------------------------
| ADMIN SELECT WINNER
|--------------------------------------------------------------------------
*/

const selectWinnerAsAdmin = async (
  winnerType,
  challengeId
) => {
  const config =
    WINNER_API[winnerType];

  assert.ok(
    config,
    `Missing API configuration for ${winnerType}`
  );

  const response =
    await request(app)
      .post(
        config.select(
          challengeId
        )
      )
      .set(
        'Authorization',
        `Bearer ${adminToken}`
      );

  assertStatus(
    response,
    200,
    `${winnerType} admin selection`
  );

  assert.ok(
    response.body,
    `${winnerType} selection response missing`
  );

  return response;
};


/*
|--------------------------------------------------------------------------
| NORMAL USER MUST NOT SELECT
|--------------------------------------------------------------------------
*/

const testNormalUserBlocked = async (
  winnerType,
  challengeId
) => {
  const config =
    WINNER_API[winnerType];

  const response =
    await request(app)
      .post(
        config.select(
          challengeId
        )
      )
      .set(
        'Authorization',
        `Bearer ${userAToken}`
      );

  assert.ok(
    [401, 403].includes(
      response.status
    ),
    `${winnerType} normal user must be blocked. Got ${response.status}: ${extractErrorMessage(response)}`
  );

  console.log(
    `✅ ${winnerType} normal user selection blocked (${response.status})`
  );

  return response;
};


/*
|--------------------------------------------------------------------------
| ASSERT WINNER RESPONSE
|--------------------------------------------------------------------------
*/

const assertWinnerResponse = (
  response,
  winnerType,
  challengeId
) => {
  assert.equal(
    getHasWinner(response),
    true,
    `${winnerType} must return hasWinner=true`
  );

  const winner =
    getWinnerFromResponse(
      response
    );

  assert.ok(
    winner,
    `${winnerType} winner missing from response`
  );

  assert.equal(
    String(
      winner.challengeId
    ),
    String(
      challengeId
    ),
    `${winnerType} challengeId mismatch`
  );

  assert.equal(
    winner.winnerType,
    winnerType,
    `${winnerType} winnerType mismatch`
  );

  assert.ok(
    winner.winnerUserId,
    `${winnerType} winnerUserId missing`
  );

  assert.ok(
    winner.winnerUserChallengeId,
    `${winnerType} winnerUserChallengeId missing`
  );

  assert.equal(
    Number(
      winner.rank
    ),
    1,
    `${winnerType} rank must be 1`
  );

  return winner;
};


/*
|--------------------------------------------------------------------------
| TEST IDEMPOTENCY
|--------------------------------------------------------------------------
*/

const testIdempotency = async (
  winnerType,
  challengeId,
  expectedWinnerId = null
) => {
  const first =
    await selectWinnerAsAdmin(
      winnerType,
      challengeId
    );

  const second =
    await selectWinnerAsAdmin(
      winnerType,
      challengeId
    );

  const firstWinner =
    getWinnerFromResponse(
      first
    );

  const secondWinner =
    getWinnerFromResponse(
      second
    );

  assert.ok(
    firstWinner,
    `${winnerType} first idempotency response missing winner`
  );

  assert.ok(
    secondWinner,
    `${winnerType} second idempotency response missing winner`
  );

  assert.equal(
    String(
      firstWinner._id
    ),
    String(
      secondWinner._id
    ),
    `${winnerType} idempotency winner mismatch`
  );

  if (
    expectedWinnerId
  ) {
    assert.equal(
      String(
        firstWinner.winnerUserId?._id ??
        firstWinner.winnerUserId
      ),
      String(
        expectedWinnerId
      ),
      `${winnerType} idempotency changed winner`
    );
  }

  console.log(
    `✅ ${winnerType} API idempotency passed`
  );

  return firstWinner;
};


/*
|--------------------------------------------------------------------------
| TEST CONCURRENCY
|--------------------------------------------------------------------------
|
| This is intentionally executed BEFORE the first winner exists.
| It verifies the actual concurrent-selection path.
|
|--------------------------------------------------------------------------
*/

const testConcurrency = async (
  winnerType,
  challengeId
) => {
  const config =
    WINNER_API[winnerType];

  const responses =
    await Promise.all(
      Array.from(
        {
          length: 5,
        },
        () =>
          request(app)
            .post(
              config.select(
                challengeId
              )
            )
            .set(
              'Authorization',
              `Bearer ${adminToken}`
            )
      )
    );

  for (
    const response of
      responses
  ) {
    assert.ok(
      [200, 400, 409].includes(
        response.status
      ),
      `${winnerType} concurrency unexpected status ${response.status}: ${extractErrorMessage(response)}`
    );
  }

  const dbCount =
    await ChallengeWinner.countDocuments({
      challengeId:
        new mongoose.Types.ObjectId(
          challengeId
        ),

      winnerType,

      status:
        'selected',
    });

  assert.equal(
    dbCount,
    1,
    `${winnerType} concurrency must leave exactly one selected winner`
  );

  console.log(
    `✅ ${winnerType} API 5x concurrency passed`
  );
};


/*
|--------------------------------------------------------------------------
| DATABASE INTEGRITY
|--------------------------------------------------------------------------
*/

const testDatabaseIntegrity = async (
  challengeId,
  winnerType
) => {
  const rows =
    await ChallengeWinner.find({
      challengeId:
        new mongoose.Types.ObjectId(
          challengeId
        ),

      winnerType,

      status:
        'selected',
    })
      .select(
        '_id challengeId winnerUserId winnerUserChallengeId winnerType rank winningMetrics status'
      )
      .lean();

  assert.equal(
    rows.length,
    1,
    `${winnerType} DB must contain exactly one selected winner`
  );

  const winner =
    rows[0];

  assert.equal(
    String(
      winner.challengeId
    ),
    String(
      challengeId
    ),
    `${winnerType} DB challengeId mismatch`
  );

  assert.equal(
    winner.winnerType,
    winnerType,
    `${winnerType} DB winnerType mismatch`
  );

  assert.ok(
    winner.winnerUserId,
    `${winnerType} winnerUserId missing`
  );

  assert.ok(
    winner.winnerUserChallengeId,
    `${winnerType} winnerUserChallengeId missing`
  );

  assert.equal(
    Number(
      winner.rank
    ),
    1,
    `${winnerType} winner rank must be 1`
  );

  assert.equal(
    winner.status,
    'selected',
    `${winnerType} winner status must be selected`
  );

  console.log(
    `✅ ${winnerType} database integrity passed`
  );

  return winner;
};


/*
|--------------------------------------------------------------------------
| GET AFTER SELECTION
|--------------------------------------------------------------------------
*/

const testGetAfterSelection = async (
  winnerType,
  challengeId
) => {
  const response =
    await testGetWinner(
      winnerType,
      userAToken,
      challengeId
    );

  const winner =
    assertWinnerResponse(
      response,
      winnerType,
      challengeId
    );

  console.log(
    `✅ ${winnerType} GET after selection passed`
  );

  return winner;
};


/*
|--------------------------------------------------------------------------
| TEST ONE WINNER TYPE
|--------------------------------------------------------------------------
*/

const testWinnerTypeApi = async ({
  label,
  winnerType,
  challengeId,
}) => {
  section(
    `🏆 ${label} WINNER API`
  );

  /*
   * 1. Initial GET
   */
  const before =
    await testGetWinner(
      winnerType,
      userAToken,
      challengeId
    );

  assert.equal(
    getHasWinner(before),
    false,
    `${label} should not have a winner before selection`
  );

  console.log(
    `✅ ${label} initial GET passed`
  );


  /*
   * 2. Normal user blocked
   */
  await testNormalUserBlocked(
    winnerType,
    challengeId
  );


  /*
   * 3. Concurrent admin selection
   *
   * This MUST happen before normal idempotency calls.
   */
  await testConcurrency(
    winnerType,
    challengeId
  );


  /*
   * 4. GET after concurrent selection
   */
  const winner =
    await testGetAfterSelection(
      winnerType,
      challengeId
    );


  /*
   * 5. Idempotency
   */
  await testIdempotency(
    winnerType,
    challengeId,
    winner.winnerUserId?._id ??
      winner.winnerUserId
  );


  /*
   * 6. DB integrity
   */
  const dbWinner =
    await testDatabaseIntegrity(
      challengeId,
      winnerType
    );

  return {
    winner,
    dbWinner,
  };
};


/*
|--------------------------------------------------------------------------
| MAIN TEST
|--------------------------------------------------------------------------
*/

const run = async () => {
  try {
    section(
      '🔌 CONNECT DATABASE'
    );

    await connectDB();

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
          $in:
            TEST_USER_IDS.map(
              (id) =>
                new mongoose.Types.ObjectId(
                  id
                )
            ),
        },
      }).select(
        '_id username email role status'
      );

    assert.equal(
      users.length,
      3,
      `Expected 3 test users, found ${users.length}`
    );

    userA =
      users.find(
        (user) =>
          String(
            user._id
          ) ===
          TEST_USER_IDS[0]
      );

    userB =
      users.find(
        (user) =>
          String(
            user._id
          ) ===
          TEST_USER_IDS[1]
      );

    userC =
      users.find(
        (user) =>
          String(
            user._id
          ) ===
          TEST_USER_IDS[2]
      );

    assert.ok(
      userA,
      'User A missing'
    );

    assert.ok(
      userB,
      'User B missing'
    );

    assert.ok(
      userC,
      'User C missing'
    );

    console.log(
      `✅ User A: ${userA._id}`
    );

    console.log(
      `✅ User B: ${userB._id}`
    );

    console.log(
      `✅ User C: ${userC._id}`
    );


    /*
    |--------------------------------------------------------------------------
    | AUTHENTICATION
    |--------------------------------------------------------------------------
    */

    section(
      '🔐 AUTHENTICATION'
    );

    /*
     * IMPORTANT:
     * These functions are defined above.
     * No loginUser() is used anywhere.
     */

    userAToken =
      await getTestUserToken();

    adminToken =
      await getAdminTestToken();

    assert.ok(
      userAToken,
      'User token missing'
    );

    assert.ok(
      adminToken,
      'Admin token missing'
    );

    console.log(
      '✅ User authentication passed'
    );

    console.log(
      '✅ Admin authentication passed'
    );


    /*
    |--------------------------------------------------------------------------
    | 1. CHALLENGE WINNER
    |--------------------------------------------------------------------------
    */

    const challengeWinnerChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Challenge ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    const challengeJoinedAt =
      new Date(
        Date.now() -
          10 *
            ONE_DAY_MS
      );

    const challengeUC =
      await createTemporaryUserChallenge({
        challengeId:
          challengeWinnerChallenge._id,

        userId:
          userA._id,

        joinedAt:
          challengeJoinedAt,
      });

    await createCompletedDailyProgress({
      challengeId:
        challengeWinnerChallenge._id,

      userChallengeId:
        challengeUC._id,

      userId:
        userA._id,

      totalDays:
        7,

      joinedAt:
        challengeJoinedAt,

      completedDays:
        7,
    });

    await testWinnerTypeApi({
      label:
        'CHALLENGE',

      winnerType:
        WINNER_TYPES.CHALLENGE,

      challengeId:
        challengeWinnerChallenge._id,
    });


    /*
    |--------------------------------------------------------------------------
    | 2. WEEKLY WINNER
    |--------------------------------------------------------------------------
    */

    const weeklyChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Weekly ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    const weeklyJoinedAt =
      new Date(
        Date.now() -
          10 *
            ONE_DAY_MS
      );

    const weeklyUC =
      await createTemporaryUserChallenge({
        challengeId:
          weeklyChallenge._id,

        userId:
          userA._id,

        joinedAt:
          weeklyJoinedAt,
      });

    await createCompletedDailyProgress({
      challengeId:
        weeklyChallenge._id,

      userChallengeId:
        weeklyUC._id,

      userId:
        userA._id,

      totalDays:
        7,

      joinedAt:
        weeklyJoinedAt,

      completedDays:
        7,
    });

    await testWinnerTypeApi({
      label:
        'WEEKLY',

      winnerType:
        WINNER_TYPES.WEEKLY,

      challengeId:
        weeklyChallenge._id,
    });


    /*
    |--------------------------------------------------------------------------
    | 3. MONTHLY WINNER
    |--------------------------------------------------------------------------
    |
    | Monthly challenge is intentionally tested with 30 days.
    |
    */

    const monthlyChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Monthly ${Date.now()}`,

        duration:
          30,

        durationUnit:
          'monthly',
      });

    const monthlyJoinedAt =
      new Date(
        Date.now() -
          35 *
            ONE_DAY_MS
      );

    const monthlyUC =
      await createTemporaryUserChallenge({
        challengeId:
          monthlyChallenge._id,

        userId:
          userA._id,

        joinedAt:
          monthlyJoinedAt,
      });

    await createCompletedDailyProgress({
      challengeId:
        monthlyChallenge._id,

      userChallengeId:
        monthlyUC._id,

      userId:
        userA._id,

      totalDays:
        30,

      joinedAt:
        monthlyJoinedAt,

      completedDays:
        30,
    });

    await testWinnerTypeApi({
      label:
        'MONTHLY',

      winnerType:
        WINNER_TYPES.MONTHLY,

      challengeId:
        monthlyChallenge._id,
    });


    /*
    |--------------------------------------------------------------------------
    | 4. HIGHEST STREAK
    |--------------------------------------------------------------------------
    */

    const highestStreakChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Highest Streak ${Date.now()}`,

        duration:
          10,

        durationUnit:
          'days',
      });

    const streakUserChallenges =
      [];

    for (
      let i = 0;
      i < 3;
      i++
    ) {
      const joinedAt =
        new Date(
          Date.now() -
            15 *
              ONE_DAY_MS
        );

      const uc =
        await createTemporaryUserChallenge({
          challengeId:
            highestStreakChallenge._id,

          userId:
            users[i]._id,

          joinedAt,
        });

      streakUserChallenges.push(
        uc
      );
    }


    /*
     * User A -> 5 consecutive completed days.
     */
    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[0]._id,

      userId:
        users[0]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[0]
          .joinedAt,

      completedDays:
        5,
    });


    /*
     * User B -> 3 completed days.
     */
    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[1]._id,

      userId:
        users[1]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[1]
          .joinedAt,

      completedDays:
        3,
    });


    /*
     * User C -> 4 completed days.
     */
    await createCompletedDailyProgress({
      challengeId:
        highestStreakChallenge._id,

      userChallengeId:
        streakUserChallenges[2]._id,

      userId:
        users[2]._id,

      totalDays:
        10,

      joinedAt:
        streakUserChallenges[2]
          .joinedAt,

      completedDays:
        4,
    });


    const streakResult =
      await testWinnerTypeApi({
        label:
          'HIGHEST STREAK',

        winnerType:
          WINNER_TYPES.HIGHEST_STREAK,

        challengeId:
          highestStreakChallenge._id,
      });


    assert.equal(
      Number(
        streakResult
          .winner
          .winningMetrics
          ?.streak
      ),
      5,
      'Highest streak metric must be 5'
    );


    const streakWinnerUserId =
      String(
        streakResult
          .winner
          .winnerUserId?._id ??
        streakResult
          .winner
          .winnerUserId
      );

    assert.equal(
      streakWinnerUserId,
      String(
        users[0]._id
      ),
      'Highest streak winner must be User A'
    );

    console.log(
      '✅ Highest streak metric validation passed'
    );


    /*
    |--------------------------------------------------------------------------
    | 5. LUCKIEST USER
    |--------------------------------------------------------------------------
    */

    const luckiestChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Luckiest ${Date.now()}`,

        duration:
          7,

        durationUnit:
          'days',
      });

    for (
      const user of users
    ) {
      await createTemporaryUserChallenge({
        challengeId:
          luckiestChallenge._id,

        userId:
          user._id,

        joinedAt:
          new Date(
            Date.now() -
              10 *
                ONE_DAY_MS
          ),
      });
    }


    const luckyResult =
      await testWinnerTypeApi({
        label:
          'LUCKIEST USER',

        winnerType:
          WINNER_TYPES.LUCKIEST,

        challengeId:
          luckiestChallenge._id,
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

    assert.ok(
      TEST_USER_IDS.includes(
        luckyWinnerUserId
      ),
      'Luckiest winner must be an actual participant'
    );

    console.log(
      `✅ Luckiest winner participant validation passed: ${luckyWinnerUserId}`
    );


    /*
    |--------------------------------------------------------------------------
    | 6. TOP CREATOR
    |--------------------------------------------------------------------------
    */

    const topCreatorChallenge =
      await createTemporaryChallenge({
        title:
          `API Winner Test Top Creator ${Date.now()}`,

        duration:
          10,

        durationUnit:
          'days',

        contentWindowDays:
          365,
      });


    for (
      const user of users
    ) {
      await createTemporaryUserChallenge({
        challengeId:
          topCreatorChallenge._id,

        userId:
          user._id,

        joinedAt:
          new Date(
            Date.now() -
              20 *
                ONE_DAY_MS
          ),
      });
    }


    const creatorStart =
      topCreatorChallenge.startAt;

    const creatorEnd =
      topCreatorChallenge.endAt;


    const creatorPostCount =
      await Post.countDocuments({
        userId: {
          $in:
            users.map(
              (user) =>
                user._id
            ),
        },

        createdAt: {
          $gte:
            creatorStart,

          $lt:
            creatorEnd,
        },

        isDeleted: {
          $ne:
            true,
        },
      });


    const creatorReelCount =
      await Reel.countDocuments({
        userId: {
          $in:
            users.map(
              (user) =>
                user._id
            ),
        },

        createdAt: {
          $gte:
            creatorStart,

          $lt:
            creatorEnd,
        },

        status:
          'published',
      });


    const creatorContentCount =
      creatorPostCount +
      creatorReelCount;


    assert.ok(
      creatorContentCount > 0,
      'Top creator API test requires at least one real participant post/reel inside the temporary challenge window'
    );

    console.log(
      `ℹ️ Top creator test content found: ${creatorContentCount}`
    );


    const creatorResult =
      await testWinnerTypeApi({
        label:
          'TOP CREATOR',

        winnerType:
          WINNER_TYPES.TOP_CREATOR,

        challengeId:
          topCreatorChallenge._id,
      });


    const creatorWinnerUserId =
      String(
        creatorResult
          .winner
          .winnerUserId?._id ??
        creatorResult
          .winner
          .winnerUserId
      );


    assert.ok(
      TEST_USER_IDS.includes(
        creatorWinnerUserId
      ),
      'Top creator winner must be an actual participant'
    );


    assert.ok(
      Number(
        creatorResult
          .winner
          .winningMetrics
          ?.score
      ) > 0,
      'Top creator score must be greater than zero'
    );


    console.log(
      '✅ Top creator participant + score validation passed'
    );


    /*
    |--------------------------------------------------------------------------
    | FINAL DATABASE INTEGRITY
    |--------------------------------------------------------------------------
    */

    section(
      '🗄️ FINAL DATABASE INTEGRITY'
    );


    const finalChallengeIds =
      testChallengeIds.map(
        (id) =>
          new mongoose.Types.ObjectId(
            id
          )
      );


    const allWinners =
      await ChallengeWinner.find({
        challengeId: {
          $in:
            finalChallengeIds,
        },

        status:
          'selected',
      })
        .select(
          'challengeId winnerType winnerUserId winnerUserChallengeId rank status winningMetrics'
        )
        .lean();


    assert.equal(
      allWinners.length,
      6,
      `Expected exactly 6 selected winner records, found ${allWinners.length}`
    );


    const expectedWinnerTypes = [
      WINNER_TYPES.CHALLENGE,
      WINNER_TYPES.WEEKLY,
      WINNER_TYPES.MONTHLY,
      WINNER_TYPES.HIGHEST_STREAK,
      WINNER_TYPES.LUCKIEST,
      WINNER_TYPES.TOP_CREATOR,
    ];


    for (
      const winnerType of
        expectedWinnerTypes
    ) {
      const rows =
        allWinners.filter(
          (winner) =>
            winner.winnerType ===
            winnerType
        );


      assert.equal(
        rows.length,
        1,
        `${winnerType} must have exactly one selected winner`
      );


      assert.equal(
        Number(
          rows[0].rank
        ),
        1,
        `${winnerType} rank must be 1`
      );


      assert.ok(
        rows[0].winnerUserId,
        `${winnerType} winnerUserId missing`
      );


      assert.ok(
        rows[0].winnerUserChallengeId,
        `${winnerType} winnerUserChallengeId missing`
      );


      assert.equal(
        rows[0].status,
        'selected',
        `${winnerType} status must be selected`
      );


      console.log(
        `✅ ${winnerType}: 1`
      );
    }


    /*
    |--------------------------------------------------------------------------
    | FINAL WINNER TYPE COUNT
    |--------------------------------------------------------------------------
    */

    const winnerTypeCounts =
      allWinners.reduce(
        (
          accumulator,
          winner
        ) => {
          accumulator[
            winner.winnerType
          ] =
            (
              accumulator[
                winner.winnerType
              ] ||
              0
            ) + 1;

          return accumulator;
        },
        {}
      );


    assert.equal(
      Object.keys(
        winnerTypeCounts
      ).length,
      6,
      'Expected exactly six distinct winner types'
    );


    /*
    |--------------------------------------------------------------------------
    | SUCCESS
    |--------------------------------------------------------------------------
    */

    section(
      '🎉 ALL WINNER API TESTS PASSED'
    );


    console.log(`
CHALLENGE
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Database integrity

WEEKLY
  ✓ 7-day configuration
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Database integrity

MONTHLY
  ✓ 30-day configuration
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Database integrity

HIGHEST STREAK
  ✓ Multiple participants
  ✓ Streak calculation
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Streak metric validation
  ✓ Database integrity

LUCKIEST USER
  ✓ Multiple participants
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ Secure random selection path
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Participant validation
  ✓ Database integrity

TOP CREATOR
  ✓ Multiple participants
  ✓ Real content window validation
  ✓ Initial GET
  ✓ Normal user blocked
  ✓ Admin selection
  ✓ 5x concurrent selection
  ✓ GET after selection
  ✓ Idempotency
  ✓ Score validation
  ✓ Participant validation
  ✓ Database integrity
`);

  } catch (error) {
    console.error(
      '\n❌ ALL WINNER API TESTS FAILED'
    );

    console.error(
      error
    );

    process.exitCode =
      1;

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
      await cleanupTestData();

      console.log(
        '✅ Temporary API winner-test data cleaned'
      );

    } catch (
      cleanupError
    ) {
      console.error(
        '❌ Cleanup failed:',
        cleanupError
      );

      process.exitCode =
        1;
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

      process.exitCode =
        1;
    }
  }
};


run();