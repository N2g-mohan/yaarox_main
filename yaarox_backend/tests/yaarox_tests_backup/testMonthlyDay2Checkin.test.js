import 'dotenv/config';

import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import DailyCheckin from '../models/DailyCheckin.js';

import {
  performDailyCheckin,
} from '../services/advancedChallengeService.js';

import {
  verifyDailyCheckin,
} from '../services/advancedChallengeService.js';

import {
  syncMonthlyDailyProgress,
} from '../services/monthlyChallengeDailyProgressService.js';

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

const USER_CHALLENGE_ID =
  '6a959cb2e6aed23c0591868e';

const DAY_2_NOW =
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
        'MongoDB connection failed'
      );
    }

    console.log(
      '✅ MongoDB connected'
    );

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 DAY 2 DAILY CHECK-IN TEST'
    );

    console.log(
      '========================================'
    );

    /*
    |--------------------------------------------------------------------------
    | 1. Verify participant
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

    /*
    |--------------------------------------------------------------------------
    | 2. Sync to simulated Day 2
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
          DAY_2_NOW,
      });

    if (
      syncResult.currentDay !== 2
    ) {
      throw new Error(
        `Expected Day 2, got ${syncResult.currentDay}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 3. Get Day 2 check-in task
    |--------------------------------------------------------------------------
    */

    const day2Task =
      await UserChallengeTask.findOne({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      })
        .populate({
          path: 'taskId',
          select:
            'type title target isRequired',
        })
        .lean();

    if (!day2Task) {
      throw new Error(
        'Day 2 DAILY_CHECKIN task not found'
      );
    }

    if (
      day2Task.taskId?.type !==
      'DAILY_CHECKIN'
    ) {
      throw new Error(
        'Loaded task is not DAILY_CHECKIN'
      );
    }

    if (
      day2Task.status !==
      'available'
    ) {
      throw new Error(
        `Day 2 check-in task is ${day2Task.status}, expected available`
      );
    }

    console.log(
      '\nBefore check-in:'
    );

    console.log({
      taskStatus:
        day2Task.status,

      currentProgress:
        day2Task.currentProgress,

      rewardIssued:
        day2Task.rewardIssued,
    });

    /*
    |--------------------------------------------------------------------------
    | 4. Create Day 2 check-in
    |--------------------------------------------------------------------------
    |
    | performDailyCheckin() uses the real server date.
    | For this isolated test we create the authoritative Day 2
    | check-in record directly.
    |
    |--------------------------------------------------------------------------
    */

    const day2Start =
      new Date(
        '2026-09-01T00:00:00.000Z'
      );

    const day2End =
      new Date(
        '2026-09-01T23:59:59.999Z'
      );

    let checkin =
      await DailyCheckin.findOne({
        userId:
          USER_ID,

        checkinDate: {
          $gte:
            day2Start,

          $lte:
            day2End,
        },
      });

    if (!checkin) {
      checkin =
        await DailyCheckin.create({
          userId:
            USER_ID,

          checkinDate:
            day2Start,

          checkedInAt:
            DAY_2_NOW,
        });

      console.log(
        '\n✅ Day 2 check-in created:',
        checkin._id.toString()
      );
    } else {
      console.log(
        '\n⚠️ Day 2 check-in already existed:',
        checkin._id.toString()
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 5. Verify DAILY_CHECKIN
    |--------------------------------------------------------------------------
    */

    const verification =
      await verifyDailyCheckin(
        USER_ID,

        {
          target:
            1,
        },

        USER_CHALLENGE_ID,

        userChallenge.joinedAt
      );

    console.log(
      '\nVerification Result:'
    );

    console.log(
      verification
    );

    if (
      verification.currentProgress !==
      1
    ) {
      throw new Error(
        `Expected verification progress 1, got ${verification.currentProgress}`
      );
    }

    if (
      verification.evidenceType !==
      'daily_checkin'
    ) {
      throw new Error(
        `Expected evidenceType daily_checkin, got ${verification.evidenceType}`
      );
    }

    if (
      !verification.evidenceId
    ) {
      throw new Error(
        'Verification evidenceId is missing'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 6. Update Day 2 task
    |--------------------------------------------------------------------------
    |
    | This reproduces the task-state transition performed by
    | the verification flow, without issuing reward.
    |
    |--------------------------------------------------------------------------
    */

    await UserChallengeTask.updateOne(
      {
        _id:
          day2Task._id,

        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber:
          2,

        status: {
          $ne:
            'completed',
        },
      },
      {
        $set: {
          currentProgress:
            1,

          status:
            'completed',

          completedAt:
            DAY_2_NOW,

          verifiedAt:
            DAY_2_NOW,

          evidenceType:
            verification.evidenceType,

          evidenceId:
            verification.evidenceId,
        },
      }
    );

    /*
    |--------------------------------------------------------------------------
    | 7. Sync daily progress
    |--------------------------------------------------------------------------
    */

    const afterSync =
      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

        challengeId:
          CHALLENGE_ID,

        now:
          DAY_2_NOW,
      });

    /*
    |--------------------------------------------------------------------------
    | 8. Load Day 2 progress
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
      status:
        day2Progress.status,

      completedTaskCount:
        day2Progress.completedTaskCount,

      totalTaskCount:
        day2Progress.totalTaskCount,

      completedAt:
        day2Progress.completedAt,
    });

    /*
    |--------------------------------------------------------------------------
    | 9. IMPORTANT: Day 2 must be 1/2
    |--------------------------------------------------------------------------
    */

    if (
      day2Progress.completedTaskCount !==
      1
    ) {
      throw new Error(
        `Expected Day 2 progress 1/2, got ${day2Progress.completedTaskCount}/${day2Progress.totalTaskCount}`
      );
    }

    if (
      day2Progress.totalTaskCount !==
      2
    ) {
      throw new Error(
        `Expected total required tasks 2, got ${day2Progress.totalTaskCount}`
      );
    }

    if (
      day2Progress.status !==
      'pending'
    ) {
      throw new Error(
        `Day 2 should remain pending, got ${day2Progress.status}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 10. Verify task state
    |--------------------------------------------------------------------------
    */

    const updatedTask =
      await UserChallengeTask.findById(
        day2Task._id
      ).lean();

    if (
      updatedTask.status !==
      'completed'
    ) {
      throw new Error(
        'Day 2 DAILY_CHECKIN was not completed'
      );
    }

    if (
      updatedTask.currentProgress !==
      1
    ) {
      throw new Error(
        'Day 2 DAILY_CHECKIN progress is not 1'
      );
    }

    if (
      updatedTask.rewardIssued ===
      true
    ) {
      throw new Error(
        'Reward should NOT be issued by this isolated verification test'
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
      '🎯 DAY 2 DAILY CHECK-IN TEST PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\n✅ Day 2 check-in evidence created'
    );

    console.log(
      '✅ DAILY_CHECKIN verified'
    );

    console.log(
      '✅ Day 2 task = completed 1/1'
    );

    console.log(
      '✅ Reward remains unissued in isolation test'
    );

    console.log(
      '✅ Day 2 DailyProgress = pending 1/2'
    );

    console.log(
      '✅ Day 2 was NOT completed prematurely'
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