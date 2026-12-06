import 'dotenv/config';
import mongoose from 'mongoose';
import jwt from 'jsonwebtoken';

import connectDB from '../config/db.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import ChallengeWinner from '../models/ChallengeWinner.js';

import app from '../app.js';

/*
|--------------------------------------------------------------------------
| CONFIG
|--------------------------------------------------------------------------
*/

const TEST_USER_ID =
  '6a917061fcca9b3265a41563';

const TEST_PREFIX =
  'API MASTER TEST - LEADERBOARD WINNER';

/*
|--------------------------------------------------------------------------
| HELPERS
|--------------------------------------------------------------------------
*/

const assert = (condition, message) => {
  if (!condition) {
    throw new Error(
      `ASSERTION FAILED: ${message}`
    );
  }
};

const logStep = (message) => {
  console.log(`\n✅ ${message}`);
};

/*
|--------------------------------------------------------------------------
| JWT HELPERS
|--------------------------------------------------------------------------
|
| We intentionally use two identities:
|
| 1. Test user token
|    - GET leaderboard
|    - GET my-rank
|    - GET winner
|
| 2. Admin token
|    - POST winner/select
|
| This matches the real API authorization model.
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

  assert(
    adminUser,
    'No active admin/moderator/super_admin user found for API test'
  );

  assert(
    process.env.JWT_SECRET,
    'JWT_SECRET environment variable is missing'
  );

  const token = jwt.sign(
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
    await User.findById(TEST_USER_ID)
      .select(
        '_id username role status'
      );

  assert(
    testUser,
    `Test user not found: ${TEST_USER_ID}`
  );

  assert(
    testUser.status === 'active',
    `Test user is not active: ${testUser.username}`
  );

  assert(
    process.env.JWT_SECRET,
    'JWT_SECRET environment variable is missing'
  );

  const token = jwt.sign(
    {
      id: testUser._id.toString(),
    },
    process.env.JWT_SECRET,
    {
      expiresIn: '10m',
    }
  );

  console.log(
    `✅ API test user token created: ${testUser.username}`
  );

  return token;
};

/*
|--------------------------------------------------------------------------
| MAIN TEST
|--------------------------------------------------------------------------
*/

