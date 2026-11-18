import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import UserChallengeTask from '../models/UserChallengeTask.js';

/*
|--------------------------------------------------------------------------
| Constants
|--------------------------------------------------------------------------
*/

const TOTAL_DAYS = 7;
const DAY_IN_MS = 24 * 60 * 60 * 1000;

/*
|--------------------------------------------------------------------------
| Date Helpers
|--------------------------------------------------------------------------
*/

const getStartOfDayUTC = (date = new Date()) => {
  const value = new Date(date);

  value.setUTCHours(0, 0, 0, 0);

  return value;
};

const getDayNumber = (
  joinedAt,
  currentDate = new Date()
) => {
  const start = getStartOfDayUTC(joinedAt);
  const current = getStartOfDayUTC(currentDate);

  const diffMs =
    current.getTime() - start.getTime();

  return (
    Math.floor(diffMs / DAY_IN_MS) + 1
  );
};

/*
|--------------------------------------------------------------------------
| Validate ObjectId
|--------------------------------------------------------------------------
*/

const validateChallengeId = (challengeId) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      challengeId
    )
  ) {
    throw new Error('Invalid challenge ID');
  }
};

/*
|--------------------------------------------------------------------------
| Validate Seven-Day Challenge
|--------------------------------------------------------------------------
*/

const getValidSevenDayChallenge = async (
  userId,
  challengeId
) => {
  validateChallengeId(challengeId);

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    );

  if (!challenge) {
    throw new Error('Challenge not found');
  }

  if (
    challenge.duration !== TOTAL_DAYS ||
    challenge.durationUnit !== 'days'
  ) {
    throw new Error(
      'This is not a 7-day challenge'
    );
  }

  const userChallenge =
    await UserChallenge.findOne({
      userId,
      challengeId,
    });

  if (!userChallenge) {
    throw new Error(
      'You have not joined this challenge'
    );
  }

  return {
    challenge,
    userChallenge,
  };
};

/*
|--------------------------------------------------------------------------
| Validate Challenge Window
|--------------------------------------------------------------------------
*/

const validateChallengeWindow = (
  userChallenge,
  currentDate = new Date()
) => {
  if (
    userChallenge.status ===
    'abandoned'
  ) {
    throw new Error(
      'This challenge has been abandoned'
    );
  }

  if (
    userChallenge.status ===
    'expired'
  ) {
    throw new Error(
      'This challenge has expired'
    );
  }

  if (
    userChallenge.status ===
    'completed'
  ) {
    throw new Error(
      'This challenge has already been completed'
    );
  }

  if (
    userChallenge.expiresAt &&
    new Date(currentDate) >
      new Date(userChallenge.expiresAt)
  ) {
    throw new Error(
      'The challenge completion window has expired'
    );
  }
};

/*
|--------------------------------------------------------------------------
| Get Current Day Progress
|--------------------------------------------------------------------------
*/

export const getCurrentDayProgress =
  async (
    userId,
    challengeId,
    currentDate = new Date()
  ) => {
    const {
      challenge,
      userChallenge,
    } =
      await getValidSevenDayChallenge(
        userId,
        challengeId
      );

    validateChallengeWindow(
      userChallenge,
      currentDate
    );

    const calculatedDay =
      getDayNumber(
        userChallenge.joinedAt,
        currentDate
      );

    /*
    |--------------------------------------------------------------------------
    | Challenge is limited to seven days
    |--------------------------------------------------------------------------
    */

    if (calculatedDay > TOTAL_DAYS) {
      throw new Error(
        'The 7-day challenge period has ended'
      );
    }

    if (calculatedDay < 1) {
      throw new Error(
        'Invalid challenge day'
      );
    }

    const dayNumber = calculatedDay;

    /*
    |--------------------------------------------------------------------------
    | Calculate date for current day
    |--------------------------------------------------------------------------
    */

    const date =
      getStartOfDayUTC(
        userChallenge.joinedAt
      );

    date.setUTCDate(
      date.getUTCDate() +
        dayNumber -
        1
    );

    /*
    |--------------------------------------------------------------------------
    | Find existing daily progress
    |--------------------------------------------------------------------------
    */

    let dailyProgress =
      await UserChallengeDailyProgress.findOne(
        {
          userChallengeId:
            userChallenge._id,
          dayNumber,
        }
      );

    /*
    |--------------------------------------------------------------------------
    | Create current day record
    |--------------------------------------------------------------------------
    */

    if (!dailyProgress) {
      dailyProgress =
        await UserChallengeDailyProgress.create(
          {
            userChallengeId:
              userChallenge._id,

            userId,

            challengeId,

            dayNumber,

            date,

            status: 'pending',

            completedTaskCount: 0,

            totalTaskCount:
              userChallenge.totalTaskCount,

            completedAt: null,
          }
        );
    }

    return {
      challenge,
      userChallenge,
      dailyProgress,
    };
  };

