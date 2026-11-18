import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

/*
|--------------------------------------------------------------------------
| Constants
|--------------------------------------------------------------------------
*/

const DEFAULT_LIMIT = 20;
const MAX_LIMIT = 20;

const PARTICIPANT_STATUSES = [
  'joined',
  'in_progress',
  'completed',
  'expired',
];

/*
|--------------------------------------------------------------------------
| Validation
|--------------------------------------------------------------------------
*/

const validateObjectId = (value, fieldName) => {
  if (!mongoose.Types.ObjectId.isValid(value)) {
    throw new Error(`Invalid ${fieldName}`);
  }
};

const normalizeLimit = (limit) => {
  const parsed = Number(limit);

  if (!Number.isFinite(parsed)) {
    return DEFAULT_LIMIT;
  }

  return Math.min(
    Math.max(Math.trunc(parsed), 1),
    MAX_LIMIT
  );
};

/*
|--------------------------------------------------------------------------
| Get Challenge
|--------------------------------------------------------------------------
*/

const getChallenge = async (challengeId) => {
  validateObjectId(challengeId, 'challenge ID');

  const challenge =
    await ChallengeTemplate.findById(challengeId)
      .select(
        '_id title category description difficulty type status duration durationUnit startAt endAt totalRoxReward totalXpReward'
      )
      .lean();

  if (!challenge) {
    throw new Error('Challenge not found');
  }

  return challenge;
};

/*
|--------------------------------------------------------------------------
| Get Participants
|--------------------------------------------------------------------------
|
| We intentionally fetch all participants before ranking.
|
| Why?
| Ranking must be calculated from complete participant data.
| Applying MongoDB limit before calculating ranking could produce
| incorrect results.
|
*/

const getParticipants = async (challengeId) => {
  return UserChallenge.find({
    challengeId,
    status: {
      $in: PARTICIPANT_STATUSES,
    },
  })
    .select(
      '_id userId challengeId status joinedAt completedAt totalRoxEarned totalXpEarned completedTaskCount totalTaskCount'
    )
    .populate(
      'userId',
      'name username profilePicture avatar'
    )
    .sort({
      joinedAt: 1,
      _id: 1,
    })
    .lean();
};

/*
|--------------------------------------------------------------------------
| Get Daily Progress In One Query
|--------------------------------------------------------------------------
|
| Existing 7-day implementation performs one query per participant.
| That creates an N+1 query pattern.
|
| Here we fetch all progress records for the challenge once and
| group them in memory.
|
*/

const getDailyProgressMap = async (challengeId) => {
  const progress =
    await UserChallengeDailyProgress.find({
      challengeId,
    })
      .select(
        'userChallengeId userId dayNumber status completedAt'
      )
      .lean();

  const progressMap = new Map();

  for (const record of progress) {
    const key = String(record.userChallengeId);

    let entry = progressMap.get(key);

    if (!entry) {
      entry = {
        completedDays: 0,
        missedDays: 0,
        pendingDays: 0,
      };

      progressMap.set(key, entry);
    }

    if (record.status === 'completed') {
      entry.completedDays += 1;
    } else if (record.status === 'missed') {
      entry.missedDays += 1;
    } else if (record.status === 'pending') {
      entry.pendingDays += 1;
    }
  }

  return progressMap;
};

/*
|--------------------------------------------------------------------------
| Resolve Total Days
|--------------------------------------------------------------------------
|
| Daily challenges already use duration + durationUnit.
|
| For non-day challenges, daily progress may not exist.
| In that case the leaderboard still returns participant-level
| task/reward information without inventing daily metrics.
|
*/

const resolveTotalDays = (challenge) => {
  if (!challenge) {
    return null;
  }

  if (
    challenge.durationUnit === 'days'
  ) {
    return Number.isInteger(
      challenge.duration
    ) &&
      challenge.duration > 0
      ? challenge.duration
      : null;
  }

  if (
    challenge.durationUnit === 'monthly'
  ) {
    return 30;
  }

  return null;
};

/*
|--------------------------------------------------------------------------
| Build Participant Entry
|--------------------------------------------------------------------------
*/

const buildParticipantEntry = (
  participant,
  progress,
  totalDays
) => {
  const completedDays =
    progress?.completedDays || 0;

  const missedDays =
    progress?.missedDays || 0;

  const pendingDays =
    progress?.pendingDays || 0;

  const completionPercentage =
    totalDays && totalDays > 0
      ? Math.min(
          100,
          Math.round(
            (completedDays / totalDays) * 100
          )
        )
      : participant.totalTaskCount > 0
        ? Math.min(
            100,
            Math.round(
              (participant.completedTaskCount /
                participant.totalTaskCount) *
                100
            )
          )
        : 0;

  return {
    userChallengeId: participant._id,

    user: participant.userId,

    status: participant.status,

    joinedAt: participant.joinedAt,

    completedAt:
      participant.completedAt || null,

    completedDays,

    missedDays,

    pendingDays,

    totalDays,

    completedTaskCount:
      participant.completedTaskCount || 0,

    totalTaskCount:
      participant.totalTaskCount || 0,

    totalRoxEarned:
      Number(participant.totalRoxEarned) || 0,

    totalXpEarned:
      Number(participant.totalXpEarned) || 0,

    completionPercentage,
  };
};

