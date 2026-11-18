import mongoose from 'mongoose';
import dotenv from 'dotenv';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

dotenv.config();

const MONGODB_URI = process.env.MONGODB_URI;

const seedSevenDayChallenge = async () => {
  try {
    await mongoose.connect(MONGODB_URI);

    console.log('✅ MongoDB connected');

    const challengeData = {
      title: '7-Day Consistency Challenge',
      category: 'daily',
      description:
        'Stay active and complete your challenge activities across 7 days.',
      difficulty: 'medium',
      type: 'fixed',
      status: 'published',
      duration: 7,
      durationUnit: 'days',
      startAt: null,
      endAt: null,
      image: '',
      totalRoxReward: 700,
      totalXpReward: 350,
      isFeatured: true,
    };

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

    const tasks = [
      {
        type: 'DAILY_CHECKIN',
        title: 'Check In Daily',
        description:
          'Complete your daily check-in during the 7-day challenge.',
        target: 7,
        unit: 'days',
        verificationRule: 'DAILY_CHECKIN',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 1,
      },
      {
        type: 'STREAK',
        title: 'Maintain Your Streak',
        description:
          'Maintain your activity streak throughout the challenge.',
        target: 7,
        unit: 'days',
        verificationRule: 'STREAK',
        roxReward: 100,
        xpReward: 50,
        isRequired: true,
        order: 2,
      },
    ];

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
          `   ↳ ${existingTask._id}`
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

    console.log('\n================================');
    console.log('🎯 7-Day Challenge Seeded');
    console.log('================================');
    console.log(
      `Challenge ID: ${challenge._id}`
    );

    const createdTasks =
      await ChallengeTask.find({
        challengeId: challenge._id,
      })
        .sort({ order: 1 })
        .lean();

    for (const task of createdTasks) {
      console.log(
        `${task.order}. ${task.type} → ${task._id}`
      );
    }

    console.log('================================\n');
  } catch (error) {
    console.error(
      '❌ 7-Day challenge seed failed:',
      error
    );

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();
  }
};

seedSevenDayChallenge();