/*
|--------------------------------------------------------------------------
| Complete Current Day
|--------------------------------------------------------------------------
*/

export const completeCurrentDay =
  async (
    userId,
    challengeId,
    currentDate = new Date()
  ) => {
    const {
      challenge,
      userChallenge,
      dailyProgress,
    } =
      await getCurrentDayProgress(
        userId,
        challengeId,
        currentDate
      );

    /*
    |--------------------------------------------------------------------------
    | Already completed
    |--------------------------------------------------------------------------
    */

    if (
      dailyProgress.status ===
      'completed'
    ) {
      return {
        alreadyCompleted: true,
        challenge,
        userChallenge,
        dailyProgress,
      };
    }

    /*
    |--------------------------------------------------------------------------
    | Missed day cannot be completed
    |--------------------------------------------------------------------------
    */

    if (
      dailyProgress.status ===
      'missed'
    ) {
      throw new Error(
        'This challenge day has already been missed'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Complete current day
    |--------------------------------------------------------------------------
    */

    dailyProgress.status =
      'completed';

    dailyProgress.completedAt =
      new Date(currentDate);

    dailyProgress.completedTaskCount =
      dailyProgress.totalTaskCount;

    await dailyProgress.save();

    return {
      alreadyCompleted: false,
      challenge,
      userChallenge,
      dailyProgress,
    };
  };

/*
|--------------------------------------------------------------------------
| Mark Missed Days
|--------------------------------------------------------------------------
*/

export const markMissedDays =
  async (
    userId,
    challengeId,
    currentDate = new Date()
  ) => {
    const {
      challenge,
      userChallenge,
    } =
      await getValidSevenDayChallenge(
        userId,
        challengeId
      );

    /*
    |--------------------------------------------------------------------------
    | Do not process completed/abandoned challenges
    |--------------------------------------------------------------------------
    */

    if (
      userChallenge.status ===
      'completed'
    ) {
      return {
        markedMissed: 0,
        challenge,
        userChallenge,
      };
    }

    if (
      userChallenge.status ===
      'abandoned'
    ) {
      return {
        markedMissed: 0,
        challenge,
        userChallenge,
      };
    }

    const currentDay =
      getDayNumber(
        userChallenge.joinedAt,
        currentDate
      );

    /*
    |--------------------------------------------------------------------------
    | No previous day exists
    |--------------------------------------------------------------------------
    */

    if (currentDay <= 1) {
      return {
        markedMissed: 0,
        challenge,
        userChallenge,
      };
    }

    /*
    |--------------------------------------------------------------------------
    | Only previous days can be missed
    |--------------------------------------------------------------------------
    */

    const dayLimit = Math.min(
      currentDay - 1,
      TOTAL_DAYS
    );

    let markedMissed = 0;

    for (
      let dayNumber = 1;
      dayNumber <= dayLimit;
      dayNumber++
    ) {
      const date =
        getStartOfDayUTC(
          userChallenge.joinedAt
        );

      date.setUTCDate(
        date.getUTCDate() +
          dayNumber -
          1
      );

      const dailyProgress =
        await UserChallengeDailyProgress.findOne(
          {
            userChallengeId:
              userChallenge._id,
            dayNumber,
          }
        );

      /*
      |--------------------------------------------------------------------------
      | Missing record → create missed
      |--------------------------------------------------------------------------
      */

      if (!dailyProgress) {
        await UserChallengeDailyProgress.create(
          {
            userChallengeId:
              userChallenge._id,

            userId,

            challengeId,

            dayNumber,

            date,

            status: 'missed',

            completedTaskCount: 0,

            totalTaskCount:
              userChallenge.totalTaskCount,

            completedAt: null,
          }
        );

        markedMissed++;

        continue;
      }

      /*
      |--------------------------------------------------------------------------
      | Pending → missed
      |--------------------------------------------------------------------------
      */

      if (
        dailyProgress.status ===
        'pending'
      ) {
        dailyProgress.status =
          'missed';

        await dailyProgress.save();

        markedMissed++;
      }
    }

    return {
      markedMissed,
      challenge,
      userChallenge,
    };
  };

/*
|--------------------------------------------------------------------------
| Get Seven-Day Progress
|--------------------------------------------------------------------------
*/

export const getSevenDayProgress =
  async (
    userId,
    challengeId,
    currentDate = new Date()
  ) => {
    const {
      challenge,
      userChallenge,
    } =
      await getValidSevenDayChallenge(
        userId,
        challengeId
      );

    /*
    |--------------------------------------------------------------------------
    | Mark previous pending days as missed
    |--------------------------------------------------------------------------
    */

    await markMissedDays(
      userId,
      challengeId,
      currentDate
    );

    /*
    |--------------------------------------------------------------------------
    | Fetch daily records
    |--------------------------------------------------------------------------
    */

    const days =
      await UserChallengeDailyProgress
        .find({
          userChallengeId:
            userChallenge._id,
        })
        .sort({
          dayNumber: 1,
        })
        .lean();

    const completedDays =
      days.filter(
        (day) =>
          day.status ===
          'completed'
      ).length;

    const missedDays =
      days.filter(
        (day) =>
          day.status === 'missed'
      ).length;

    const pendingDays =
      days.filter(
        (day) =>
          day.status === 'pending'
      ).length;

    const calculatedCurrentDay =
      getDayNumber(
        userChallenge.joinedAt,
        currentDate
      );

    const currentDay = Math.min(
      Math.max(
        calculatedCurrentDay,
        1
      ),
      TOTAL_DAYS
    );

    /*
    |--------------------------------------------------------------------------
    | Seven-Day Completion Eligibility
    |--------------------------------------------------------------------------
    */

    const allDaysCompleted =
      completedDays === TOTAL_DAYS;

    const challengeWindowExpired =
      userChallenge.expiresAt &&
      new Date(currentDate) >
        new Date(userChallenge.expiresAt);

    const eligibleForCompletion =
      allDaysCompleted &&
      !challengeWindowExpired;

    return {
      challenge,
      userChallenge,
      currentDay,
      totalDays: TOTAL_DAYS,
      completedDays,
      missedDays,
      pendingDays,
      allDaysCompleted,
      challengeWindowExpired:
        Boolean(challengeWindowExpired),
      eligibleForCompletion,
      days,
    };
  };

/*
|--------------------------------------------------------------------------
| Get Completion Status
|--------------------------------------------------------------------------
|
| This function does NOT complete the challenge.
| It only checks whether all seven days are completed.
|
*/

export const getSevenDayCompletionStatus =
  async (
    userId,
    challengeId,
    currentDate = new Date()
  ) => {
    const progress =
      await getSevenDayProgress(
        userId,
        challengeId,
        currentDate
      );

    return {
      challengeId,
      userChallengeId:
        progress.userChallenge._id,

      totalDays:
        progress.totalDays,

      completedDays:
        progress.completedDays,

      missedDays:
        progress.missedDays,

      pendingDays:
        progress.pendingDays,

      eligibleForCompletion:
        progress.eligibleForCompletion,

      challengeWindowExpired:
        progress.challengeWindowExpired,
    };
  };

/*
|--------------------------------------------------------------------------
| Sync 7-Day Daily Progress From Challenge Task
|--------------------------------------------------------------------------
|
| This does NOT issue rewards.
| Reward processing remains inside the existing Reward Engine.
|
*/

export const syncSevenDayDailyProgress = async ({
  userId,
  userChallengeId,
  challengeId,
  session,
}) => {
  if (!userId) {
    throw new Error('User ID is required');
  }

  if (!userChallengeId) {
    throw new Error(
      'User challenge ID is required'
    );
  }

  if (!challengeId) {
    throw new Error(
      'Challenge ID is required'
    );
  }

  if (!session) {
    throw new Error(
      'Database session is required'
    );
  }

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    )
      .select(
        'duration durationUnit'
      )
      .session(session)
      .lean();

  if (!challenge) {
    throw new Error(
      'Challenge not found'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Only 7-day challenges use daily progress
  |--------------------------------------------------------------------------
  */

  if (
    challenge.duration !== 7 ||
    challenge.durationUnit !== 'days'
  ) {
    return null;
  }

  const userChallenge =
    await UserChallenge.findOne({
      _id: userChallengeId,
      userId,
      challengeId,
    })
      .session(session);

  if (!userChallenge) {
    throw new Error(
      'User challenge not found'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Calculate current challenge day
  |--------------------------------------------------------------------------
  */

  const now = new Date();

  const joined =
    getStartOfDayUTC(
      userChallenge.joinedAt
    );

  const current =
    getStartOfDayUTC(now);

  const diffMs =
    current.getTime() -
    joined.getTime();

  const currentDay =
    Math.floor(
      diffMs / DAY_IN_MS
    ) + 1;

  if (
    currentDay < 1 ||
    currentDay > TOTAL_DAYS
  ) {
    return null;
  }

  /*
  |--------------------------------------------------------------------------
  | Current day's date
  |--------------------------------------------------------------------------
  */

  const dayDate =
    getStartOfDayUTC(
      userChallenge.joinedAt
    );

  dayDate.setUTCDate(
    dayDate.getUTCDate() +
      currentDay -
      1
  );

  /*
  |--------------------------------------------------------------------------
  | Get or create today's progress
  |--------------------------------------------------------------------------
  */

  let dailyProgress =
    await UserChallengeDailyProgress.findOne(
      {
        userChallengeId,
        dayNumber: currentDay,
      }
    ).session(session);

  if (!dailyProgress) {
    dailyProgress =
      new UserChallengeDailyProgress({
        userChallengeId,

        userId,

        challengeId,

        dayNumber: currentDay,

        date: dayDate,

        status: 'pending',

        completedTaskCount: 0,

        totalTaskCount:
          userChallenge.totalTaskCount,

        completedAt: null,
      });
  }

  /*
  |--------------------------------------------------------------------------
  | Count completed user tasks
  |--------------------------------------------------------------------------
  */

  const completedTaskCount =
    await UserChallengeTask.countDocuments({
      userChallengeId,
      status: 'completed',
    }).session(session);

  const totalTaskCount =
    await UserChallengeTask.countDocuments({
      userChallengeId,
    }).session(session);

  dailyProgress.completedTaskCount =
    Math.min(
      completedTaskCount,
      totalTaskCount
    );

  dailyProgress.totalTaskCount =
    totalTaskCount;

  /*
  |--------------------------------------------------------------------------
  | Current day becomes completed only
  | when all challenge tasks are completed.
  |--------------------------------------------------------------------------
  */

  if (
    totalTaskCount > 0 &&
    completedTaskCount >=
      totalTaskCount
  ) {
    dailyProgress.status =
      'completed';

    dailyProgress.completedAt =
      dailyProgress.completedAt ||
      now;
  } else if (
    dailyProgress.status !==
    'missed'
  ) {
    dailyProgress.status =
      'pending';

    dailyProgress.completedAt =
      null;
  }

  await dailyProgress.save({
    session,
  });

  return dailyProgress;
};