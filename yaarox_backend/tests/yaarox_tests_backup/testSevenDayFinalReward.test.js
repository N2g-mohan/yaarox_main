import mongoose from 'mongoose';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import RoxTransaction from '../models/RoxTransaction.js';

const MONGODB_URI =
  process.env.MONGODB_URI ||
  'mongodb://127.0.0.1:27017/yaarox?replicaSet=rs0';

/*
|--------------------------------------------------------------------------
| EXISTING VALID TEST USER
|--------------------------------------------------------------------------
*/

const USER_ID =
  '6a931ff79c41ffbe3867307c';

/*
|--------------------------------------------------------------------------
| Test IDs
|--------------------------------------------------------------------------
*/

let testChallengeId = null;
let testUserChallengeId = null;

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const getStartOfDayUTC = (date) => {
  const value = new Date(date);

  value.setUTCHours(
    0,
    0,
    0,
    0
  );

  return value;
};

/*
|--------------------------------------------------------------------------
| Main Test
|--------------------------------------------------------------------------
*/

const testSevenDayFinalReward =
  async () => {
    try {
      /*
      |--------------------------------------------------------------------------
      | MongoDB
      |--------------------------------------------------------------------------
      */

      await mongoose.connect(
        MONGODB_URI
      );

      console.log(
        '✅ MongoDB connected'
      );

      /*
      |--------------------------------------------------------------------------
      | Load existing valid user
      |--------------------------------------------------------------------------
      */

      const user =
        await User.findById(
          USER_ID
        );

      if (!user) {
        throw new Error(
          'Test user not found'
        );
      }

      console.log(
        '✅ Test user found:',
        USER_ID
      );

      /*
      |--------------------------------------------------------------------------
      | Capture original balance
      |--------------------------------------------------------------------------
      */

      const originalRox =
        Number(
          user.roxBalance
        ) || 0;

      const originalXp =
        Number(
          user.xp
        ) || 0;

      /*
      |--------------------------------------------------------------------------
      | Create temporary challenge
      |--------------------------------------------------------------------------
      */

      const challenge =
        await ChallengeTemplate.create({
          title:
            `7-Day Reward Test ${Date.now()}`,

          category:
            'daily',

          description:
            'Temporary challenge for final reward testing.',

          difficulty:
            'medium',

          type:
            'fixed',

          status:
            'published',

          duration:
            7,

          durationUnit:
            'days',

          startAt:
            null,

          endAt:
            null,

          totalRoxReward:
            700,

          totalXpReward:
            350,

          dailySteps:
            [],

          image:
            '',

          isFeatured:
            false,

          createdBy:
            null,
        });

      testChallengeId =
        challenge._id;

      console.log(
        '✅ Temporary challenge created:',
        testChallengeId.toString()
      );

      /*
      |--------------------------------------------------------------------------
      | Create temporary UserChallenge
      |--------------------------------------------------------------------------
      */

      const joinedAt =
        new Date();

      const expiresAt =
        new Date(
          joinedAt.getTime() +
            7 *
              24 *
              60 *
              60 *
              1000
        );

      const userChallenge =
        await UserChallenge.create({
          userId:
            USER_ID,

          challengeId:
            testChallengeId,

          status:
            'in_progress',

          joinedAt,

          expiresAt,

          totalRoxEarned:
            0,

          totalXpEarned:
            0,

          completedTaskCount:
            0,

          totalTaskCount:
            2,

          rewardClaimed:
            false,

          rewardClaimedAt:
            null,
        });

      testUserChallengeId =
        userChallenge._id;

      console.log(
        '✅ Temporary UserChallenge created:',
        testUserChallengeId.toString()
      );

      /*
      |--------------------------------------------------------------------------
      | Create seven completed days
      |--------------------------------------------------------------------------
      */

      const startDate =
        getStartOfDayUTC(
          joinedAt
        );

      const dailyRecords = [];

      for (
        let dayNumber = 1;
        dayNumber <= 7;
        dayNumber++
      ) {
        const date =
          new Date(
            startDate
          );

        date.setUTCDate(
          date.getUTCDate() +
            dayNumber -
            1
        );

        dailyRecords.push({
          userChallengeId:
            testUserChallengeId,

          userId:
            USER_ID,

          challengeId:
            testChallengeId,

          dayNumber,

          date,

          status:
            'completed',

          completedTaskCount:
            2,

          totalTaskCount:
            2,

          completedAt:
            new Date(),
        });
      }

      await UserChallengeDailyProgress.insertMany(
        dailyRecords
      );

      console.log(
        '✅ Seven completed days created'
      );

      /*
      |--------------------------------------------------------------------------
      | Import finalization service
      |--------------------------------------------------------------------------
      */

      const {
        finalizeSevenDayChallenge,
      } = await import(
        '../services/sevenDayCompletionService.js'
      );

      /*
      |--------------------------------------------------------------------------
      | FIRST FINALIZE
      |--------------------------------------------------------------------------
      */

      console.log(
        '\n================================'
      );

      console.log(
        '🚀 FIRST FINALIZE'
      );

      console.log(
        '================================'
      );

      const firstResult =
        await finalizeSevenDayChallenge(
          USER_ID,
          testChallengeId.toString()
        );

      console.log(
        'Eligible:',
        firstResult
          .eligibleForCompletion
      );

      console.log(
        'Reward issued:',
        firstResult
          .rewardIssued
      );

      console.log(
        'ROX reward:',
        firstResult.reward
          ?.roxReward
      );

      console.log(
        'XP reward:',
        firstResult.reward
          ?.xpReward
      );

      /*
      |--------------------------------------------------------------------------
      | Validate first finalize
      |--------------------------------------------------------------------------
      */

      if (
        firstResult
          .eligibleForCompletion !==
        true
      ) {
        throw new Error(
          '❌ Challenge was not eligible for completion'
        );
      }

      if (
        firstResult
          .rewardIssued !== true
      ) {
        throw new Error(
          '❌ Reward was not issued'
        );
      }

      if (
        Number(
          firstResult.reward
            ?.roxReward
        ) !== 700
      ) {
        throw new Error(
          '❌ ROX reward should be 700'
        );
      }

      if (
        Number(
          firstResult.reward
            ?.xpReward
        ) !== 350
      ) {
        throw new Error(
          '❌ XP reward should be 350'
        );
      }

      console.log(
        '✅ First finalize passed'
      );

      /*
      |--------------------------------------------------------------------------
      | Verify user balance
      |--------------------------------------------------------------------------
      */

      const afterFirstUser =
        await User.findById(
          USER_ID
        )
          .select(
            'roxBalance xp'
          )
          .lean();

      const expectedRox =
        originalRox + 700;

      const expectedXp =
        originalXp + 350;

      console.log(
        '\n💰 Balance Verification'
      );

      console.log(
        'Original ROX:',
        originalRox
      );

      console.log(
        'Current ROX:',
        afterFirstUser.roxBalance
      );

      console.log(
        'Expected ROX:',
        expectedRox
      );

      console.log(
        'Original XP:',
        originalXp
      );

      console.log(
        'Current XP:',
        afterFirstUser.xp
      );

      console.log(
        'Expected XP:',
        expectedXp
      );

      if (
        Number(
          afterFirstUser.roxBalance
        ) !== expectedRox
      ) {
        throw new Error(
          '❌ ROX balance verification failed'
        );
      }

      if (
        Number(
          afterFirstUser.xp
        ) !== expectedXp
      ) {
        throw new Error(
          '❌ XP balance verification failed'
        );
      }

      console.log(
        '✅ User balance updated correctly'
      );

      /*
      |--------------------------------------------------------------------------
      | Verify UserChallenge
      |--------------------------------------------------------------------------
      */

      const completedChallenge =
        await UserChallenge.findById(
          testUserChallengeId
        ).lean();

      if (
        completedChallenge.status !==
        'completed'
      ) {
        throw new Error(
          '❌ UserChallenge is not completed'
        );
      }

      if (
        completedChallenge
          .rewardClaimed !== true
      ) {
        throw new Error(
          '❌ rewardClaimed is not true'
        );
      }

      if (
        completedChallenge
          .rewardClaimedAt === null
      ) {
        throw new Error(
          '❌ rewardClaimedAt is missing'
        );
      }

      console.log(
        '✅ UserChallenge completed'
      );

      console.log(
        '✅ rewardClaimed = true'
      );

      /*
      |--------------------------------------------------------------------------
      | Verify ROX transaction
      |--------------------------------------------------------------------------
      */

      const firstTransactions =
        await RoxTransaction.find({
          userId:
            USER_ID,

          sourceId:
            testUserChallengeId,

          sourceType:
            'UserChallenge',

          type:
            'challenge_reward',
        }).lean();

      if (
        firstTransactions.length !==
        1
      ) {
        throw new Error(
          `❌ Expected 1 challenge reward transaction, found ${firstTransactions.length}`
        );
      }

      const transaction =
        firstTransactions[0];

      if (
        Number(
          transaction.amount
        ) !== 700
      ) {
        throw new Error(
          '❌ Ledger amount should be 700'
        );
      }

      console.log(
        '✅ One challenge reward ledger entry created'
      );

      /*
      |--------------------------------------------------------------------------
      | SECOND FINALIZE
      |--------------------------------------------------------------------------
      */

      console.log(
        '\n================================'
      );

      console.log(
        '🔁 SECOND FINALIZE'
      );

      console.log(
        '================================'
      );

      const secondResult =
        await finalizeSevenDayChallenge(
          USER_ID,
          testChallengeId.toString()
        );

      console.log(
        'Already completed:',
        secondResult
          .alreadyCompleted
      );

      console.log(
        'Already rewarded:',
        secondResult
          .alreadyRewarded
      );

      console.log(
        'Reward issued:',
        secondResult
          .rewardIssued
      );

      console.log(
        'ROX reward:',
        secondResult.reward
          ?.roxReward
      );

      console.log(
        'XP reward:',
        secondResult.reward
          ?.xpReward
      );

      /*
      |--------------------------------------------------------------------------
      | Verify idempotency
      |--------------------------------------------------------------------------
      */

      if (
        secondResult
          .alreadyRewarded !==
        true
      ) {
        throw new Error(
          '❌ Second finalize was not detected as already rewarded'
        );
      }

      if (
        secondResult
          .rewardIssued !==
        false
      ) {
        throw new Error(
          '❌ Duplicate reward was issued'
        );
      }

      if (
        Number(
          secondResult.reward
            ?.roxReward
        ) !== 0
      ) {
        throw new Error(
          '❌ Duplicate ROX reward detected'
        );
      }

      if (
        Number(
          secondResult.reward
            ?.xpReward
        ) !== 0
      ) {
        throw new Error(
          '❌ Duplicate XP reward detected'
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Verify balance unchanged
      |--------------------------------------------------------------------------
      */

      const afterSecondUser =
        await User.findById(
          USER_ID
        )
          .select(
            'roxBalance xp'
          )
          .lean();

      if (
        Number(
          afterSecondUser.roxBalance
        ) !== expectedRox
      ) {
        throw new Error(
          '❌ ROX balance changed during duplicate finalize'
        );
      }

      if (
        Number(
          afterSecondUser.xp
        ) !== expectedXp
      ) {
        throw new Error(
          '❌ XP balance changed during duplicate finalize'
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Verify only one ledger entry
      |--------------------------------------------------------------------------
      */

      const finalTransactions =
        await RoxTransaction.find({
          userId:
            USER_ID,

          sourceId:
            testUserChallengeId,

          sourceType:
            'UserChallenge',

          type:
            'challenge_reward',
        }).lean();

      if (
        finalTransactions.length !==
        1
      ) {
        throw new Error(
          `❌ Duplicate ledger entry detected. Count: ${finalTransactions.length}`
        );
      }

      console.log(
        '✅ Duplicate reward prevented'
      );

      console.log(
        '✅ Duplicate XP prevented'
      );

      console.log(
        '✅ Duplicate ledger entry prevented'
      );

      /*
      |--------------------------------------------------------------------------
      | SUCCESS
      |--------------------------------------------------------------------------
      */

      console.log(
        '\n================================'
      );

      console.log(
        '🎉 7-DAY FINAL REWARD TEST PASSED'
      );

      console.log(
        '================================'
      );

      console.log(
        `ROX: ${originalRox} → ${afterSecondUser.roxBalance}`
      );

      console.log(
        `XP: ${originalXp} → ${afterSecondUser.xp}`
      );

      console.log(
        'Reward: 700 ROX / 350 XP'
      );

      console.log(
        'Ledger entries: 1'
      );

      console.log(
        'Duplicate finalize: BLOCKED'
      );

      console.log(
        '================================'
      );
    } catch (error) {
      console.error(
        '\n❌ 7-Day final reward test failed:'
      );

      console.error(
        error
      );
    } finally {
      /*
      |--------------------------------------------------------------------------
      | Cleanup
      |--------------------------------------------------------------------------
      */

      try {
        if (
          testUserChallengeId
        ) {
          await RoxTransaction.deleteMany(
            {
              sourceId:
                testUserChallengeId,

              sourceType:
                'UserChallenge',
            }
          );

          await UserChallengeDailyProgress.deleteMany(
            {
              userChallengeId:
                testUserChallengeId,
            }
          );

          await UserChallenge.deleteOne(
            {
              _id:
                testUserChallengeId,
            }
          );

          console.log(
            '🧹 Temporary UserChallenge data cleaned'
          );
        }

        if (
          testChallengeId
        ) {
          await ChallengeTemplate.deleteOne(
            {
              _id:
                testChallengeId,
            }
          );

          console.log(
            '🧹 Temporary ChallengeTemplate cleaned'
          );
        }
      } catch (cleanupError) {
        console.error(
          '⚠️ Cleanup failed:',
          cleanupError
        );
      }

      await mongoose.disconnect();

      console.log(
        '🔌 MongoDB disconnected'
      );
    }
  };

testSevenDayFinalReward();