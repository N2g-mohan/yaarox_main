import 'dotenv/config';
import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

const MONGODB_URI =
  process.env.MONGODB_URI ||
  'mongodb://127.0.0.1:27017/yaarox?replicaSet=rs0';

const seedMonthlyChallenge = async () => {
  try {
    console.log(
      '🔌 Connecting to MongoDB...'
    );

    await mongoose.connect(
      MONGODB_URI
    );

    console.log(
      '✅ MongoDB connected'
    );

    /*
    |--------------------------------------------------------------------------
    | Remove old test monthly challenge
    |--------------------------------------------------------------------------
    */

    const oldChallenges =
      await ChallengeTemplate.find({
        title:
          'Monthly Learning Challenge - TEST',
      }).select('_id');

    const oldChallengeIds =
      oldChallenges.map(
        (challenge) =>
          challenge._id
      );

    if (
      oldChallengeIds.length > 0
    ) {
      await ChallengeTask.deleteMany({
        challengeId: {
          $in: oldChallengeIds,
        },
      });

      await ChallengeTemplate.deleteMany({
        _id: {
          $in: oldChallengeIds,
        },
      });

      console.log(
        '🗑️ Old monthly test data removed'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Challenge dates
    |--------------------------------------------------------------------------
    */

    const now = new Date();

    const startAt = new Date();

const endAt = new Date(startAt);

endAt.setMonth(
  endAt.getMonth() + 1
);

endAt.setMilliseconds(
  endAt.getMilliseconds() - 1
);

    /*
    |--------------------------------------------------------------------------
    | Create Monthly Challenge
    |--------------------------------------------------------------------------
    */

    const challenge =
  await ChallengeTemplate.create({
    title:
      'Monthly Learning Challenge - TEST',

    description:
      'Complete daily learning tasks for the month.',

    category:
      'learning',

    difficulty:
      'easy',

    type:
      'fixed',

    status:
      'active',

    duration:
      1,

    durationUnit:
      'monthly',

    startAt,

    endAt,

    totalRoxReward:
      1000,

    totalXpReward:
      500,

    isActive:
      true,
  });

    console.log(
      '✅ Monthly challenge created'
    );

    /*
    |--------------------------------------------------------------------------
    | Create Challenge Tasks
    |--------------------------------------------------------------------------
    */

    const tasks =
  await ChallengeTask.insertMany([
    {
      challengeId:
        challenge._id,

      type:
        'DAILY_CHECKIN',

      title:
        'Daily Check-in',

      description:
        'Complete your daily check-in.',

      target: 1,

      unit: 'count',

      verificationRule:
        'DAILY_CHECKIN',

      roxReward: 10,

      xpReward: 5,

      isRequired: true,

      order: 1,

      isActive: true,
    },

    {
      challengeId:
        challenge._id,

      type:
        'LEARNING_COMPLETE',

      title:
        "Complete Today's Learning",

      description:
        "Complete today's learning activity.",

      target: 1,

      unit: 'count',

      verificationRule:
        'LEARNING_COMPLETE',

      roxReward: 20,

      xpReward: 10,

      isRequired: true,

      order: 2,

      isActive: true,
    },

    {
      challengeId:
        challenge._id,

      type:
        'STREAK',

      title:
        'Maintain Your Streak',

      description:
        'Maintain your learning streak.',

      target: 1,

      unit: 'count',

      verificationRule:
        'STREAK',

      roxReward: 15,

      xpReward: 10,

      isRequired: false,

      order: 3,

      isActive: true,
    },
  ]);

    console.log(
      `✅ ${tasks.length} challenge tasks created`
    );

    /*
    |--------------------------------------------------------------------------
    | Output IDs
    |--------------------------------------------------------------------------
    */

    console.log('\n========================================');
    console.log(
      '🎯 MONTHLY CHALLENGE SEEDED SUCCESSFULLY'
    );
    console.log('========================================');

    console.log(
      '\nChallenge ID:'
    );

    console.log(
      challenge._id.toString()
    );

    console.log(
      '\nStart At:'
    );

    console.log(
      challenge.startAt
    );

    console.log(
      '\nEnd At:'
    );

    console.log(
      challenge.endAt
    );

    console.log(
      '\nTask IDs:'
    );
    console.log(
  '\nChallengeTemplate ID:'
);

console.log(
  challenge._id.toString()
);

console.log(
  '\nChallengeTask IDs:'
);

tasks.forEach(
  (task, index) => {
    console.log(
      `${index + 1}. ${task._id} - ${task.type}`
    );
  }
);

    tasks.forEach(
      (task, index) => {
        console.log(
          `${index + 1}. ${task._id} - ${task.title}`
        );
      }
    );

    console.log(
      '\n========================================\n'
    );
  } catch (error) {
    console.error(
      '\n❌ Monthly seed failed:'
    );

    console.error(
      error
    );

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();

    console.log(
      '🔌 MongoDB disconnected'
    );
  }
};

seedMonthlyChallenge();