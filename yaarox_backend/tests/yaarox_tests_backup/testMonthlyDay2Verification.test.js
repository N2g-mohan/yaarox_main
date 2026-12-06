import 'dotenv/config';

import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

import {
  syncMonthlyDailyProgress,
} from '../services/monthlyChallengeDailyProgressService.js';

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

const USER_CHALLENGE_ID =
  '6a959cb2e6aed23c0591868e';

const SIMULATED_NOW =
  new Date('2026-09-01T15:24:34.672Z');

const run = async () => {
  try {
    console.log(
      '🔌 Connecting to MongoDB...'
    );

    const connected =
      await connectDB();

    if (!connected) {
      throw new Error(
        'MongoDB connection could not be established'
      );
    }

    console.log(
      '✅ MongoDB connected'
    );

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 DAY 2 VERIFICATION PRECONDITION TEST'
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
    | 1. Verify UserChallenge
    |--------------------------------------------------------------------------
    */

    const userChallenge =
      await UserChallenge.findOne({
        _id:
          USER_CHALLENGE_ID,

        userId:
          USER_ID,

        challengeId:
          CHALLENGE_ID,
      }).lean();

    if (!userChallenge) {
      throw new Error(
        'UserChallenge not found'
      );
    }

    console.log(
      '\nUserChallenge:',
      userChallenge._id.toString()
    );

    /*
    |--------------------------------------------------------------------------
    | 2. Run actual monthly sync
    |--------------------------------------------------------------------------
    */

    const syncResult =
      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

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
    });

    /*
    |--------------------------------------------------------------------------
    | 3. Current day must be Day 2
    |--------------------------------------------------------------------------
    */

    if (
      syncResult.currentDay !== 2
    ) {
      throw new Error(
        `Expected current day 2, got ${syncResult.currentDay}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 4. Load Day 2 tasks
    |--------------------------------------------------------------------------
    */

    const day2Tasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      })
        .populate({
          path: 'taskId',
          select:
            'type title target isRequired',
        })
        .sort({
          taskId: 1,
        })
        .lean();

    console.log(
      '\nDay 2 Tasks:'
    );

    console.table(
      day2Tasks.map((item) => ({
        dayNumber:
          item.dayNumber,

        type:
          item.taskId?.type,

        title:
          item.taskId?.title,

        required:
          item.taskId?.isRequired,

        status:
          item.status,

        currentProgress:
          item.currentProgress,

        targetProgress:
          item.targetProgress,

        rewardIssued:
          item.rewardIssued,

        completedAt:
          item.completedAt,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | 5. Day 2 task assertions
    |--------------------------------------------------------------------------
    */

    if (
      day2Tasks.length !== 3
    ) {
      throw new Error(
        `Expected 3 Day 2 tasks, found ${day2Tasks.length}`
      );
    }

    for (
      const task of day2Tasks
    ) {
      if (
        task.status !==
        'available'
      ) {
        throw new Error(
          `Day 2 ${task.taskId?.type} is ${task.status}, expected available`
        );
      }

      if (
        task.currentProgress !== 0
      ) {
        throw new Error(
          `Day 2 ${task.taskId?.type} has progress ${task.currentProgress}`
        );
      }

      if (
        task.rewardIssued !== false
      ) {
        throw new Error(
          `Day 2 ${task.taskId?.type} already has reward`
        );
      }

      if (
        task.completedAt !== null
      ) {
        throw new Error(
          `Day 2 ${task.taskId?.type} already has completedAt`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | 6. Verify Day 1 remains completed
    |--------------------------------------------------------------------------
    */

    const day1Tasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 1,
      })
        .populate({
          path: 'taskId',
          select: 'type',
        })
        .lean();

    for (
      const task of day1Tasks
    ) {
      if (
        task.status !==
        'completed'
      ) {
        throw new Error(
          `Day 1 ${task.taskId?.type} changed to ${task.status}`
        );
      }

      if (
        task.currentProgress !== 1
      ) {
        throw new Error(
          `Day 1 ${task.taskId?.type} progress changed`
        );
      }

      if (
        task.rewardIssued !== true
      ) {
        throw new Error(
          `Day 1 ${task.taskId?.type} reward state changed`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | 7. Verify Day 2 DailyProgress
    |--------------------------------------------------------------------------
    */

    const day2Progress =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      }).lean();

    if (!day2Progress) {
      throw new Error(
        'Day 2 DailyProgress not found'
      );
    }

    console.log(
      '\nDay 2 Daily Progress:'
    );

    console.log({
      dayNumber:
        day2Progress.dayNumber,

      status:
        day2Progress.status,

      completedTaskCount:
        day2Progress.completedTaskCount,

      totalTaskCount:
        day2Progress.totalTaskCount,

      completedAt:
        day2Progress.completedAt,
    });

    if (
      day2Progress.status !==
      'pending'
    ) {
      throw new Error(
        `Expected Day 2 DailyProgress pending, got ${day2Progress.status}`
      );
    }

    if (
      day2Progress.completedTaskCount !==
      0
    ) {
      throw new Error(
        `Expected Day 2 completedTaskCount 0, got ${day2Progress.completedTaskCount}`
      );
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
      '🎯 DAY 2 VERIFICATION PRECONDITION PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\n✅ syncMonthlyDailyProgress executed'
    );

    console.log(
      '✅ Current simulated day = Day 2'
    );

    console.log(
      '✅ Day 2 tasks = available'
    );

    console.log(
      '✅ Day 2 progress = 0'
    );

    console.log(
      '✅ Day 2 rewards = not issued'
    );

    console.log(
      '✅ Day 2 DailyProgress = pending 0/2'
    );

    console.log(
      '✅ Day 1 remains completed'
    );

  } catch (error) {
    console.error(
      '\n========================================'
    );

    console.error(
      '❌ TEST FAILED'
    );

    console.error(
      '========================================'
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