/*
|--------------------------------------------------------------------------
| Ranking Comparator
|--------------------------------------------------------------------------
|
| Primary:
|   completed days DESC
|
| Secondary:
|   missed days ASC
|
| Tertiary:
|   completion percentage DESC
|
| Final deterministic tie-breaker:
|   joinedAt ASC
|
| Last-resort deterministic tie-breaker:
|   userChallengeId ASC
|
*/

const compareLeaderboardEntries = (a, b) => {
  if (b.completedDays !== a.completedDays) {
    return (
      b.completedDays -
      a.completedDays
    );
  }

  if (a.missedDays !== b.missedDays) {
    return (
      a.missedDays -
      b.missedDays
    );
  }

  if (
    b.completionPercentage !==
    a.completionPercentage
  ) {
    return (
      b.completionPercentage -
      a.completionPercentage
    );
  }

  const joinedAtDifference =
    new Date(a.joinedAt).getTime() -
    new Date(b.joinedAt).getTime();

  if (joinedAtDifference !== 0) {
    return joinedAtDifference;
  }

  return String(a.userChallengeId).localeCompare(
    String(b.userChallengeId)
  );
};

/*
|--------------------------------------------------------------------------
| Get Challenge Leaderboard
|--------------------------------------------------------------------------
*/

export const getLeaderboard = async (
  challengeId,
  limit = DEFAULT_LIMIT
) => {
  const challenge =
    await getChallenge(challengeId);

  const safeLimit =
    normalizeLimit(limit);

  const [
    participants,
    progressMap,
  ] = await Promise.all([
    getParticipants(challengeId),
    getDailyProgressMap(challengeId),
  ]);

  const totalDays =
    resolveTotalDays(challenge);

  const leaderboard =
    participants.map((participant) => {
      const progress =
        progressMap.get(
          String(participant._id)
        );

      return buildParticipantEntry(
        participant,
        progress,
        totalDays
      );
    });

  /*
  |--------------------------------------------------------------------------
  | Deterministic ranking
  |--------------------------------------------------------------------------
  */

  leaderboard.sort(
    compareLeaderboardEntries
  );

  /*
  |--------------------------------------------------------------------------
  | Assign rank BEFORE display limit
  |--------------------------------------------------------------------------
  |
  | Rank must represent the user's actual position among all participants,
  | not merely their position inside the returned first 20 entries.
  |
  */

  const rankedLeaderboard =
    leaderboard.map(
      (entry, index) => ({
        rank: index + 1,
        ...entry,
      })
    );

  return {
    challenge,

    totalParticipants:
      rankedLeaderboard.length,

    leaderboard:
      rankedLeaderboard.slice(
        0,
        safeLimit
      ),
  };
};

/*
|--------------------------------------------------------------------------
| Get User Rank
|--------------------------------------------------------------------------
*/

export const getUserRank = async (
  userId,
  challengeId
) => {
  validateObjectId(
    userId,
    'user ID'
  );

  const result =
    await getFullLeaderboard(
      challengeId
    );

  const userEntry =
    result.leaderboard.find(
      (entry) =>
        String(entry.user?._id) ===
        String(userId)
    );

  if (!userEntry) {
    throw new Error(
      'User is not participating in this challenge'
    );
  }

  return {
    challengeId,

    userChallengeId:
      userEntry.userChallengeId,

    rank:
      userEntry.rank,

    totalParticipants:
      result.totalParticipants,

    completedDays:
      userEntry.completedDays,

    missedDays:
      userEntry.missedDays,

    pendingDays:
      userEntry.pendingDays,

    totalDays:
      userEntry.totalDays,

    completionPercentage:
      userEntry.completionPercentage,

    completedTaskCount:
      userEntry.completedTaskCount,

    totalTaskCount:
      userEntry.totalTaskCount,

    totalRoxEarned:
      userEntry.totalRoxEarned,

    totalXpEarned:
      userEntry.totalXpEarned,
  };
};

/*
|--------------------------------------------------------------------------
| Get Full Ranking
|--------------------------------------------------------------------------
|
| Internal service use.
| Not exposed directly by controller.
|
*/

export const getFullLeaderboard = async (
  challengeId
) => {
  const challenge =
    await getChallenge(challengeId);

  const [
    participants,
    progressMap,
  ] = await Promise.all([
    getParticipants(challengeId),
    getDailyProgressMap(challengeId),
  ]);

  const totalDays =
    resolveTotalDays(challenge);

  const leaderboard =
    participants
      .map((participant) => {
        const progress =
          progressMap.get(
            String(participant._id)
          );

        return buildParticipantEntry(
          participant,
          progress,
          totalDays
        );
      })
      .sort(compareLeaderboardEntries)
      .map((entry, index) => ({
        rank: index + 1,
        ...entry,
      }));

  return {
    challenge,
    totalParticipants:
      leaderboard.length,
    leaderboard,
  };
};