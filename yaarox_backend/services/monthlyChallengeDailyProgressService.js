import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

/*
|--------------------------------------------------------------------------
| Constants
|--------------------------------------------------------------------------
*/

const MAX_MONTHLY_DAYS = 30;

/*
|--------------------------------------------------------------------------
| Date Helpers
|--------------------------------------------------------------------------
*/

/**
 * Normalize a date to UTC midnight.
 *
 * MongoDB Date is UTC based, therefore Monthly day calculations
 * are deliberately performed using UTC calendar dates.
 */
const startOfUTCDay = (date) => {
  const value = new Date(date);

  if (Number.isNaN(value.getTime())) {
    throw new Error('Invalid date');
  }

  value.setUTCHours(0, 0, 0, 0);

  return value;
};

/**
 * Difference between two UTC calendar dates.
 */
const diffCalendarDays = (startDate, endDate) => {
  const start = startOfUTCDay(startDate);
  const end = startOfUTCDay(endDate);

  return Math.floor(
    (end.getTime() - start.getTime()) /
      (24 * 60 * 60 * 1000)
  );
};

/**
 * Add calendar months without converting Monthly challenges
 * into an artificial fixed 30-day duration.
 *
 * Example:
 * Jan 31 + 1 month => Feb 28/29
 */
const addCalendarMonths = (date, months) => {
  const original = new Date(date);

  if (Number.isNaN(original.getTime())) {
    throw new Error('Invalid date');
  }

  const year = original.getUTCFullYear();
  const month = original.getUTCMonth();
  const day = original.getUTCDate();

  const targetMonthIndex = month + months;

  const targetYear =
    year + Math.floor(targetMonthIndex / 12);

  const normalizedMonth =
    ((targetMonthIndex % 12) + 12) % 12;

  const lastDayOfTargetMonth =
    new Date(
      Date.UTC(
        targetYear,
        normalizedMonth + 1,
        0
      )
    ).getUTCDate();

  const safeDay = Math.min(
    day,
    lastDayOfTargetMonth
  );

  return new Date(
    Date.UTC(
      targetYear,
      normalizedMonth,
      safeDay,
      original.getUTCHours(),
      original.getUTCMinutes(),
      original.getUTCSeconds(),
      original.getUTCMilliseconds()
    )
  );
};

/*
|--------------------------------------------------------------------------
| Challenge Validation
|--------------------------------------------------------------------------
*/

const validateObjectId = (value, name) => {
  if (!mongoose.Types.ObjectId.isValid(value)) {
    throw new Error(`Invalid ${name}`);
  }
};

const getMonthlyChallenge = async (
  challengeId,
  session = null
) => {
  validateObjectId(challengeId, 'challenge ID');

  let query = ChallengeTemplate.findById(
    challengeId
  );

  if (session) {
    query = query.session(session);
  }

  const challenge = await query;

  if (!challenge) {
    throw new Error('Challenge not found');
  }

  if (
    challenge.durationUnit !== 'monthly'
  ) {
    throw new Error(
      'This is not a monthly challenge'
    );
  }

  if (
    !Number.isInteger(challenge.duration) ||
    challenge.duration < 1
  ) {
    throw new Error(
      'Monthly challenge duration must be a positive integer'
    );
  }

  return challenge;
};

/*
|--------------------------------------------------------------------------
| Calculate Monthly Window
|--------------------------------------------------------------------------
*/

