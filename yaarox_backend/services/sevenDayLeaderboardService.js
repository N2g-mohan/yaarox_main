import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

const TOTAL_DAYS = 7;

const getStartOfDayUTC = (date = new Date()) => {
  const value = new Date(date);
  value.setUTCHours(0, 0, 0, 0);
  return value;
};

const validateChallengeId = (challengeId) => {
  if (!mongoose.Types.ObjectId.isValid(challengeId)) {
    throw new Error('Invalid challenge ID');
  }
};

const getSevenDayChallenge = async (challengeId) => {
  validateChallengeId(challengeId);

  const challenge = await ChallengeTemplate.findById(
    challengeId
  ).lean();

  if (!challenge) {
    throw new Error('Challenge not found');
  }

  if (
    challenge.duration !== TOTAL_DAYS ||
    challenge.durationUnit !== 'days'
  ) {
    throw new Error('This is not a 7-day challenge');
  }

  return challenge;
};

/*
|--------------------------------------------------------------------------
| Get Leaderboard
|--------------------------------------------------------------------------
|
| Ranking is derived from:
|
| 1. completed days DESC
| 2. missed days ASC
| 3. joinedAt ASC
|
| No artificial score is stored.
|
*/

export const getSevenDayLeaderboard = async (
  challengeId,
  limit = 50
) => {
  const challenge =
    await getSevenDayChallenge(challengeId);

  const safeLimit = Math.min(
    Math.max(Number(limit) || 50, 1),
    100
  );

  const participants =
    await UserChallenge.find({
      challengeId,
      status: {
        $in: [
          'joined',
          'in_progress',
          'completed',
          'expired',
        ],
      },
    })
      .populate(
        'userId',
        'name username profilePicture avatar'
      )
      .lean();

  const leaderboard = [];

  for (const participant of participants) {
    const dailyProgress =
      await UserChallengeDailyProgress.find({
        userChallengeId: participant._id,
      })
        .select(
          'dayNumber status completedAt'
        )
        .lean();

    const completedDays =
      dailyProgress.filter(
        (day) =>
          day.status === 'completed'
      ).length;

    const missedDays =
      dailyProgress.filter(
        (day) =>
          day.status === 'missed'
      ).length;

    leaderboard.push({
      userChallengeId: participant._id,
      user: participant.userId,
      status: participant.status,
      joinedAt: participant.joinedAt,
      completedDays,
      missedDays,
      totalDays: TOTAL_DAYS,
      completionPercentage:
        Math.round(
          (completedDays / TOTAL_DAYS) *
            100
        ),
    });
  }

  leaderboard.sort((a, b) => {
    if (
      b.completedDays !==
      a.completedDays
    ) {
      return (
        b.completedDays -
        a.completedDays
      );
    }

    if (
      a.missedDays !==
      b.missedDays
    ) {
      return (
        a.missedDays -
        b.missedDays
      );
    }

    return (
      new Date(a.joinedAt) -
      new Date(b.joinedAt)
    );
  });

  const rankedLeaderboard =
    leaderboard
      .slice(0, safeLimit)
      .map((entry, index) => ({
        rank: index + 1,
        ...entry,
      }));

  return {
    challenge,
    totalParticipants:
      leaderboard.length,
    leaderboard: rankedLeaderboard,
  };
};

/*
|--------------------------------------------------------------------------
| Get User Rank
|--------------------------------------------------------------------------
*/

export const getUserSevenDayRank =
  async (
    userId,
    challengeId
  ) => {
    const result =
      await getSevenDayLeaderboard(
        challengeId,
        100
      );

    const userEntry =
      result.leaderboard.find(
        (entry) =>
          String(
            entry.user?._id
          ) === String(userId)
      );

    if (!userEntry) {
      throw new Error(
        'User is not participating in this challenge'
      );
    }

    return {
      challengeId,
      rank: userEntry.rank,
      totalParticipants:
        result.totalParticipants,
      completedDays:
        userEntry.completedDays,
      missedDays:
        userEntry.missedDays,
      completionPercentage:
        userEntry.completionPercentage,
    };
  };