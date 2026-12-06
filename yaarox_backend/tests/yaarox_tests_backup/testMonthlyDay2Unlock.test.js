import mongoose from 'mongoose';
import dotenv from 'dotenv';

import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';

import {
  syncMonthlyDailyProgress,
} from '../services/monthlyChallengeDailyProgressService.js';

dotenv.config();

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

const SIMULATED_NOW =
  new Date('2026-09-01T15:24:34.672Z');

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

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 MONTHLY DAY 2 UNLOCK TEST'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\nSimulated Now:',
      SIMULATED_NOW.toISOString()
    );

    /*
    |--------------------------------------------------------------------------
    | 1. Load UserChallenge
    |--------------------------------------------------------------------------
    */

    const userChallenge =
      await UserChallenge.findOne({
        userId: USER_ID,
        challengeId: CHALLENGE_ID,
      }).lean();

    if (!userChallenge) {
      throw new Error(
        'UserChallenge not found'
      );
    }

    console.log(
      '\nUserChallenge ID:',
      userChallenge._id.toString()
    );

    /*
    |--------------------------------------------------------------------------
    | 2. Load task records BEFORE sync
    |--------------------------------------------------------------------------
    */

    const before =
      await UserChallengeTask.find({
        userChallengeId:
          userChallenge._id,

        dayNumber: {
          $in: [1, 2, 3],
        },
      })
        .sort({
          dayNumber: 1,
          taskId: 1,
        })
        .lean();

    console.log(
      '\nBefore Sync:'
    );

    console.table(
      before.map((item) => ({
        dayNumber:
          item.dayNumber,

        taskId:
          item.taskId.toString(),

        status:
          item.status,

        currentProgress:
          item.currentProgress,

        rewardIssued:
          item.rewardIssued,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | 3. Run ACTUAL production service
    |--------------------------------------------------------------------------
    */

    const syncResult =
      await syncMonthlyDailyProgress({
        userId: USER_ID,

        userChallengeId:
          userChallenge._id,

        challengeId:
          CHALLENGE_ID,

        now:
          SIMULATED_NOW,
      });

    console.log(
      '\nSync Result:'
    );

    console.log({
      currentDay:
        syncResult.currentDay,

      totalDays:
        syncResult.totalDays,

      completedDays:
        syncResult.completedDays,

      missedDays:
        syncResult.missedDays,

      pendingDays:
        syncResult.pendingDays,

      challengeWindowExpired:
        syncResult.challengeWindowExpired,

      eligibleForCompletion:
        syncResult.eligibleForCompletion,
    });

    /*
    |--------------------------------------------------------------------------
    | 4. Reload task records
    |--------------------------------------------------------------------------
    */

    const after =
      await UserChallengeTask.find({
        userChallengeId:
          userChallenge._id,

        dayNumber: {
          $in: [1, 2, 3],
        },
      })
        .sort({
          dayNumber: 1,
          taskId: 1,
        })
        .lean();

    console.log(
      '\nAfter Sync:'
    );

    console.table(
      after.map((item) => ({
        dayNumber:
          item.dayNumber,

        taskId:
          item.taskId.toString(),

        status:
          item.status,

        currentProgress:
          item.currentProgress,

        rewardIssued:
          item.rewardIssued,

        completedAt:
          item.completedAt,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | 5. Assertions
    |--------------------------------------------------------------------------
    */

    if (
      syncResult.currentDay !== 2
    ) {
      throw new Error(
        `Expected currentDay 2, got ${syncResult.currentDay}`
      );
    }

    if (
      syncResult.challengeWindowExpired
    ) {
      throw new Error(
        'Challenge should not be expired'
      );
    }

    const day1 =
      after.filter(
        (item) =>
          item.dayNumber === 1
      );

    const day2 =
      after.filter(
        (item) =>
          item.dayNumber === 2
      );

    const day3 =
      after.filter(
        (item) =>
          item.dayNumber === 3
      );

    /*
    |--------------------------------------------------------------------------
    | Day 1 assertions
    |--------------------------------------------------------------------------
    */

    if (
      day1.length === 0
    ) {
      throw new Error(
        'Day 1 task records not found'
      );
    }

    for (const task of day1) {
      if (
        task.status !== 'completed'
      ) {
        throw new Error(
          `Day 1 task ${task.taskId} changed unexpectedly to ${task.status}`
        );
      }

      if (
        task.currentProgress !== 1
      ) {
        throw new Error(
          `Day 1 task ${task.taskId} progress changed unexpectedly`
        );
      }

      if (
        task.rewardIssued !== true
      ) {
        throw new Error(
          `Day 1 task ${task.taskId} reward state changed unexpectedly`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | Day 2 assertions
    |--------------------------------------------------------------------------
    */

    if (
      day2.length === 0
    ) {
      throw new Error(
        'Day 2 task records not found'
      );
    }

    for (const task of day2) {
      if (
        task.status !== 'available'
      ) {
        throw new Error(
          `Day 2 task ${task.taskId} is ${task.status}, expected available`
        );
      }

      if (
        task.currentProgress !== 0
      ) {
        throw new Error(
          `Day 2 task ${task.taskId} inherited progress ${task.currentProgress}`
        );
      }

      if (
        task.rewardIssued !== false
      ) {
        throw new Error(
          `Day 2 task ${task.taskId} inherited reward state`
        );
      }

      if (
        task.completedAt !== null
      ) {
        throw new Error(
          `Day 2 task ${task.taskId} has unexpected completedAt`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | Day 3 assertions
    |--------------------------------------------------------------------------
    */

    if (
      day3.length === 0
    ) {
      throw new Error(
        'Day 3 task records not found'
      );
    }

    for (const task of day3) {
      if (
        task.status !== 'locked'
      ) {
        throw new Error(
          `Day 3 task ${task.taskId} is ${task.status}, expected locked`
        );
      }

      if (
        task.currentProgress !== 0
      ) {
        throw new Error(
          `Day 3 task ${task.taskId} has unexpected progress`
        );
      }

      if (
        task.rewardIssued !== false
      ) {
        throw new Error(
          `Day 3 task ${task.taskId} has unexpected reward state`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | SUCCESS
    |--------------------------------------------------------------------------
    */

    console.log(
      '\n========================================'
    );

    console.log(
      '🎯 DAY 2 UNLOCK TEST PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\n✅ Simulated current day = Day 2'
    );

    console.log(
      '✅ Day 1 remained completed'
    );

    console.log(
      '✅ Day 2 tasks became available'
    );

    console.log(
      '✅ Day 2 progress remained 0'
    );

    console.log(
      '✅ Day 2 rewards remained unissued'
    );

    console.log(
      '✅ Day 3 remained locked'
    );

  } catch (error) {
    console.error(
      '\n❌ TEST FAILED'
    );

    console.error(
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