export const calculateMonthlyWindow = ({
  challenge,
  userChallenge,
}) => {
  const joinedAt =
    new Date(userChallenge.joinedAt);

  if (
    Number.isNaN(
      joinedAt.getTime()
    )
  ) {
    throw new Error(
      'Invalid challenge joinedAt date'
    );
  }

  let startAt;
  let endAt;

  /*
  |--------------------------------------------------------------------------
  | Monthly challenge starts from challenge window
  |--------------------------------------------------------------------------
  */

  if (challenge.startAt) {
    startAt =
      new Date(challenge.startAt);
  } else {
    startAt = joinedAt;
  }

  if (
    Number.isNaN(
      startAt.getTime()
    )
  ) {
    throw new Error(
      'Invalid monthly challenge start date'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Monthly challenge is ALWAYS exactly 30 days
  |--------------------------------------------------------------------------
  |
  | Explicit challenge.endAt is intentionally ignored for calculating
  | the monthly duration because product rule defines:
  |
  | 1 Monthly Challenge = exactly 30 days.
  |
  | This allows the challenge to start on any date.
  |
  |--------------------------------------------------------------------------
  */

  endAt =
    new Date(startAt);

  endAt.setUTCDate(
    endAt.getUTCDate() + 30
  );

  const totalDays =
    MAX_MONTHLY_DAYS;

  return {
    startAt,
    endAt,
    totalDays,
  };
};

/*
|--------------------------------------------------------------------------
| Current Day
|--------------------------------------------------------------------------
*/

export const getMonthlyCurrentDay = ({
  startAt,
  endAt,
  totalDays,
  now = new Date(),
}) => {
  const current = new Date(now);

  if (
    Number.isNaN(current.getTime())
  ) {
    throw new Error('Invalid current date');
  }

  /*
  |--------------------------------------------------------------------------
  | Before challenge
  |--------------------------------------------------------------------------
  */

  if (current < startAt) {
    return {
      state: 'not_started',
      currentDay: 0,
      totalDays,
    };
  }

  /*
  |--------------------------------------------------------------------------
  | After challenge
  |--------------------------------------------------------------------------
  */

  if (current >= endAt) {
    return {
      state: 'expired',
      currentDay: totalDays,
      totalDays,
    };
  }

  const startDay =
    startOfUTCDay(startAt);

  const currentDay =
    startOfUTCDay(current);

  const dayNumber =
    diffCalendarDays(
      startDay,
      currentDay
    ) + 1;

  return {
    state: 'active',
    currentDay: Math.min(
      Math.max(dayNumber, 1),
      totalDays
    ),
    totalDays,
  };
};

/*
|--------------------------------------------------------------------------
| Ensure Daily Records
|--------------------------------------------------------------------------
|
| Records are created only for days that are actually
| reachable in the challenge window.
|
| We do NOT trust a client-provided day number.
|--------------------------------------------------------------------------
*/
export const ensureMonthlyDailyProgress = async ({
  userChallenge,
  challenge,
  session = null,
}) => {
  const {
    startAt,
    endAt,
    totalDays,
  } = calculateMonthlyWindow({
    challenge,
    userChallenge,
  });

  /*
  |--------------------------------------------------------------------------
  | Get active tasks for this monthly challenge
  |--------------------------------------------------------------------------
  |
  | Monthly daily progress represents ONE DAY.
  | Therefore totalTaskCount must be the number
  | of active challenge tasks per day, NOT the
  | total number of UserChallengeTask records.
  |
  | Example:
  | 3 challenge tasks × 31 days = 93 UserChallengeTask
  |
  | But:
  | Day 1 totalTaskCount = 3
  | Day 2 totalTaskCount = 3
  | ...
  | Day 31 totalTaskCount = 3
  |
  |--------------------------------------------------------------------------
  */

  const totalTaskCount =
    await ChallengeTask.countDocuments({
      challengeId:
        challenge._id,

      isActive: true,
    }).session(session || null);

  if (totalTaskCount <= 0) {
    throw new Error(
      'Monthly challenge has no active tasks'
    );
  }

  const operations = [];

  for (
    let dayNumber = 1;
    dayNumber <= totalDays;
    dayNumber += 1
  ) {
    const date = new Date(
      startAt.getTime()
    );

    date.setUTCDate(
      date.getUTCDate() +
        (dayNumber - 1)
    );

    /*
    |--------------------------------------------------------------------------
    | Do not create a date outside challenge window.
    |--------------------------------------------------------------------------
    */

    if (date >= endAt) {
      break;
    }

    operations.push({
      updateOne: {
        filter: {
          userChallengeId:
            userChallenge._id,

          dayNumber,
        },

        update: {
          $setOnInsert: {
            userChallengeId:
              userChallenge._id,

            userId:
              userChallenge.userId,

            challengeId:
              userChallenge.challengeId,

            dayNumber,

            date,

            status:
              'pending',

            completedTaskCount:
              0,

            totalTaskCount,

            completedAt:
              null,
          },
        },

        upsert: true,
      },
    });
  }

  if (
    operations.length === 0
  ) {
    return [];
  }

  await UserChallengeDailyProgress.bulkWrite(
    operations,
    {
      session,
      ordered: false,
    }
  );

  return UserChallengeDailyProgress.find({
    userChallengeId:
      userChallenge._id,
  })
    .sort({
      dayNumber: 1,
    })
    .session(session || null)
    .lean();
};
/*
|--------------------------------------------------------------------------
| Sync Monthly Progress
|--------------------------------------------------------------------------
|
| Called by the server after a task verification.
|--------------------------------------------------------------------------
*/

export const syncMonthlyDailyProgress = async ({
  userId,
  userChallengeId,
  challengeId,
  session = null,
  now = new Date(),
}) => {
  /*
  |--------------------------------------------------------------------------
  | Load challenge + user challenge
  |--------------------------------------------------------------------------
  */

  let userChallengeQuery =
    UserChallenge.findOne({
      _id: userChallengeId,
      userId,
      challengeId,
    });

  let challengeQuery =
    ChallengeTemplate.findById(
      challengeId
    );

  if (session) {
    userChallengeQuery =
      userChallengeQuery.session(
        session
      );

    challengeQuery =
      challengeQuery.session(
        session
      );
  }

  const [
    userChallenge,
    challenge,
  ] = await Promise.all([
    userChallengeQuery,
    challengeQuery,
  ]);

  if (!userChallenge) {
    throw new Error(
      'User challenge not found'
    );
  }

  if (!challenge) {
    throw new Error(
      'Challenge template not found'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Monthly-only guard
  |--------------------------------------------------------------------------
  */

  if (
    challenge.durationUnit !==
    'monthly'
  ) {
    throw new Error(
      'This is not a monthly challenge'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Calculate monthly window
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
  | Calculate current day
  |--------------------------------------------------------------------------
  */

  const current =
    getMonthlyCurrentDay({
      startAt,
      endAt,
      totalDays,
      now,
    });

  /*
  |--------------------------------------------------------------------------
  | Challenge has not started
  |--------------------------------------------------------------------------
  */

  if (
    current.state ===
    'not_started'
  ) {
    return {
      currentDay: 0,
      totalDays,
      completedDays: 0,
      missedDays: 0,
      pendingDays: totalDays,
      challengeWindowExpired: false,
      allDaysCompleted: false,
      eligibleForCompletion: false,
      startAt,
      endAt,
      days: [],
    };
  }

  /*
  |--------------------------------------------------------------------------
  | Ensure all daily progress records
  |--------------------------------------------------------------------------
  */

  await ensureMonthlyDailyProgress({
    userChallenge,
    challenge,
    totalDays,
    session,
  });

  /*
  |--------------------------------------------------------------------------
  | Effective current day
  |--------------------------------------------------------------------------
  */

  const effectiveCurrentDay =
    current.state === 'expired'
      ? totalDays
      : current.currentDay;

  /*
  |--------------------------------------------------------------------------
  | Mark previous incomplete days as MISSED
  |--------------------------------------------------------------------------
  */

  if (
    effectiveCurrentDay > 1
  ) {
    await UserChallengeDailyProgress.updateMany(
      {
        userChallengeId:
          userChallenge._id,

        dayNumber: {
          $lt:
            effectiveCurrentDay,
        },

        status: {
          $nin: [
            'completed',
            'missed',
          ],
        },
      },
      {
        $set: {
          status: 'missed',
        },
      },
      {
        session,
      }
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Current day remains PENDING
  |--------------------------------------------------------------------------
  |
  | IMPORTANT:
  |
  | UserChallengeDailyProgress does NOT use "available".
  |
  | Current day:
  |   DailyProgress -> pending
  |   Daily Tasks   -> available
  |
  |--------------------------------------------------------------------------
  */

  if (
    current.state !== 'expired'
  ) {
    await UserChallengeDailyProgress.updateMany(
      {
        userChallengeId:
          userChallenge._id,

        dayNumber:
          effectiveCurrentDay,

        status: {
          $nin: [
            'completed',
            'missed',
          ],
        },
      },
      {
        $set: {
          status: 'pending',
        },
      },
      {
        session,
      }
    );

    /*
    |--------------------------------------------------------------------------
    | Current day's task records -> AVAILABLE
    |--------------------------------------------------------------------------
    */

    await UserChallengeTask.updateMany(
      {
        userChallengeId:
          userChallenge._id,

        dayNumber:
          effectiveCurrentDay,

        status: 'locked',
      },
      {
        $set: {
          status: 'available',
        },
      },
      {
        session,
      }
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Future days remain LOCKED
  |--------------------------------------------------------------------------
  */

  await UserChallengeTask.updateMany(
    {
      userChallengeId:
        userChallenge._id,

      dayNumber: {
        $gt:
          effectiveCurrentDay,
      },

      status: {
        $nin: [
          'completed',
        ],
      },
    },
    {
      $set: {
        status: 'locked',
      },
    },
    {
      session,
    }
  );

  /*
  |--------------------------------------------------------------------------
  | Refresh daily progress
  |--------------------------------------------------------------------------
  */

  let dailyProgressQuery =
    UserChallengeDailyProgress.find({
      userChallengeId:
        userChallenge._id,
    }).sort({
      dayNumber: 1,
    });

  if (session) {
    dailyProgressQuery =
      dailyProgressQuery.session(
        session
      );
  }

  const dailyProgressRecords =
    await dailyProgressQuery;

  /*
  |--------------------------------------------------------------------------
  | Load required tasks
  |--------------------------------------------------------------------------
  */

  const requiredTasks =
    await ChallengeTask.find({
      challengeId,
      isActive: true,
      isRequired: true,
    })
      .select('_id')
      .session(session || null)
      .lean();

  const requiredTaskIds =
    requiredTasks.map(
      (task) => task._id
    );

  /*
  |--------------------------------------------------------------------------
  | Build day summaries
  |--------------------------------------------------------------------------
  */

  const days = [];

  for (
    const progress of
      dailyProgressRecords
  ) {
    let completedTaskQuery =
      UserChallengeTask.countDocuments({
        userChallengeId:
          userChallenge._id,

        dayNumber:
          progress.dayNumber,

        taskId: {
          $in:
            requiredTaskIds,
        },

        status:
          'completed',
      });

    let totalTaskQuery =
      UserChallengeTask.countDocuments({
        userChallengeId:
          userChallenge._id,

        dayNumber:
          progress.dayNumber,

        taskId: {
          $in:
            requiredTaskIds,
        },
      });

    if (session) {
      completedTaskQuery =
        completedTaskQuery.session(
          session
        );

      totalTaskQuery =
        totalTaskQuery.session(
          session
        );
    }

    const [
      completedTaskCount,
      totalTaskCount,
    ] = await Promise.all([
      completedTaskQuery,
      totalTaskQuery,
    ]);

    /*
    |--------------------------------------------------------------------------
    | Update counters
    |--------------------------------------------------------------------------
    */

    progress.completedTaskCount =
      completedTaskCount;

    progress.totalTaskCount =
      totalTaskCount;

    /*
    |--------------------------------------------------------------------------
    | All required tasks completed
    |--------------------------------------------------------------------------
    */

    if (
      totalTaskCount > 0 &&
      completedTaskCount >=
        totalTaskCount
    ) {
      progress.status =
        'completed';

      progress.completedAt =
        progress.completedAt ||
        new Date();
    }

    /*
    |--------------------------------------------------------------------------
    | Past incomplete day -> MISSED
    |--------------------------------------------------------------------------
    */

    if (
      progress.dayNumber <
        effectiveCurrentDay &&
      progress.status !==
        'completed'
    ) {
      progress.status =
        'missed';
    }

    /*
    |--------------------------------------------------------------------------
    | Current incomplete day stays PENDING
    |--------------------------------------------------------------------------
    */

    if (
      progress.dayNumber ===
        effectiveCurrentDay &&
      progress.status !==
        'completed' &&
      progress.status !==
        'missed'
    ) {
      progress.status =
        'pending';
    }

    await progress.save({
      session,
    });

    days.push({
      dayNumber:
        progress.dayNumber,

      status:
        progress.status,

      completedTaskCount:
        progress.completedTaskCount,

      totalTaskCount:
        progress.totalTaskCount,

      completedAt:
        progress.completedAt,
    });
  }

  /*
  |--------------------------------------------------------------------------
  | Summary
  |--------------------------------------------------------------------------
  */

  const completedDays =
    days.filter(
      (day) =>
        day.status ===
        'completed'
    ).length;

  const missedDays =
    days.filter(
      (day) =>
        day.status ===
        'missed'
    ).length;

  const pendingDays =
    days.filter(
      (day) =>
        day.status ===
        'pending'
    ).length;

  const allDaysCompleted =
    completedDays ===
    totalDays;

  const challengeWindowExpired =
    current.state ===
    'expired';

  const eligibleForCompletion =
    challengeWindowExpired &&
    allDaysCompleted;

  return {
    currentDay:
      current.currentDay,

    totalDays,

    completedDays,

    missedDays,

    pendingDays,

    challengeWindowExpired,

    allDaysCompleted,

    eligibleForCompletion,

    startAt,

    endAt,

    days,
  };
};
/*
|--------------------------------------------------------------------------
| Complete Current Monthly Day
|--------------------------------------------------------------------------
|
| Server decides which day is current.
| Client cannot submit dayNumber.
|--------------------------------------------------------------------------
*/

export const completeCurrentMonthlyDay = async ({
  userId,
  challengeId,
  session = null,
  now = new Date(),
}) => {
  /*
  |--------------------------------------------------------------------------
  | 1. Validate IDs
  |--------------------------------------------------------------------------
  */

  if (
    !mongoose.Types.ObjectId.isValid(userId)
  ) {
    throw new Error('Invalid user ID');
  }

  if (
    !mongoose.Types.ObjectId.isValid(challengeId)
  ) {
    throw new Error('Invalid challenge ID');
  }

  /*
  |--------------------------------------------------------------------------
  | 2. Load UserChallenge
  |--------------------------------------------------------------------------
  |
  | Never trust userChallengeId from the client.
  | The authenticated user + challenge determine the participant record.
  |--------------------------------------------------------------------------
  */

  let userChallengeQuery =
    UserChallenge.findOne({
      userId,
      challengeId,
    });

  let challengeQuery =
    ChallengeTemplate.findById(
      challengeId
    );

  if (session) {
    userChallengeQuery =
      userChallengeQuery.session(session);

    challengeQuery =
      challengeQuery.session(session);
  }

  const [
    userChallenge,
    challenge,
  ] = await Promise.all([
    userChallengeQuery,
    challengeQuery,
  ]);

  if (!userChallenge) {
    throw new Error(
      'You have not joined this challenge'
    );
  }

  if (!challenge) {
    throw new Error(
      'Challenge not found'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 3. Monthly-only guard
  |--------------------------------------------------------------------------
  */

  if (
    challenge.durationUnit !==
    'monthly'
  ) {
    throw new Error(
      'This is not a monthly challenge'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 4. Challenge state guard
  |--------------------------------------------------------------------------
  */

  if (
    userChallenge.status ===
    'completed'
  ) {
    throw new Error(
      'Monthly challenge is already completed'
    );
  }

  if (
    userChallenge.status ===
    'abandoned'
  ) {
    throw new Error(
      'Monthly challenge has been abandoned'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 5. Calculate authoritative challenge window
  |--------------------------------------------------------------------------
  */

  const {
    startAt,
    endAt,
    totalDays,
  } = calculateMonthlyWindow({
    challenge,
    userChallenge,
  });

  /*
  |--------------------------------------------------------------------------
  | 6. Determine server-side current day
  |--------------------------------------------------------------------------
  */

  const current =
    getMonthlyCurrentDay({
      startAt,
      endAt,
      totalDays,
      now,
    });

  if (
    current.state ===
    'not_started'
  ) {
    throw new Error(
      'Monthly challenge has not started yet'
    );
  }

  if (
    current.state ===
    'expired'
  ) {
    throw new Error(
      'Monthly challenge has expired'
    );
  }

  const currentDayNumber =
    current.currentDay;

  /*
  |--------------------------------------------------------------------------
  | 7. Ensure daily progress records
  |--------------------------------------------------------------------------
  */

  await ensureMonthlyDailyProgress({
    userChallenge,
    challenge,
    session,
  });

  /*
  |--------------------------------------------------------------------------
  | 8. Load current day's progress
  |--------------------------------------------------------------------------
  */

  let dailyProgressQuery =
    UserChallengeDailyProgress.findOne({
      userChallengeId:
        userChallenge._id,

      dayNumber:
        currentDayNumber,
    });

  if (session) {
    dailyProgressQuery =
      dailyProgressQuery.session(
        session
      );
  }

  const dailyProgress =
    await dailyProgressQuery;

  if (!dailyProgress) {
    throw new Error(
      'Current monthly challenge day not found'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 9. Prevent completing an already missed day
  |--------------------------------------------------------------------------
  */

  if (
    dailyProgress.status ===
    'missed'
  ) {
    throw new Error(
      'Current challenge day has already been missed'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 10. Already completed
  |--------------------------------------------------------------------------
  */

  if (
    dailyProgress.status ===
    'completed'
  ) {
    return {
      completed: true,

      alreadyCompleted: true,

      currentDay:
        currentDayNumber,

      totalDays,

      completedTaskCount:
        dailyProgress.completedTaskCount,

      totalTaskCount:
        dailyProgress.totalTaskCount,

      completedAt:
        dailyProgress.completedAt,

      message:
        'Current monthly challenge day is already completed',
    };
  }

  /*
  |--------------------------------------------------------------------------
  | 11. Determine required active tasks
  |--------------------------------------------------------------------------
  */

  const requiredTasks =
    await ChallengeTask.find({
      challengeId,
      isActive: true,
      isRequired: true,
    })
      .select('_id')
      .session(session || null)
      .lean();

  const requiredTaskIds =
    requiredTasks.map(
      (task) => task._id
    );

  if (
    requiredTaskIds.length === 0
  ) {
    throw new Error(
      'Monthly challenge has no required active tasks'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | 12. Count completed tasks for this participant
  |--------------------------------------------------------------------------
  */

 const completedTaskCount =
  await UserChallengeTask.countDocuments({
    userId,

    userChallengeId:
      userChallenge._id,

    taskId: {
      $in: requiredTaskIds,
    },

    dayNumber:
      currentDayNumber,

    status: 'completed',
  }).session(session || null);

  /*
  |--------------------------------------------------------------------------
  | 13. Update progress counters
  |--------------------------------------------------------------------------
  */

  dailyProgress.completedTaskCount =
    completedTaskCount;

  dailyProgress.totalTaskCount =
    requiredTaskIds.length;

  /*
  |--------------------------------------------------------------------------
  | 14. All required tasks completed?
  |--------------------------------------------------------------------------
  */

  if (
    completedTaskCount <
    requiredTaskIds.length
  ) {
    await dailyProgress.save({
      session,
    });

    return {
      completed: false,

      alreadyCompleted: false,

      currentDay:
        currentDayNumber,

      totalDays,

      completedTaskCount,

      totalTaskCount:
        requiredTaskIds.length,

      completedAt: null,

      message:
        'Complete all required tasks before completing the current day',
    };
  }

  /*
  |--------------------------------------------------------------------------
  | 15. Complete the day
  |--------------------------------------------------------------------------
  */

  dailyProgress.status =
    'completed';

  dailyProgress.completedAt =
    new Date();

  await dailyProgress.save({
    session,
  });

  /*
  |--------------------------------------------------------------------------
  | 16. Return authoritative result
  |--------------------------------------------------------------------------
  */

  return {
    completed: true,

    alreadyCompleted: false,

    currentDay:
      currentDayNumber,

    totalDays,

    completedTaskCount,

    totalTaskCount:
      requiredTaskIds.length,

    completedAt:
      dailyProgress.completedAt,

    message:
      'Monthly challenge day completed successfully',
  };
};

/*
|--------------------------------------------------------------------------
| Progress Summary
|--------------------------------------------------------------------------
*/

export const getMonthlyProgressSummary =
  async ({
    userId,
    challengeId,
    session = null,
    now = new Date(),
  }) => {
    validateObjectId(
      userId,
      'user ID'
    );

    validateObjectId(
      challengeId,
      'challenge ID'
    );

    const userChallenge =
      await UserChallenge.findOne({
        userId,
        challengeId,
      })
        .session(session || null);

    if (!userChallenge) {
      throw new Error(
        'You have not joined this challenge'
      );
    }

    const challenge =
      await ChallengeTemplate.findById(
        challengeId
      )
        .session(session || null);

    if (!challenge) {
      throw new Error(
        'Challenge not found'
      );
    }

    if (
      challenge.durationUnit !==
      'monthly'
    ) {
      throw new Error(
        'This is not a monthly challenge'
      );
    }

    const {
      startAt,
      endAt,
      totalDays,
    } = calculateMonthlyWindow({
      challenge,
      userChallenge,
    });

    await ensureMonthlyDailyProgress({
      userChallenge,
      challenge,
      session,
    });

    const current =
      getMonthlyCurrentDay({
        startAt,
        endAt,
        totalDays,
        now,
      });

    if (
      current.state === 'active'
    ) {
      await unlockMonthlyCurrentDayTasks({
        userChallengeId:
          userChallenge._id,

        currentDay:
          current.currentDay,

        session,
      });
    }

    /*
    |--------------------------------------------------------------------------
    | Miss elapsed days before calculating summary.
    |--------------------------------------------------------------------------
    */

    if (
      current.state === 'active' ||
      current.state === 'expired'
    ) {
      const elapsedUntil =
        current.state === 'expired'
          ? totalDays
          : current.currentDay - 1;

      if (elapsedUntil > 0) {
        await UserChallengeDailyProgress.updateMany(
          {
            userChallengeId:
              userChallenge._id,

            dayNumber: {
              $lte: elapsedUntil,
            },

            status: 'pending',
          },
          {
            $set: {
              status: 'missed',
            },
          },
          {
            session,
          }
        );
      }
    }

    const days =
      await UserChallengeDailyProgress.find({
        userChallengeId:
          userChallenge._id,
      })
        .sort({ dayNumber: 1 })
        .session(session || null)
        .lean();

    const completedDays =
      days.filter(
        (day) =>
          day.status === 'completed'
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

    const allDaysCompleted =
      completedDays === totalDays;

    const challengeWindowExpired =
      current.state === 'expired';

    const eligibleForCompletion =
      allDaysCompleted &&
      challengeWindowExpired;

    return {
      challenge,
      userChallenge,
      currentDay:
        current.currentDay,
      totalDays,
      completedDays,
      missedDays,
      pendingDays,
      allDaysCompleted,
      challengeWindowExpired,
      eligibleForCompletion,
      startAt,
      endAt,
      days,
    };
  };

  export const ensureMonthlyDailyTasks = async ({
  userChallenge,
  challenge,
  totalDays,
  session = null,
}) => {
  /*
  |--------------------------------------------------------------------------
  | Load active challenge tasks
  |--------------------------------------------------------------------------
  */

  const tasks =
    await ChallengeTask.find({
      challengeId: challenge._id,
      isActive: true,
    })
      .sort({ order: 1 })
      .select('_id isRequired order')
      .session(session || null)
      .lean();

  if (!tasks.length) {
    throw new Error(
      'Monthly challenge has no active tasks'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Build daily task records
  |--------------------------------------------------------------------------
  */

  const operations = [];

  for (
    let dayNumber = 1;
    dayNumber <= totalDays;
    dayNumber += 1
  ) {
    for (const task of tasks) {
      /*
      |--------------------------------------------------------------------------
      | Determine initial status
      |--------------------------------------------------------------------------
      |
      | Day 1 is immediately available.
      | Future days remain locked.
      |
      |--------------------------------------------------------------------------
      */

      const initialStatus =
        dayNumber === 1
          ? 'available'
          : 'locked';

      operations.push({
        updateOne: {
          filter: {
            userChallengeId:
              userChallenge._id,

            taskId:
              task._id,

            dayNumber,
          },

          update: {
            $setOnInsert: {
              userId:
                userChallenge.userId,

              userChallengeId:
                userChallenge._id,

              taskId:
                task._id,

              dayNumber,

              status:
                initialStatus,

              currentProgress: 0,

              targetProgress: 0,

              startedAt:
                dayNumber === 1
                  ? new Date()
                  : null,

              completedAt: null,

              verifiedAt: null,

              evidenceType: null,

              evidenceId: null,

              verificationAttempts: 0,

              roxEarned: 0,

              xpEarned: 0,

              rewardIssued: false,

              rewardIssuedAt: null,
            },
          },

          upsert: true,
        },
      });
    }
  }

  /*
  |--------------------------------------------------------------------------
  | Nothing to create
  |--------------------------------------------------------------------------
  */

  if (!operations.length) {
    return;
  }

  /*
  |--------------------------------------------------------------------------
  | Atomic bulk creation
  |--------------------------------------------------------------------------
  */

  await UserChallengeTask.bulkWrite(
    operations,
    {
      session,
      ordered: false,
    }
  );
};

export const unlockMonthlyCurrentDayTasks = async ({
  userChallengeId,
  currentDay,
  session = null,
}) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      userChallengeId
    )
  ) {
    throw new Error(
      'Invalid user challenge ID'
    );
  }

  if (
    !Number.isInteger(currentDay) ||
    currentDay < 1 ||
    currentDay > MAX_MONTHLY_DAYS
  ) {
    throw new Error(
      'Invalid monthly current day'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Current day -> AVAILABLE
  |--------------------------------------------------------------------------
  |
  | Do not modify completed/failed tasks.
  |
  */

  await UserChallengeTask.updateMany(
    {
      userChallengeId,

      dayNumber: currentDay,

      status: 'locked',
    },
    {
      $set: {
        status: 'available',
      },
    },
    {
      session,
    }
  );

  /*
  |--------------------------------------------------------------------------
  | Future days -> LOCKED
  |--------------------------------------------------------------------------
  |
  | Never reopen future tasks.
  |
  */

  await UserChallengeTask.updateMany(
    {
      userChallengeId,

      dayNumber: {
        $gt: currentDay,
      },

      status: {
        $nin: [
          'completed',
        ],
      },
    },
    {
      $set: {
        status: 'locked',
      },
    },
    {
      session,
    }
  );

  /*
  |--------------------------------------------------------------------------
  | Return current-day task records
  |--------------------------------------------------------------------------
  */

  let query =
    UserChallengeTask.find({
      userChallengeId,

      dayNumber: currentDay,
    })
      .sort({
        taskId: 1,
      });

  if (session) {
    query = query.session(session);
  }

  return query.lean();
};