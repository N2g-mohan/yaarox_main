import mongoose from 'mongoose';

import dotenv from 'dotenv';

import UserChallenge from '../models/UserChallenge.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

import {
  calculateMonthlyWindow,
  getMonthlyCurrentDay,
} from '../services/monthlyChallengeDailyProgressService.js';

dotenv.config();

/*
|--------------------------------------------------------------------------
| TEST CONFIG
|--------------------------------------------------------------------------
*/

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

/*
|--------------------------------------------------------------------------
| Main
|--------------------------------------------------------------------------
*/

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
    | Load challenge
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
    |
    | Day 1 starts at startAt.
    | Day 2 starts exactly 24 hours later.
    |
    |--------------------------------------------------------------------------
    */

    const simulatedNow =
      new Date(
        startAt.getTime() +
          24 * 60 * 60 * 1000 +
          60 * 1000
      );

    const current =
      getMonthlyCurrentDay({
        startAt,
        endAt,
        totalDays,
        now: simulatedNow,
      });

    /*
    |--------------------------------------------------------------------------
    | Print result
    |--------------------------------------------------------------------------
    */

    console.log(
      '\n========================================'
    );

    console.log(
      '🧪 MONTHLY DAY SIMULATION'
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
      '\nReal Start At:',
      startAt.toISOString()
    );

    console.log(
      '\nReal End At:',
      endAt.toISOString()
    );

    console.log(
      '\nSimulated Now:',
      simulatedNow.toISOString()
    );

    console.log(
      '\nCalculated State:'
    );

    console.log({
      currentDay:
        current.currentDay,

      totalDays:
        current.totalDays,

      state:
        current.state,
    });

    /*
    |--------------------------------------------------------------------------
    | Load daily progress
    |--------------------------------------------------------------------------
    */

    const days =
      await UserChallengeDailyProgress.find({
        userChallengeId:
          userChallenge._id,
      })
        .sort({
          dayNumber: 1,
        })
        .lean();

    console.log(
      '\nDaily Progress:'
    );

    console.table(
      days.map((day) => ({
        dayNumber:
          day.dayNumber,

        status:
          day.status,

        completedTaskCount:
          day.completedTaskCount,

        totalTaskCount:
          day.totalTaskCount,

        date:
          day.date,
      }))
    );

    /*
    |--------------------------------------------------------------------------
    | Assertions
    |--------------------------------------------------------------------------
    */

    if (
      current.currentDay !== 2
    ) {
      throw new Error(
        `Expected Day 2 but got Day ${current.currentDay}`
      );
    }

    const day1 =
      days.find(
        (day) =>
          day.dayNumber === 1
      );

    const day2 =
      days.find(
        (day) =>
          day.dayNumber === 2
      );

    if (!day1) {
      throw new Error(
        'Day 1 progress record not found'
      );
    }

    if (!day2) {
      throw new Error(
        'Day 2 progress record not found'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Expected Day 1
    |--------------------------------------------------------------------------
    */

    if (
      day1.status !==
      'completed'
    ) {
      throw new Error(
        `Expected Day 1 completed, got ${day1.status}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Expected Day 2
    |--------------------------------------------------------------------------
    */

    if (
      day2.status !==
      'pending'
    ) {
      throw new Error(
        `Expected Day 2 pending, got ${day2.status}`
      );
    }

    console.log(
      '\n✅ Day 1 is completed'
    );

    console.log(
      '✅ Current simulated day is Day 2'
    );

    console.log(
      '✅ Day 2 is still pending'
    );

    console.log(
      '\n========================================'
    );

    console.log(
      '🎯 DAY 2 SIMULATION PASSED'
    );

    console.log(
      '========================================\n'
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
      '🔌 MongoDB disconnected'
    );
  }
};

run();