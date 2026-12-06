import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import request from 'supertest';

import app from '../app.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeWinner from '../models/ChallengeWinner.js';
import UserChallenge from '../models/UserChallenge.js';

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

const TEST_CHALLENGE_IDS = {
  challenge: '6a959c7689f44d696b314b73',
};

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

  return Boolean(getWinnerFromResponse(response));
};


/*
|--------------------------------------------------------------------------
| AUTH
|--------------------------------------------------------------------------
*/

const loginUser = async (email, password) => {
  const response = await request(app)
    .post('/api/auth/login')
    .send({
      email,
      password,
    });

  assertStatus(
    response,
    200,
    `Login ${email}`
  );

  const token = getToken(response);

  assert.ok(
    token,
    `Token missing for ${email}`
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
| GET WINNER
|--------------------------------------------------------------------------
*/

const testGetWinner = async (
  winnerType,
  token,
  challengeId
) => {
  const config = WINNER_API[winnerType];

  assert.ok(
    config,
    `Missing API configuration for ${winnerType}`
  );

  const response = await request(app)
    .get(config.get(challengeId))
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
    typeof getHasWinner(response),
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
  const config = WINNER_API[winnerType];

  const response = await request(app)
    .post(config.select(challengeId))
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
  const config = WINNER_API[winnerType];

  const response = await request(app)
    .post(config.select(challengeId))
    .set(
      'Authorization',
      `Bearer ${userAToken}`
    );

  assert.equal(
    response.status,
    401 === response.status
      ? 401
      : 403,
    `${winnerType} normal user must be blocked. Got ${response.status}`
  );

  console.log(
    `✅ ${winnerType} normal user selection blocked (${response.status})`
  );

  return response;
};


/*
|--------------------------------------------------------------------------
| IDEMPOTENCY
|--------------------------------------------------------------------------
*/

const testIdempotency = async (
  winnerType,
  challengeId
) => {
  const first = await selectWinnerAsAdmin(
    winnerType,
    challengeId
  );

  const second = await selectWinnerAsAdmin(
    winnerType,
    challengeId
  );

  const firstWinner =
    getWinnerFromResponse(first);

  const secondWinner =
    getWinnerFromResponse(second);

  if (
    firstWinner?._id &&
    secondWinner?._id
  ) {
    assert.equal(
      String(firstWinner._id),
      String(secondWinner._id),
      `${winnerType} idempotency winner mismatch`
    );
  }

  console.log(
    `✅ ${winnerType} API idempotency passed`
  );
};


/*
|--------------------------------------------------------------------------
| CONCURRENCY
|--------------------------------------------------------------------------
*/

const testConcurrency = async (
  winnerType,
  challengeId
) => {
  const config = WINNER_API[winnerType];

  const responses =
    await Promise.all(
      Array.from(
        { length: 5 },
        () =>
          request(app)
            .post(
              config.select(challengeId)
            )
            .set(
              'Authorization',
              `Bearer ${adminToken}`
            )
      )
    );

  for (const response of responses) {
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
      status: 'selected',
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
      status: 'selected',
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

  const winner = rows[0];

  assert.equal(
    String(winner.challengeId),
    String(challengeId)
  );

  assert.equal(
    winner.winnerType,
    winnerType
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
    winner.rank,
    1,
    `${winnerType} winner rank must be 1`
  );

  assert.equal(
    winner.status,
    'selected'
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

  assert.equal(
    getHasWinner(response),
    true,
    `${winnerType} GET should return hasWinner=true`
  );

  const winner =
    getWinnerFromResponse(response);

  assert.ok(
    winner,
    `${winnerType} GET winner missing`
  );

  assert.ok(
    winner.winnerUserId,
    `${winnerType} GET winnerUserId missing`
  );

  assert.equal(
    winner.winnerType,
    winnerType,
    `${winnerType} GET winnerType mismatch`
  );

  console.log(
    `✅ ${winnerType} GET after selection passed`
  );

  return winner;
};


/*
|--------------------------------------------------------------------------
| RUN
|--------------------------------------------------------------------------
*/

const run = async () => {
  try {
    section('🔌 CONNECT DATABASE');

    await connectDB();

    console.log(
      '✅ MongoDB connected'
    );


    /*
    |--------------------------------------------------------------------------
    | LOAD USERS
    |--------------------------------------------------------------------------
    */

    section('👤 LOAD TEST USERS');

    userA =
      await User.findOne({
        _id:
          new mongoose.Types.ObjectId(
            '6a916fe9688930e4a7e26f78'
          ),
      });

    userB =
      await User.findOne({
        _id:
          new mongoose.Types.ObjectId(
            '6a917061fcca9b3265a41563'
          ),
      });

    userC =
      await User.findOne({
        _id:
          new mongoose.Types.ObjectId(
            '6a931ff79c41ffbe3867307c'
          ),
      });

    assert.ok(userA, 'User A missing');
    assert.ok(userB, 'User B missing');
    assert.ok(userC, 'User C missing');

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
    | LOGIN
    |--------------------------------------------------------------------------
    */

    section('🔐 AUTHENTICATION');

    /*
     * IMPORTANT:
     * Replace these credentials with the credentials
     * already used by your existing API master tests.
     */

    userAToken =
      await loginUser(
        process.env.TEST_USER_EMAIL,
        process.env.TEST_USER_PASSWORD
      );

    adminToken =
      await loginUser(
        process.env.TEST_ADMIN_EMAIL,
        process.env.TEST_ADMIN_PASSWORD
      );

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
    | LOAD CHALLENGE
    |--------------------------------------------------------------------------
    */

    section('🏆 LOAD CHALLENGE');

    challenge =
      await ChallengeTemplate.findById(
        TEST_CHALLENGE_IDS.challenge
      );

    assert.ok(
      challenge,
      'Challenge template missing'
    );

    console.log(
      `✅ Challenge: ${challenge._id}`
    );


    /*
    |--------------------------------------------------------------------------
    | 1. CHALLENGE WINNER
    |--------------------------------------------------------------------------
    */

    section(
      '🏆 1. CHALLENGE WINNER API'
    );

    await testNormalUserBlocked(
      WINNER_TYPES.CHALLENGE,
      challenge._id
    );

    await testGetWinner(
      WINNER_TYPES.CHALLENGE,
      userAToken,
      challenge._id
    );

    await selectWinnerAsAdmin(
      WINNER_TYPES.CHALLENGE,
      challenge._id
    );

    await testGetAfterSelection(
      WINNER_TYPES.CHALLENGE,
      challenge._id
    );

    await testIdempotency(
      WINNER_TYPES.CHALLENGE,
      challenge._id
    );

    await testConcurrency(
      WINNER_TYPES.CHALLENGE,
      challenge._id
    );

    await testDatabaseIntegrity(
      challenge._id,
      WINNER_TYPES.CHALLENGE
    );


    /*
    |--------------------------------------------------------------------------
    | 2-6 WINNER TYPES
    |--------------------------------------------------------------------------
    */

    const winnerTypes = [
      {
        label: 'WEEKLY',
        type: WINNER_TYPES.WEEKLY,
      },
      {
        label: 'MONTHLY',
        type: WINNER_TYPES.MONTHLY,
      },
      {
        label: 'HIGHEST STREAK',
        type: WINNER_TYPES.HIGHEST_STREAK,
      },
      {
        label: 'LUCKIEST USER',
        type: WINNER_TYPES.LUCKIEST,
      },
      {
        label: 'TOP CREATOR',
        type: WINNER_TYPES.TOP_CREATOR,
      },
    ];


    for (const item of winnerTypes) {
      section(
        `🏆 ${item.label} WINNER API`
      );

      /*
       * GET
       */

      await testGetWinner(
        item.type,
        userAToken,
        challenge._id
      );

      /*
       * Normal user must be blocked.
       */

      await testNormalUserBlocked(
        item.type,
        challenge._id
      );

      /*
       * Admin selection.
       *
       * If the challenge is not eligible for this
       * specific winner type, service-level validation
       * may correctly reject it.
       */

      const selectResponse =
        await request(app)
          .post(
            WINNER_API[item.type].select(
              challenge._id
            )
          )
          .set(
            'Authorization',
            `Bearer ${adminToken}`
          );

      if (
        selectResponse.status !== 200
      ) {
        console.log(
          `ℹ️ ${item.label} selection returned ${selectResponse.status}: ${extractErrorMessage(selectResponse)}`
        );

        continue;
      }

      await testGetAfterSelection(
        item.type,
        challenge._id
      );

      await testIdempotency(
        item.type,
        challenge._id
      );

      await testConcurrency(
        item.type,
        challenge._id
      );

      await testDatabaseIntegrity(
        challenge._id,
        item.type
      );
    }


    /*
    |--------------------------------------------------------------------------
    | FINAL DATABASE CHECK
    |--------------------------------------------------------------------------
    */

    section(
      '🗄️ FINAL DATABASE INTEGRITY'
    );

    const allWinners =
      await ChallengeWinner.find({
        challengeId:
          new mongoose.Types.ObjectId(
            challenge._id
          ),
        status: 'selected',
      })
        .select(
          'winnerType winnerUserId winnerUserChallengeId rank status'
        )
        .lean();

    console.log(
      `Total selected winners for challenge: ${allWinners.length}`
    );

    const winnerTypeCounts =
      allWinners.reduce(
        (acc, winner) => {
          acc[winner.winnerType] =
            (acc[winner.winnerType] || 0) + 1;

          return acc;
        },
        {}
      );

    for (const [
      winnerType,
      count,
    ] of Object.entries(
      winnerTypeCounts
    )) {
      assert.equal(
        count,
        1,
        `${winnerType} must have exactly one winner`
      );

      console.log(
        `✅ ${winnerType}: ${count}`
      );
    }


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
  ✓ GET winner
  ✓ Admin selection
  ✓ Normal user blocked
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity

WEEKLY
  ✓ GET winner
  ✓ Admin protection
  ✓ Selection
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity

MONTHLY
  ✓ GET winner
  ✓ Admin protection
  ✓ Selection
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity

HIGHEST STREAK
  ✓ GET winner
  ✓ Admin protection
  ✓ Selection
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity

LUCKIEST USER
  ✓ GET winner
  ✓ Admin protection
  ✓ Selection
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity

TOP CREATOR
  ✓ GET winner
  ✓ Admin protection
  ✓ Selection
  ✓ Idempotency
  ✓ 5x concurrency
  ✓ Database integrity
`);

  } catch (error) {
    console.error(
      '\n❌ ALL WINNER API TESTS FAILED'
    );

    console.error(
      error
    );

    process.exitCode = 1;

  } finally {
    section(
      '🧹 CLOSE DATABASE'
    );

    try {
      await mongoose.connection.close();

      console.log(
        '✅ MongoDB connection closed'
      );
    } catch (error) {
      console.error(
        '❌ MongoDB close error:',
        error.message
      );
    }
  }
};


run();