const run = async () => {
  let server;

  let challenge = null;
  let userChallenge = null;

  try {
    /*
    |--------------------------------------------------------------------------
    | 1. DATABASE
    |--------------------------------------------------------------------------
    */

    await connectDB();

    assert(
      mongoose.connection.readyState === 1,
      'MongoDB connection is not active'
    );

    logStep(
      'MongoDB connected'
    );

    /*
    |--------------------------------------------------------------------------
    | 2. TEST USER
    |--------------------------------------------------------------------------
    */

    const user =
      await User.findById(TEST_USER_ID)
        .select('_id username');

    assert(
      user,
      `Test user not found: ${TEST_USER_ID}`
    );

    logStep(
      `Test user loaded: ${
        user.username || user._id
      }`
    );

    /*
    |--------------------------------------------------------------------------
    | 3. CLEAN PREVIOUS TEST DATA
    |--------------------------------------------------------------------------
    */

    const oldChallenges =
      await ChallengeTemplate.find({
        title: {
          $regex:
            `^${TEST_PREFIX}`,
        },
      }).select('_id');

    const oldChallengeIds =
      oldChallenges.map(
        (item) => item._id
      );

    if (oldChallengeIds.length) {
      const oldUserChallenges =
        await UserChallenge.find({
          challengeId: {
            $in: oldChallengeIds,
          },
        }).select('_id');

      const oldUserChallengeIds =
        oldUserChallenges.map(
          (item) => item._id
        );

      if (
        oldUserChallengeIds.length
      ) {
        await UserChallengeDailyProgress.deleteMany(
          {
            userChallengeId: {
              $in:
                oldUserChallengeIds,
            },
          }
        );

        await ChallengeWinner.deleteMany({
          challengeId: {
            $in:
              oldChallengeIds,
          },
        });

        await UserChallenge.deleteMany({
          _id: {
            $in:
              oldUserChallengeIds,
          },
        });
      }

      await ChallengeTemplate.deleteMany({
        _id: {
          $in:
            oldChallengeIds,
        },
      });
    }

    logStep(
      'Previous test data cleaned'
    );

    /*
    |--------------------------------------------------------------------------
    | 4. CREATE EXPIRED 7-DAY CHALLENGE
    |--------------------------------------------------------------------------
    */

    const endAt = new Date(
      Date.now() -
        60 *
        60 *
        1000
    );

    const startAt = new Date(
      endAt.getTime() -
        7 *
        24 *
        60 *
        60 *
        1000
    );

    challenge =
      await ChallengeTemplate.create({
        title:
          `${TEST_PREFIX} - 7 DAY`,

        category:
          'consistency',

        description:
          'Temporary API master test challenge',

        difficulty:
          'easy',

        type:
          'fixed',

        duration:
          7,

        durationUnit:
          'days',

        startAt,

        endAt,

        totalRoxReward:
          700,

        totalXpReward:
          350,

        status:
          'completed',
      });

    assert(
      challenge._id,
      'Challenge was not created'
    );

    logStep(
      `7-day challenge created: ${challenge._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | 5. CREATE USER CHALLENGE
    |--------------------------------------------------------------------------
    */

    userChallenge =
      await UserChallenge.create({
        userId:
          user._id,

        challengeId:
          challenge._id,

        status:
          'completed',

        joinedAt:
          startAt,

        completedAt:
          endAt,

        expiresAt:
          endAt,

        totalRoxEarned:
          700,

        totalXpEarned:
          350,

        completedTaskCount:
          14,

        totalTaskCount:
          14,

        rewardClaimed:
          true,

        rewardClaimedAt:
          endAt,
      });

    assert(
      userChallenge._id,
      'UserChallenge was not created'
    );

    logStep(
      `UserChallenge created: ${userChallenge._id}`
    );

    /*
    |--------------------------------------------------------------------------
    | 6. CREATE 7/7 DAILY PROGRESS
    |--------------------------------------------------------------------------
    */

    const progressRecords = [];

    for (
      let day = 1;
      day <= 7;
      day++
    ) {
      const date =
        new Date(
          startAt.getTime() +
            (day - 1) *
              24 *
              60 *
              60 *
              1000
        );

      progressRecords.push({
        userChallengeId:
          userChallenge._id,

        userId:
          user._id,

        challengeId:
          challenge._id,

        dayNumber:
          day,

        date,

        status:
          'completed',

        completedTaskCount:
          2,

        totalTaskCount:
          2,

        completedAt:
          date,
      });
    }

    await UserChallengeDailyProgress.insertMany(
      progressRecords
    );

    const progressCount =
      await UserChallengeDailyProgress.countDocuments(
        {
          userChallengeId:
            userChallenge._id,
        }
      );

    assert(
      progressCount === 7,
      `Expected 7 daily records, found ${progressCount}`
    );

    logStep(
      '7/7 daily progress records created'
    );

    /*
    |--------------------------------------------------------------------------
    | 7. START HTTP SERVER
    |--------------------------------------------------------------------------
    */

    server =
      app.listen(
        0,
        '127.0.0.1',
        () => {
          console.log(
            'Temporary API test server started'
          );
        }
      );

    await new Promise(
      (resolve) =>
        server.once(
          'listening',
          resolve
        )
    );

    const address =
      server.address();

    const port =
      typeof address === 'object' &&
      address
        ? address.port
        : null;

    assert(
      port,
      'Temporary API server failed to start'
    );

    const baseUrl =
      `http://127.0.0.1:${port}`;

    /*
    |--------------------------------------------------------------------------
    | AUTHENTICATION
    |--------------------------------------------------------------------------
    |
    | IMPORTANT:
    |
    | User-specific endpoints must use the
    | test user's identity.
    |
    | Admin-only endpoints must use admin identity.
    |--------------------------------------------------------------------------
    */

    const adminToken =
      await getAdminTestToken();

    const userToken =
      await getTestUserToken();

    const adminHeaders = {
      Authorization:
        `Bearer ${adminToken}`,

      'Content-Type':
        'application/json',
    };

    const userHeaders = {
      Authorization:
        `Bearer ${userToken}`,

      'Content-Type':
        'application/json',
    };

    /*
    |--------------------------------------------------------------------------
    | 8. GET LEADERBOARD
    |--------------------------------------------------------------------------
    */

    const leaderboardResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/leaderboard?limit=20`,
        {
          method:
            'GET',

          headers:
            userHeaders,
        }
      );

    const leaderboardBody =
      await leaderboardResponse.json();

    assert(
      leaderboardResponse.status === 200,
      `Leaderboard API returned ${leaderboardResponse.status}: ${
        JSON.stringify(
          leaderboardBody
        )
      }`
    );

    assert(
      leaderboardBody.success === true,
      'Leaderboard API success=false'
    );

    assert(
      leaderboardBody.data,
      'Leaderboard API data missing'
    );

    assert(
      Array.isArray(
        leaderboardBody.data.leaderboard
      ),
      'Leaderboard array missing'
    );

    assert(
      leaderboardBody.data
        .totalParticipants === 1,
      'Expected exactly 1 participant'
    );

    const leaderboardEntry =
      leaderboardBody
        .data
        .leaderboard[0];

    assert(
      leaderboardEntry,
      'Leaderboard entry missing'
    );

    assert(
      leaderboardEntry.rank === 1,
      `Expected rank 1, got ${leaderboardEntry.rank}`
    );

    assert(
      leaderboardEntry.completedDays === 7,
      `Expected completedDays 7, got ${leaderboardEntry.completedDays}`
    );

    assert(
      leaderboardEntry.missedDays === 0,
      `Expected missedDays 0, got ${leaderboardEntry.missedDays}`
    );

    assert(
      leaderboardEntry.pendingDays === 0,
      `Expected pendingDays 0, got ${leaderboardEntry.pendingDays}`
    );

    assert(
      leaderboardEntry.totalDays === 7,
      `Expected totalDays 7, got ${leaderboardEntry.totalDays}`
    );

    assert(
      leaderboardEntry.completionPercentage ===
        100,
      `Expected completion 100%, got ${leaderboardEntry.completionPercentage}`
    );

    logStep(
      'GET leaderboard API passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 9. GET MY RANK
    |--------------------------------------------------------------------------
    |
    | IMPORTANT:
    | Use USER token here.
    |
    | The controller derives userId from req.user.
    |--------------------------------------------------------------------------
    */

    const rankResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/leaderboard/my-rank`,
        {
          method:
            'GET',

          headers:
            userHeaders,
        }
      );

    const rankBody =
      await rankResponse.json();

    assert(
      rankResponse.status === 200,
      `My-rank API returned ${rankResponse.status}: ${
        JSON.stringify(
          rankBody
        )
      }`
    );

    assert(
      rankBody.success === true,
      'My-rank API success=false'
    );

    assert(
      rankBody.data,
      'My-rank data missing'
    );

    assert(
      rankBody.data.rank === 1,
      `Expected user rank 1, got ${rankBody.data.rank}`
    );

    assert(
      rankBody.data.totalParticipants ===
        1,
      'Expected totalParticipants=1'
    );

    assert(
      rankBody.data.completedDays === 7,
      'My-rank completedDays mismatch'
    );

    assert(
      rankBody.data.totalDays === 7,
      'My-rank totalDays mismatch'
    );

    assert(
      rankBody.data.completionPercentage ===
        100,
      'My-rank completion percentage mismatch'
    );

    logStep(
      'GET my-rank API passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 10. GET WINNER BEFORE SELECTION
    |--------------------------------------------------------------------------
    */

    const winnerBeforeResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/winner`,
        {
          method:
            'GET',

          headers:
            userHeaders,
        }
      );

    const winnerBeforeBody =
      await winnerBeforeResponse.json();

    assert(
      winnerBeforeResponse.status === 200,
      `Winner GET before selection returned ${winnerBeforeResponse.status}: ${
        JSON.stringify(
          winnerBeforeBody
        )
      }`
    );

    assert(
      winnerBeforeBody.success === true,
      'Winner GET before selection failed'
    );

    assert(
      winnerBeforeBody.data,
      'Winner response data missing'
    );

    assert(
      winnerBeforeBody.data.hasWinner ===
        false,
      'Winner should not exist before selection'
    );

    logStep(
      'GET winner before selection passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 11. SELECT OFFICIAL WINNER
    |--------------------------------------------------------------------------
    |
    | Admin-only endpoint.
    | Therefore use adminHeaders.
    |--------------------------------------------------------------------------
    */

    const selectResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/winner/select`,
        {
          method:
            'POST',

          headers:
            adminHeaders,

          body:
            JSON.stringify({}),
        }
      );

    const selectBody =
      await selectResponse.json();

    assert(
      selectResponse.status === 200,
      `Winner select API returned ${selectResponse.status}: ${
        JSON.stringify(
          selectBody
        )
      }`
    );

    assert(
      selectBody.success === true,
      'Winner select API success=false'
    );

    assert(
      selectBody.data,
      'Winner select response data missing'
    );

    assert(
      selectBody.data.hasWinner === true,
      'Winner should be selected'
    );

    assert(
      selectBody.data.winner,
      'Selected winner object missing'
    );

    assert(
      String(
        selectBody.data.winner.winnerUserId?._id ||
          selectBody.data.winner.winnerUserId
      ) === String(user._id),
      'Wrong winner user selected'
    );

    assert(
      selectBody.data.winner.winnerType ===
        'challenge',
      `Expected challenge winner type, got ${
        selectBody.data.winner.winnerType
      }`
    );

    assert(
      selectBody.data.winner.rank === 1,
      'Winner rank must be 1'
    );

    assert(
      selectBody.data.winner
        .winningMetrics
        ?.completedDays === 7,
      'Winner completedDays metric mismatch'
    );

    assert(
      selectBody.data.winner
        .winningMetrics
        ?.missedDays === 0,
      'Winner missedDays metric mismatch'
    );

    assert(
      selectBody.data.winner
        .winningMetrics
        ?.completionPercentage === 100,
      'Winner completion percentage mismatch'
    );

    logStep(
      'POST winner/select API passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 12. GET WINNER AFTER SELECTION
    |--------------------------------------------------------------------------
    */

    const winnerAfterResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/winner`,
        {
          method:
            'GET',

          headers:
            userHeaders,
        }
      );

    const winnerAfterBody =
      await winnerAfterResponse.json();

    assert(
      winnerAfterResponse.status === 200,
      `Winner GET after selection returned ${winnerAfterResponse.status}`
    );

    assert(
      winnerAfterBody.success === true,
      'Winner GET after selection failed'
    );

    assert(
      winnerAfterBody.data?.hasWinner ===
        true,
      'Winner should exist after selection'
    );

    assert(
      winnerAfterBody.data?.winner,
      'Winner object missing after selection'
    );

    assert(
      String(
        winnerAfterBody.data.winner._id
      ) ===
        String(
          selectBody.data.winner._id
        ),
      'Winner returned by GET differs from selected winner'
    );

    logStep(
      'GET winner after selection passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 13. REPEATED WINNER SELECTION
    |--------------------------------------------------------------------------
    |
    | Must remain idempotent.
    | Admin token required.
    |--------------------------------------------------------------------------
    */

    const secondSelectResponse =
      await fetch(
        `${baseUrl}/api/challenges/${challenge._id}/winner/select`,
        {
          method:
            'POST',

          headers:
            adminHeaders,

          body:
            JSON.stringify({}),
        }
      );

    const secondSelectBody =
      await secondSelectResponse.json();

    assert(
      secondSelectResponse.status === 200,
      `Repeated winner selection returned ${secondSelectResponse.status}`
    );

    assert(
      secondSelectBody.success === true,
      'Repeated winner selection failed'
    );

    assert(
      secondSelectBody.data?.alreadySelected ===
        true,
      'Repeated selection should return alreadySelected=true'
    );

    assert(
      String(
        secondSelectBody.data?.winner?._id
      ) ===
        String(
          selectBody.data?.winner?._id
        ),
      'Repeated selection returned a different winner'
    );

    logStep(
      'Winner idempotency API test passed'
    );

    /*
    |--------------------------------------------------------------------------
    | 14. DB INTEGRITY
    |--------------------------------------------------------------------------
    */

    const winnerCount =
      await ChallengeWinner.countDocuments({
        challengeId:
          challenge._id,

        winnerType:
          'challenge',

        status:
          'selected',
      });

    assert(
      winnerCount === 1,
      `Expected exactly 1 winner in DB, found ${winnerCount}`
    );

    const dbWinner =
      await ChallengeWinner.findOne({
        challengeId:
          challenge._id,

        winnerType:
          'challenge',

        status:
          'selected',
      }).lean();

    assert(
      dbWinner,
      'Winner missing from database'
    );

    assert(
      String(
        dbWinner.winnerUserId
      ) ===
        String(user._id),
      'DB winner user mismatch'
    );

    assert(
      String(
        dbWinner.winnerUserChallengeId
      ) ===
        String(userChallenge._id),
      'DB winner UserChallenge mismatch'
    );

    assert(
      dbWinner.rank === 1,
      'DB winner rank mismatch'
    );

    logStep(
      'Winner DB integrity passed'
    );

    /*
    |--------------------------------------------------------------------------
    | FINAL
    |--------------------------------------------------------------------------
    */

    console.log(
      '\n========================================'
    );

    console.log(
      '🎉 LEADERBOARD + WINNER API MASTER TEST PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(`
Challenge:
${challenge._id}

UserChallenge:
${userChallenge._id}

Leaderboard:
Rank           = 1
Completed days = 7
Missed days    = 0
Pending days   = 0
Completion     = 100%

Winner:
Type           = challenge
Rank           = 1
DB winners     = 1
Idempotency    = PASS
`);
  } catch (error) {
    console.error(
      '\n❌ LEADERBOARD + WINNER API MASTER TEST FAILED'
    );

    console.error(error);

    process.exitCode = 1;
  } finally {
    /*
    |--------------------------------------------------------------------------
    | CLEANUP
    |--------------------------------------------------------------------------
    */

    try {
      if (server) {
        await new Promise(
          (resolve) => {
            server.close(resolve);
          }
        );
      }
    } catch (error) {
      console.error(
        'Server cleanup error:',
        error
      );
    }

    try {
      if (challenge?._id) {
        await ChallengeWinner.deleteMany({
          challengeId:
            challenge._id,
        });

        if (userChallenge?._id) {
          await UserChallengeDailyProgress.deleteMany(
            {
              userChallengeId:
                userChallenge._id,
            }
          );

          await UserChallenge.deleteMany({
            _id:
              userChallenge._id,
          });
        }

        await ChallengeTemplate.deleteOne({
          _id:
            challenge._id,
        });
      }
    } catch (error) {
      console.error(
        'Test DB cleanup error:',
        error
      );
    }

    try {
      await mongoose.connection.close();
    } catch (error) {
      console.error(
        'MongoDB close error:',
        error
      );
    }
  }
};

run();