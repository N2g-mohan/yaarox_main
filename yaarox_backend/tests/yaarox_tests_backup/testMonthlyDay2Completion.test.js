import mongoose from 'mongoose';
import dotenv from 'dotenv';

import UserChallenge from '../models/UserChallenge.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

import {
  completeCurrentMonthlyDay,
  calculateMonthlyWindow,
} from '../services/monthlyChallengeDailyProgressService.js';

dotenv.config();

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

const run = async () => {
  try {
    console.log(
      '🔌 Connecting to MongoDB...'
    );

    await mongoose.connect(
      process.env.MONGODB_URI

    );

    console.log(
      '✅ MongoDB connected'
    );

    /*
    |--------------------------------------------------------------------------
    | Load challenge participation
    |--------------------------------------------------------------------------
    */

    const userChallenge =
      await UserChallenge.findOne({
        userId: USER_ID,
        challengeId: CHALLENGE_ID,
      });

    if (!userChallenge) {
      throw new Error(
        'User has not joined this challenge'
      );
    }

    const challenge =
      await ChallengeTemplate.findById(
        CHALLENGE_ID
      );

    if (!challenge) {
      throw new Error(
        'Challenge not found'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Calculate challenge window
    |--------------------------------------------------------------------------
    */

    const {
      startAt,
      endAt,
      totalDays,
    } =
      calculateMonthlyWindow({
        challenge,
        userChallenge,
      });

    /*
    |--------------------------------------------------------------------------
    | Simulate Day 2
    |--------------------------------------------------------------------------
    */

    const simulatedNow =
      new Date(
        startAt.getTime() +
          24 * 60 * 60 * 1000 +
          60 * 1000
      );

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 DAY 2 COMPLETION ISOLATION TEST'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\nChallenge ID:',
      CHALLENGE_ID
    );

    console.log(
      '\nUserChallenge ID:',
      userChallenge._id.toString()
    );

    console.log(
      '\nSimulated Now:',
      simulatedNow.toISOString()
    );

    /*
    |--------------------------------------------------------------------------
    | Check Day 1 before test
    |--------------------------------------------------------------------------
    */

    const beforeDay1 =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          userChallenge._id,

        dayNumber: 1,
      }).lean();

    const beforeDay2 =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          userChallenge._id,

        dayNumber: 2,
      }).lean();

    if (!beforeDay1) {
      throw new Error(
        'Day 1 progress not found'
      );
    }

    if (!beforeDay2) {
      throw new Error(
        'Day 2 progress not found'
      );
    }

    console.log(
      '\nBefore completion attempt:'
    );

    console.table([
      {
        dayNumber:
          beforeDay1.dayNumber,

        status:
          beforeDay1.status,

        completedTaskCount:
          beforeDay1.completedTaskCount,

        totalTaskCount:
          beforeDay1.totalTaskCount,
      },

      {
        dayNumber:
          beforeDay2.dayNumber,

        status:
          beforeDay2.status,

        completedTaskCount:
          beforeDay2.completedTaskCount,

        totalTaskCount:
          beforeDay2.totalTaskCount,
      },
    ]);

    /*
    |--------------------------------------------------------------------------
    | Execute service with simulated Day 2
    |--------------------------------------------------------------------------
    */

    let result;

    try {
      result =
        await completeCurrentMonthlyDay({
          userId: USER_ID,

          challengeId:
            CHALLENGE_ID,

          now:
            simulatedNow,
        });
    } catch (error) {
      /*
      |----------------------------------------------------------------------
      | A failure is acceptable here ONLY if it is the expected
      | incomplete-task condition.
      |----------------------------------------------------------------------
      */

      if (
        error.message !==
        'Complete all required tasks before completing the current day'
      ) {
        throw error;
      }

      result = {
        completed: false,

        expectedIncomplete:
          true,

        message:
          error.message,
      };
    }

    /*
    |--------------------------------------------------------------------------
    | Reload progress
    |--------------------------------------------------------------------------
    */

    const afterDay1 =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          userChallenge._id,

        dayNumber: 1,
      }).lean();

    const afterDay2 =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          userChallenge._id,

        dayNumber: 2,
      }).lean();

    /*
    |--------------------------------------------------------------------------
    | Print result
    |--------------------------------------------------------------------------
    */

    console.log(
      '\nService Result:'
    );

    console.log(result);

    console.log(
      '\nAfter completion attempt:'
    );

    console.table([
      {
        dayNumber:
          afterDay1.dayNumber,

        status:
          afterDay1.status,

        completedTaskCount:
          afterDay1.completedTaskCount,

        totalTaskCount:
          afterDay1.totalTaskCount,
      },

      {
        dayNumber:
          afterDay2.dayNumber,

        status:
          afterDay2.status,

        completedTaskCount:
          afterDay2.completedTaskCount,

        totalTaskCount:
          afterDay2.totalTaskCount,
      },
    ]);

    /*
    |--------------------------------------------------------------------------
    | Assertions
    |--------------------------------------------------------------------------
    */

    if (
      afterDay1.status !==
      'completed'
    ) {
      throw new Error(
        `Day 1 changed unexpectedly: ${afterDay1.status}`
      );
    }

    if (
      afterDay1.completedTaskCount !==
      2
    ) {
      throw new Error(
        `Day 1 task count changed unexpectedly: ${afterDay1.completedTaskCount}`
      );
    }

    if (
      afterDay2.status ===
      'completed'
    ) {
      throw new Error(
        '❌ Day 2 was incorrectly completed using Day 1 tasks'
      );
    }

    if (
      afterDay2.completedTaskCount !==
      0
    ) {
      throw new Error(
        `❌ Day 2 incorrectly inherited completed tasks: ${afterDay2.completedTaskCount}`
      );
    }

    if (
      afterDay2.totalTaskCount !==
      2
    ) {
      throw new Error(
        `Unexpected Day 2 total task count: ${afterDay2.totalTaskCount}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Success
    |--------------------------------------------------------------------------
    */

    console.log(
      '\n========================================'
    );

    console.log(
      '🎯 DAY 2 TASK ISOLATION PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\nDay 1 remains:',
      'completed 2/2'
    );

    console.log(
      'Day 2 remains:',
      `${afterDay2.status} ${afterDay2.completedTaskCount}/${afterDay2.totalTaskCount}`
    );

    console.log(
      '\n✅ Day 1 tasks were NOT counted for Day 2'
    );

    console.log(
      '✅ Day 2 was NOT completed prematurely'
    );

  } catch (error) {
    console.error(
      '\n❌ Test failed:',
      error
    );

    process.exitCode = 1;

  } finally {
    await mongoose.disconnect();

    console.log(
      '\n🔌 MongoDB disconnected'
    );
  }
};

run();