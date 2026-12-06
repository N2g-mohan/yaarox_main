import mongoose from 'mongoose';
import dotenv from 'dotenv';

import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import ChallengeTask from '../models/ChallengeTask.js';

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

    const challengeTasks =
      await ChallengeTask.find({
        challengeId: CHALLENGE_ID,
        isActive: true,
      })
        .sort({ order: 1 })
        .select(
          '_id type title isRequired order'
        )
        .lean();

    if (!challengeTasks.length) {
      throw new Error(
        'No active challenge tasks found'
      );
    }

    const taskIds =
      challengeTasks.map(
        (task) => task._id
      );

    /*
    |--------------------------------------------------------------------------
    | Load Day 1 + Day 2 task records
    |--------------------------------------------------------------------------
    */

    const records =
      await UserChallengeTask.find({
        userChallengeId:
          userChallenge._id,

        taskId: {
          $in: taskIds,
        },

        dayNumber: {
          $in: [1, 2],
        },
      })
        .sort({
          dayNumber: 1,
          taskId: 1,
        })
        .lean();

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 MONTHLY TASK RECORD TEST'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\nUserChallenge ID:',
      userChallenge._id.toString()
    );

    console.log(
      '\nChallenge ID:',
      CHALLENGE_ID
    );

    console.log(
      '\nTask Records:'
    );

    const output =
      records.map((record) => {
        const task =
          challengeTasks.find(
            (item) =>
              item._id.toString() ===
              record.taskId.toString()
          );

        return {
          dayNumber:
            record.dayNumber,

          type:
            task?.type || 'UNKNOWN',

          title:
            task?.title || 'UNKNOWN',

          required:
            task?.isRequired ?? false,

          status:
            record.status,

          currentProgress:
            record.currentProgress,

          targetProgress:
            record.targetProgress,

          rewardIssued:
            record.rewardIssued,

          completedAt:
            record.completedAt,
        };
      });

    console.table(output);

    /*
    |--------------------------------------------------------------------------
    | Assertions
    |--------------------------------------------------------------------------
    */

    const expectedRecords =
      challengeTasks.length * 2;

    if (
      records.length !==
      expectedRecords
    ) {
      throw new Error(
        `Expected ${expectedRecords} records for Day 1 + Day 2, found ${records.length}`
      );
    }

    for (const task of challengeTasks) {
      const day1 =
        records.find(
          (record) =>
            record.dayNumber === 1 &&
            record.taskId.toString() ===
              task._id.toString()
        );

      const day2 =
        records.find(
          (record) =>
            record.dayNumber === 2 &&
            record.taskId.toString() ===
              task._id.toString()
        );

      if (!day1) {
        throw new Error(
          `Missing Day 1 record for ${task.type}`
        );
      }

      if (!day2) {
        throw new Error(
          `Missing Day 2 record for ${task.type}`
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Day 1
      |--------------------------------------------------------------------------
      */

      if (
        task.isRequired &&
        day1.status !== 'completed'
      ) {
        throw new Error(
          `Expected required Day 1 task ${task.type} to be completed, got ${day1.status}`
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Day 2
      |--------------------------------------------------------------------------
      */

      if (
        day2.status === 'completed'
      ) {
        throw new Error(
          `❌ Day 2 task ${task.type} is already completed`
        );
      }

      if (
        day2.currentProgress !== 0
      ) {
        throw new Error(
          `❌ Day 2 task ${task.type} inherited progress: ${day2.currentProgress}`
        );
      }

      if (
        day2.rewardIssued === true
      ) {
        throw new Error(
          `❌ Day 2 task ${task.type} already has rewardIssued=true`
        );
      }
    }

    console.log(
      '\n========================================'
    );

    console.log(
      '🎯 MONTHLY TASK RECORD TEST PASSED'
    );

    console.log(
      '========================================'
    );

    console.log(
      '\n✅ Separate Day 1 and Day 2 records exist'
    );

    console.log(
      '✅ Day 2 did not inherit completed status'
    );

    console.log(
      '✅ Day 2 did not inherit progress'
    );

    console.log(
      '✅ Day 2 did not inherit rewards'
    );

  } catch (error) {
    console.error(
      '\n❌ Test failed:',
      error.message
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