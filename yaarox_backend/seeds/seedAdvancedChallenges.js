import mongoose from 'mongoose';
import dotenv from 'dotenv';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

dotenv.config();

const MONGODB_URI = process.env.MONGODB_URI;

const seedAdvancedChallenge = async () => {
  try {
    await mongoose.connect(MONGODB_URI);

    console.log('✅ MongoDB connected');

    /*
    |--------------------------------------------------------------------------
    | Challenge
    |--------------------------------------------------------------------------
    */

    const challengeData = {
      title: 'Yaarox Advanced Challenge',
      category: 'community',
      description:
        'Complete advanced activities across learning, streaks, battles and teams to earn ROX and XP.',
      difficulty: 'hard',
      type: 'fixed',
      status: 'published',
      duration: 7,
      durationUnit: 'days',
      startAt: null,
      endAt: null,
      image: '',
      totalRoxReward: 700,
      totalXpReward: 350,
      isFeatured: false,
    };

    /*
    |--------------------------------------------------------------------------
    | Prevent duplicate seed
    |--------------------------------------------------------------------------
    */

    let challenge =
      await ChallengeTemplate.findOne({
        title: challengeData.title,
      });

    if (challenge) {
      console.log(
        `⚠️ Challenge already exists: ${challenge.title}`
      );
    } else {
      challenge =
        await ChallengeTemplate.create(
          challengeData
        );

      console.log(
        `✅ Challenge created: ${challenge.title}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Tasks
    |--------------------------------------------------------------------------
    */

    const tasks = [
        {
            type: 'LEARNING_COMPLETE',
            title: 'Complete a Learning Activity',
            description:
            'Complete a learning activity on Yaarox.',
            target: 1,
            unit: 'learning',
            verificationRule: 'LEARNING_COMPLETE',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 1,
        },

        {
            type: 'DAILY_CHECKIN',
            title: 'Complete Daily Check-in',
            description:
            'Complete your daily check-in.',
            target: 1,
            unit: 'checkin',
            verificationRule: 'DAILY_CHECKIN',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 2,
        },

        {
            type: 'STREAK',
            title: 'Build a 3-Day Streak',
            description:
            'Maintain a daily activity streak of at least 3 days.',
            target: 3,
            unit: 'days',
            verificationRule: 'STREAK',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 3,
        },

        {
            type: 'BATTLE_PARTICIPATION',
            title: 'Participate in a Battle',
            description:
            'Participate in a Yaarox battle.',
            target: 1,
            unit: 'battle',
            verificationRule: 'BATTLE_PARTICIPATION',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 4,
        },

        {
            type: 'BATTLE_WIN',
            title: 'Win a Battle',
            description:
            'Win a Yaarox battle.',
            target: 1,
            unit: 'win',
            verificationRule: 'BATTLE_WIN',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 5,
        },

        {
            type: 'TEAM_JOIN',
            title: 'Join a Team',
            description:
            'Join a Yaarox team.',
            target: 1,
            unit: 'team',
            verificationRule: 'TEAM_JOIN',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 6,
        },

        {
            type: 'TEAM_CONTRIBUTION',
            title: 'Contribute to Your Team',
            description:
            'Make a contribution to your team.',
            target: 1,
            unit: 'contribution',
            verificationRule: 'TEAM_CONTRIBUTION',
            roxReward: 100,
            xpReward: 50,
            isRequired: true,
            order: 7,
        },
        ];
    /*
    |--------------------------------------------------------------------------
    | Create Tasks
    |--------------------------------------------------------------------------
    */

    for (const taskData of tasks) {
      const existingTask =
        await ChallengeTask.findOne({
          challengeId: challenge._id,
          type: taskData.type,
        });

      if (existingTask) {
        console.log(
          `⚠️ Task already exists: ${taskData.type}`
        );

        console.log(
          `   ↳ Task ID: ${existingTask._id}`
        );

        continue;
      }

      const task =
        await ChallengeTask.create({
          challengeId: challenge._id,
          ...taskData,
        });

      console.log(
        `   ↳ ✅ Task created: ${task.title}`
      );

      console.log(
        `      ${task.type} → ${task._id}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Summary
    |--------------------------------------------------------------------------
    */

    const createdTasks =
      await ChallengeTask.find({
        challengeId: challenge._id,
      })
        .sort({
          order: 1,
        })
        .lean();

    console.log('\n================================');
    console.log('🎯 Advanced Challenge Seeded');
    console.log('================================');

    console.log(
      `Challenge: ${challenge.title}`
    );

    console.log(
      `Challenge ID: ${challenge._id}`
    );

    console.log(
      `Tasks: ${createdTasks.length}`
    );

    for (const task of createdTasks) {
      console.log(
        `${task.order}. ${task.type} → ${task._id}`
      );
    }

    console.log('================================\n');
  } catch (error) {
    console.error(
      '❌ Advanced challenge seed failed:',
      error
    );

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();
  }
};

seedAdvancedChallenge();