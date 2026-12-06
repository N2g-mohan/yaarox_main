import mongoose from 'mongoose';
import dotenv from 'dotenv';

import UserChallenge from '../models/UserChallenge.js';
import {
  markMissedDays,
} from '../services/challengeDailyProgressService.js';

dotenv.config();

const MONGODB_URI = process.env.MONGODB_URI;

const USER_ID = '6a917061fcca9b3265a41563';
const CHALLENGE_ID = '6a9418110726800e823cdbdd';

const test = async () => {
  try {
    await mongoose.connect(MONGODB_URI);

    console.log('✅ MongoDB connected');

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

    /*
    |--------------------------------------------------------------------------
    | Simulate Day 3
    |--------------------------------------------------------------------------
    |
    | Day 1 = completed
    | Day 2 = intentionally skipped
    | Day 3 = current day
    |
    */

    const simulatedDay3 = new Date(
      userChallenge.joinedAt
    );

    simulatedDay3.setUTCDate(
      simulatedDay3.getUTCDate() + 2
    );

    const result =
      await markMissedDays(
        USER_ID,
        CHALLENGE_ID,
        simulatedDay3
      );

    console.log('\n================================');
    console.log('🧪 Missed Day Test');
    console.log('================================');

    console.log(
      'Simulated date:',
      simulatedDay3.toISOString()
    );

    console.log(
      'Marked missed:',
      result.markedMissed
    );

    console.log('================================\n');
  } catch (error) {
    console.error(
      '❌ Missed day test failed:',
      error
    );

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();
  }
};

test();