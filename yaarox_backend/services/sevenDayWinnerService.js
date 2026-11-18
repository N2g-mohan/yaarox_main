import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';

import {
  getSevenDayLeaderboard,
} from './sevenDayLeaderboardService.js';

const TOTAL_DAYS = 7;

/*
|--------------------------------------------------------------------------
| Validate Challenge
|--------------------------------------------------------------------------
*/

const getSevenDayChallenge = async (
  challengeId
) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      challengeId
    )
  ) {
    throw new Error(
      'Invalid challenge ID'
    );
  }

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    );

  if (!challenge) {
    throw new Error(
      'Challenge not found'
    );
  }

  if (
    challenge.duration !== TOTAL_DAYS ||
    challenge.durationUnit !== 'days'
  ) {
    throw new Error(
      'This is not a 7-day challenge'
    );
  }

  return challenge;
};

/*
|--------------------------------------------------------------------------
| Select Winner
|--------------------------------------------------------------------------
|
| Winner is selected from the existing
| deterministic leaderboard ordering.
|
| The challenge must have a participant
| who completed all 7 days.
|
*/

export const selectSevenDayWinner =
  async (challengeId) => {
    const challenge =
      await getSevenDayChallenge(
        challengeId
      );

    const leaderboard =
      await getSevenDayLeaderboard(
        challengeId,
        100
      );

    if (
      !leaderboard.leaderboard.length
    ) {
      return {
        hasWinner: false,
        winner: null,
        challenge,
        message:
          'No participants found',
      };
    }

    /*
    |--------------------------------------------------------------------------
    | Only a participant with all 7 days
    | completed can become the winner.
    |--------------------------------------------------------------------------
    */

    const winner =
      leaderboard.leaderboard.find(
        (entry) =>
          entry.completedDays ===
          TOTAL_DAYS
      );

    if (!winner) {
      return {
        hasWinner: false,
        winner: null,
        challenge,
        message:
          'No participant has completed all 7 days',
      };
    }

    return {
      hasWinner: true,
      winner,
      challenge,
      message:
        '7-day challenge winner selected successfully',
    };
  };

/*
|--------------------------------------------------------------------------
| Get Winner Details
|--------------------------------------------------------------------------
*/

export const getSevenDayWinner =
  async (challengeId) => {
    const result =
      await selectSevenDayWinner(
        challengeId
      );

    return {
      challengeId:
        challengeId,

      hasWinner:
        result.hasWinner,

      winner:
        result.winner,

      message:
        result.message,
    };
  };