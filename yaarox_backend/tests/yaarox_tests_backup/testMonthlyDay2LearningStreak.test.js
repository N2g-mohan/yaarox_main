import 'dotenv/config';

import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import UserLearningProgress from '../models/UserLearningProgress.js';
import UserStreak from '../models/UserStreak.js';

import {
  completeLearning,
  verifyLearningComplete,
  verifyStreak,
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

const DAY_3_NOW =
  new Date('2026-09-02T15:24:34.672Z');

const LEARNING_ID =
  CHALLENGE_ID;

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
      '🧪 DAY 2 LEARNING + STREAK + COMPLETION TEST'
    );

    console.log(
      '========================================'
    );

    /*
    |--------------------------------------------------------------------------
    | 1. Validate UserChallenge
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
    | 2. Sync simulated Day 2
    |--------------------------------------------------------------------------
    */

    const day2Sync =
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
      day2Sync.currentDay !== 2
    ) {
      throw new Error(
        `Expected Day 2, got ${day2Sync.currentDay}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 3. Load Day 2 tasks
    |--------------------------------------------------------------------------
    */

    let day2Tasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      })
        .populate({
          path: 'taskId',
          select:
            'type title target isRequired roxReward xpReward',
        })
        .lean();

    console.log(
      '\nDay 2 BEFORE Learning/Streak:'
    );

    console.table(
      day2Tasks.map((task) => ({
        type:
          task.taskId?.type,

        required:
          task.taskId?.isRequired,

        status:
          task.status,

        progress:
          task.currentProgress,

        rewardIssued:
          task.rewardIssued,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | 4. LEARNING_COMPLETE
    |--------------------------------------------------------------------------
    */

    const learningTask =
      day2Tasks.find(
        (task) =>
          task.taskId?.type ===
          'LEARNING_COMPLETE'
      );

    if (!learningTask) {
      throw new Error(
        'Day 2 LEARNING_COMPLETE task not found'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 5. Complete learning
    |--------------------------------------------------------------------------
    */

    console.log(
      '\n📚 Completing Day 2 learning...'
    );

    const learningProgress =
      await completeLearning(
        USER_ID,
        LEARNING_ID
      );

    console.log({
      learningId:
        learningProgress.learningId,

      status:
        learningProgress.status,

      progress:
        learningProgress.progress,

      completedAt:
        learningProgress.completedAt,
    });

    if (
      learningProgress.status !==
      'completed'
    ) {
      throw new Error(
        'Learning was not completed'
      );
    }

    if (
      learningProgress.progress !==
      100
    ) {
      throw new Error(
        'Learning progress is not 100'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 6. Verify learning
    |--------------------------------------------------------------------------
    */

    const learningVerification =
  await verifyLearningComplete(
    USER_ID,

    learningTask.taskId,

    USER_CHALLENGE_ID,

    userChallenge.joinedAt
  );

    console.log(
      '\nLearning Verification:'
    );

    console.log(
      learningVerification
    );

    if (
      learningVerification.currentProgress !==
      1
    ) {
      throw new Error(
        'Learning verification progress should be 1'
      );
    }

    if (
      learningVerification.evidenceType !==
      'learning_progress'
    ) {
      throw new Error(
        'Invalid learning evidence type'
      );
    }

    if (
      !learningVerification.evidenceId
    ) {
      throw new Error(
        'Learning evidence ID missing'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 7. Complete Day 2 Learning task
    |--------------------------------------------------------------------------
    */

    await UserChallengeTask.updateOne(
      {
        _id:
          learningTask._id,

        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber:
          2,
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
            learningVerification.evidenceType,

          evidenceId:
            learningVerification.evidenceId,
        },
      }
    );

    /*
    |--------------------------------------------------------------------------
    | 8. STREAK
    |--------------------------------------------------------------------------
    */

    const streakTask =
      day2Tasks.find(
        (task) =>
          task.taskId?.type ===
          'STREAK'
      );

    if (!streakTask) {
      throw new Error(
        'Day 2 STREAK task not found'
      );
    }

    console.log(
      '\n🔥 Verifying Day 2 streak...'
    );

    const streak =
      await UserStreak.findOne({
        userId:
          USER_ID,
      }).lean();

    console.log({
      currentStreak:
        streak?.currentStreak,

      bestStreak:
        streak?.bestStreak,

      lastCheckinDate:
        streak?.lastCheckinDate,
    });

    const streakVerification =
      await verifyStreak(
        USER_ID,

        {
          target:
            1,
        },

        USER_CHALLENGE_ID
      );

    console.log(
      '\nStreak Verification:'
    );

    console.log(
      streakVerification
    );

    if (
      streakVerification.currentProgress !==
      1
    ) {
      throw new Error(
        `Expected streak progress 1, got ${streakVerification.currentProgress}`
      );
    }

    if (
      streakVerification.evidenceType !==
      'user_streak'
    ) {
      throw new Error(
        'Invalid streak evidence type'
      );
    }

    if (
      !streakVerification.evidenceId
    ) {
      throw new Error(
        'Streak evidence ID missing'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 9. Complete Day 2 Streak task
    |--------------------------------------------------------------------------
    */

    await UserChallengeTask.updateOne(
      {
        _id:
          streakTask._id,

        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber:
          2,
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
            streakVerification.evidenceType,

          evidenceId:
            streakVerification.evidenceId,
        },
      }
    );

    /*
    |--------------------------------------------------------------------------
    | 10. Sync Day 2
    |--------------------------------------------------------------------------
    */

    const afterTaskSync =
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

    console.log(
      '\nDay 2 Sync After Learning + Streak:'
    );

    console.log({
      currentDay:
        afterTaskSync.currentDay,

      completedDays:
        afterTaskSync.completedDays,

      pendingDays:
        afterTaskSync.pendingDays,
    });

    /*
    |--------------------------------------------------------------------------
    | 11. Check Day 2 DailyProgress
    |--------------------------------------------------------------------------
    */

    const day2Progress =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber:
          2,
      }).lean();

    console.log(
      '\nDay 2 Daily Progress:'
    );

    console.log({
      status:
        day2Progress?.status,

      completedTaskCount:
        day2Progress?.completedTaskCount,

      totalTaskCount:
        day2Progress?.totalTaskCount,

      completedAt:
        day2Progress?.completedAt,
    });

    if (
      day2Progress?.completedTaskCount !==
      2
    ) {
      throw new Error(
        `Expected Day 2 = 2/2, got ${day2Progress?.completedTaskCount}/${day2Progress?.totalTaskCount}`
      );
    }

    if (
      day2Progress?.status !==
      'completed'
    ) {
      throw new Error(
        `Expected Day 2 status completed, got ${day2Progress?.status}`
      );
    }

    if (
      !day2Progress.completedAt
    ) {
      throw new Error(
        'Day 2 completedAt missing'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 12. Verify all Day 2 tasks
    |--------------------------------------------------------------------------
    */

    day2Tasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      })
        .populate({
          path: 'taskId',
          select:
            'type title isRequired',
        })
        .lean();

    console.log(
      '\nDay 2 AFTER completion:'
    );

    console.table(
      day2Tasks.map((task) => ({
        type:
          task.taskId?.type,

        required:
          task.taskId?.isRequired,

        status:
          task.status,

        progress:
          task.currentProgress,

        rewardIssued:
          task.rewardIssued,

        evidenceType:
          task.evidenceType,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | 13. Required tasks must be completed
    |--------------------------------------------------------------------------
    */

    const requiredDay2Tasks =
      day2Tasks.filter(
        (task) =>
          task.taskId?.isRequired
      );

    if (
      requiredDay2Tasks.length !==
      2
    ) {
      throw new Error(
        `Expected 2 required Day 2 tasks, got ${requiredDay2Tasks.length}`
      );
    }

    for (
      const task of
        requiredDay2Tasks
    ) {
      if (
        task.status !==
        'completed'
      ) {
        throw new Error(
          `Required task ${task.taskId?.type} is not completed`
        );
      }

      if (
        task.currentProgress !==
        1
      ) {
        throw new Error(
          `Required task ${task.taskId?.type} progress is not 1`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | 14. Move simulated time to Day 3
    |--------------------------------------------------------------------------
    */

    const day3Sync =
      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

        challengeId:
          CHALLENGE_ID,

        now:
          DAY_3_NOW,
      });

    console.log(
      '\nDay 3 Sync Result:'
    );

    console.log({
      currentDay:
        day3Sync.currentDay,

      completedDays:
        day3Sync.completedDays,

      missedDays:
        day3Sync.missedDays,

      pendingDays:
        day3Sync.pendingDays,
    });

    /*
    |--------------------------------------------------------------------------
    | 15. Day 3 must unlock
    |--------------------------------------------------------------------------
    */

    if (
      day3Sync.currentDay !==
      3
    ) {
      throw new Error(
        `Expected Day 3, got ${day3Sync.currentDay}`
      );
    }

    const day3Tasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 3,
      })
        .populate({
          path: 'taskId',
          select:
            'type isRequired',
        })
        .lean();

    console.log(
      '\nDay 3 Tasks:'
    );

    console.table(
      day3Tasks.map((task) => ({
        type:
          task.taskId?.type,

        required:
          task.taskId?.isRequired,

        status:
          task.status,

        progress:
          task.currentProgress,

        rewardIssued:
          task.rewardIssued,
      }))
    );

    if (
      day3Tasks.length !==
      3
    ) {
      throw new Error(
        `Expected 3 Day 3 tasks, got ${day3Tasks.length}`
      );
    }

    for (
      const task of
        day3Tasks
    ) {
      if (
        task.status !==
        'available'
      ) {
        throw new Error(
          `Day 3 ${task.taskId?.type} should be available, got ${task.status}`
        );
      }

      if (
        task.currentProgress !==
        0
      ) {
        throw new Error(
          `Day 3 ${task.taskId?.type} inherited progress`
        );
      }

      if (
        task.rewardIssued !==
        false
      ) {
        throw new Error(
          `Day 3 ${task.taskId?.type} inherited reward`
        );
      }
    }

    /*
    |--------------------------------------------------------------------------
    | 16. Day 2 must stay completed
    |--------------------------------------------------------------------------
    */

    const finalDay2Progress =
      await UserChallengeDailyProgress.findOne({
        userChallengeId:
          USER_CHALLENGE_ID,

        dayNumber: 2,
      }).lean();

    if (
      finalDay2Progress.status !==
      'completed'
    ) {
      throw new Error(
        'Day 2 changed after Day 3 unlock'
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
      '🎯 DAY 2 LEARNING + STREAK TEST PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\n✅ Learning completion created'
    );

    console.log(
      '✅ Learning verification passed'
    );

    console.log(
      '✅ Learning task completed'
    );

    console.log(
      '✅ Streak verification passed'
    );

    console.log(
      '✅ Streak task completed'
    );

    console.log(
      '✅ Day 2 required tasks = 2/2'
    );

    console.log(
      '✅ Day 2 DailyProgress = completed'
    );

    console.log(
      '✅ Day 2 remained completed'
    );

    console.log(
      '✅ Day 3 became available'
    );

    console.log(
      '✅ Day 3 started with 0 progress'
    );

    console.log(
      '✅ Day 3 rewards remained unissued'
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