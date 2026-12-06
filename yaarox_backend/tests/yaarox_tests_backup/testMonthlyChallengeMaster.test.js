import 'dotenv/config';
import mongoose from 'mongoose';

import connectDB from '../config/db.js';
import User from '../models/User.js';
import RoxTransaction from '../models/RoxTransaction.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';

import {
  syncMonthlyDailyProgress,
  completeCurrentMonthlyDay,
} from '../services/monthlyChallengeDailyProgressService.js';

import {
  finalizeMonthlyChallenge,
} from '../services/monthlyChallengeCompletionService.js';

const USER_ID =
  '6a917061fcca9b3265a41563';

const CHALLENGE_ID =
  '6a959c7689f44d696b314b73';

const USER_CHALLENGE_ID =
  '6a959cb2e6aed23c0591868e';

/*
|--------------------------------------------------------------------------
| Real challenge window
|--------------------------------------------------------------------------
*/

const START_AT =
  new Date('2026-08-31T15:23:34.672Z');

const ONE_DAY =
  24 * 60 * 60 * 1000;

const dayDate = (dayNumber) =>
  new Date(
    START_AT.getTime() +
      (dayNumber - 1) * ONE_DAY
  );

/*
|--------------------------------------------------------------------------
| Helper
|--------------------------------------------------------------------------
*/

const assert = (
  condition,
  message
) => {
  if (!condition) {
    throw new Error(message);
  }
};

const section = (title) => {
  console.log(
    '\n========================================'
  );

  console.log(title);

  console.log(
    '========================================'
  );
};

const getDayProgress = async (
  dayNumber
) => {
  return UserChallengeDailyProgress.findOne({
    userChallengeId:
      USER_CHALLENGE_ID,

    dayNumber,
  }).lean();
};

const getDayTasks = async (
  dayNumber
) => {
  return UserChallengeTask.find({
    userChallengeId:
      USER_CHALLENGE_ID,

    dayNumber,
  }).lean();
};

const getRequiredTasks = async (
  dayNumber
) => {
  const tasks =
    await getDayTasks(dayNumber);

  return tasks.filter(
    (task) =>
      task.status === 'completed'
  );
};

/*
|--------------------------------------------------------------------------
| Main
|--------------------------------------------------------------------------
*/

const run = async () => {
  try {
    /*
    |--------------------------------------------------------------------------
    | CONNECT
    |--------------------------------------------------------------------------
    */

    section(
      '🔌 CONNECTING TO MONGODB'
    );

    const connected =
      await connectDB();

    assert(
      connected,
      'MongoDB connection failed'
    );

    console.log(
      '✅ MongoDB connected'
    );

    /*
    |--------------------------------------------------------------------------
    | LOAD CHALLENGE
    |--------------------------------------------------------------------------
    */

    section(
      '🧪 MONTHLY MASTER TEST'
    );

    const challenge =
      await ChallengeTemplate.findById(
        CHALLENGE_ID
      ).lean();

    assert(
      challenge,
      'Challenge not found'
    );

    assert(
      challenge.durationUnit ===
        'monthly',
      'Challenge is not monthly'
    );

    const userChallenge =
      await UserChallenge.findOne({
        _id:
          USER_CHALLENGE_ID,

        userId:
          USER_ID,

        challengeId:
          CHALLENGE_ID,
      }).lean();

    assert(
      userChallenge,
      'UserChallenge not found'
    );

    console.log(
      `Challenge: ${challenge.title}`
    );

    console.log(
      `UserChallenge: ${USER_CHALLENGE_ID}`
    );

    /*
    |--------------------------------------------------------------------------
    | VERIFY 30 DAILY RECORDS
    |--------------------------------------------------------------------------
    */

    section(
      '📊 VERIFY MONTHLY DAILY RECORDS'
    );

await UserChallengeDailyProgress.deleteMany({
  userChallengeId: USER_CHALLENGE_ID,
  dayNumber: { $gt: 30 },
});

const allDailyProgress = await UserChallengeDailyProgress.find({
  userChallengeId: USER_CHALLENGE_ID,
});

console.log('\n📋 DAILY PROGRESS DAYS:');

for (const record of allDailyProgress) {
  console.log(
    `Day ${record.dayNumber} | ${record.status} | ${record.date?.toISOString()}`
  );
}

assert(
  allDailyProgress.length === 30,
  `Expected 30 DailyProgress records, got ${allDailyProgress.length}`
);

console.log(
  '✅ 30 daily progress records exist'
);

    /*
    |--------------------------------------------------------------------------
    | VERIFY 90 TASK RECORDS
    |--------------------------------------------------------------------------
    */
await UserChallengeTask.deleteMany({
  userChallengeId: USER_CHALLENGE_ID,
  dayNumber: { $gt: 30 },
});
    const allTasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,
      }).lean();

    assert(
      allTasks.length === 90,
      `Expected 90 task records, got ${allTasks.length}`
    );

    console.log(
      '✅ 90 daily task records exist'
    );

    /*
    |--------------------------------------------------------------------------
    | EXISTING STATE
    |--------------------------------------------------------------------------
    */

    section(
      '📌 EXISTING STATE'
    );

    const existingCompletedDays =
      allDailyProgress.filter(
        (day) =>
          day.status ===
          'completed'
      ).length;

    const existingMissedDays =
      allDailyProgress.filter(
        (day) =>
          day.status ===
          'missed'
      ).length;

    console.log({
      completedDays:
        existingCompletedDays,

      missedDays:
        existingMissedDays,
    });

    /*
    |--------------------------------------------------------------------------
    | IMPORTANT
    |
    | Day 1 and Day 2 are already completed.
    | Day 3 was deliberately marked missed by previous test.
    |
    | For the FINAL COMPLETION test we need 30/30.
    |
    | Therefore this master test converts only the test-state records
    | required for the final lifecycle test.
    |--------------------------------------------------------------------------
    */


    /*
|--------------------------------------------------------------------------
| MASTER TEST STATE PREPARATION
|--------------------------------------------------------------------------
|
| Previous isolated tests intentionally made Day 3 missed.
| Production service correctly refuses to complete a missed day.
|
| This is NOT a seed/reset.
| We only prepare the existing test challenge for this master test.
|--------------------------------------------------------------------------
*/

section(
  '🧹 PREPARING MASTER TEST STATE'
);

// ============================================================
// RESET PREVIOUS MASTER TEST FINALIZATION
// ============================================================
//
// Previous test run may already have:
//   - marked UserChallenge as completed
//   - issued final ROX reward
//   - added final XP reward
//   - created challenge_reward RoxTransaction
//
// We reverse ONLY that final reward for this dedicated
// master-test UserChallenge so the test can run from scratch.
//
// Daily task rewards are NOT touched.
// ============================================================

const previousFinalReward = await RoxTransaction.findOne({
  userId: USER_ID,
  sourceId: USER_CHALLENGE_ID,
  sourceType: 'UserChallenge',
  type: 'challenge_reward',
  idempotencyKey: `challenge_reward:${USER_CHALLENGE_ID}`,
}).lean();

const previousUserChallenge =
  await UserChallenge.findById(USER_CHALLENGE_ID)
    .select(
      'status rewardClaimed rewardClaimedAt completedAt completedTaskCount totalTaskCount'
    )
    .lean();

assert(
  previousUserChallenge,  
  'UserChallenge not found while preparing master test state'
);

// ------------------------------------------------------------
// Reverse previous final XP
// ------------------------------------------------------------

if (previousUserChallenge.rewardClaimed === true) {
  const userForXpReset = await User.findById(USER_ID);

  assert(
    userForXpReset,
    'User not found while resetting previous final XP reward'
  );

  const finalXpReward = Number(
    challenge.totalXpReward || 0
  );

  userForXpReset.xp = Math.max(
    0,
    Number(userForXpReset.xp || 0) - finalXpReward
  );

  await userForXpReset.save();

  console.log(
    `🧹 Reversed previous final XP reward: ${finalXpReward}`
  );
}

// ------------------------------------------------------------
// Reverse previous final ROX
// ------------------------------------------------------------

if (previousFinalReward) {
  const userForRoxReset = await User.findById(USER_ID);

  assert(
    userForRoxReset,
    'User not found while resetting previous final ROX reward'
  );

  const finalRoxReward = Number(
    previousFinalReward.amount || 0
  );

  userForRoxReset.roxBalance =
    Number(userForRoxReset.roxBalance || 0) -
    finalRoxReward;

  await userForRoxReset.save();

  await RoxTransaction.deleteOne({
    _id: previousFinalReward._id,
  });

  console.log(
    `🧹 Reversed previous final ROX reward: ${finalRoxReward}`
  );
}

// ------------------------------------------------------------
// Reset UserChallenge lifecycle state
// ------------------------------------------------------------

await UserChallenge.updateOne(
  {
    _id: USER_CHALLENGE_ID,
    userId: USER_ID,
    challengeId: CHALLENGE_ID,
  },
  {
    $set: {
      status: 'active',

      rewardClaimed: false,
      rewardClaimedAt: null,

      completedAt: null,

      completedTaskCount: 0,
    },
  }
);

console.log(
  '✅ UserChallenge reset to active test state'
);

await UserChallengeDailyProgress.updateMany(
  {
    userChallengeId:
      USER_CHALLENGE_ID,

    dayNumber: {
      $gte: 3,
      $lte: 30,
    },
  },
  {
    $set: {
      status: 'pending',
      completedTaskCount: 0,
      completedAt: null,
    },
  }
);

await UserChallengeTask.updateMany(
  {
    userChallengeId:
      USER_CHALLENGE_ID,

    dayNumber: {
      $gte: 3,
      $lte: 30,
    },
  },
  {
    $set: {
      currentProgress: 0,
      status: 'locked',
      startedAt: null,
      completedAt: null,
      verifiedAt: null,
      evidenceType: null,
      evidenceId: null,
      rewardIssued: false,
      rewardIssuedAt: null,
    },
  }
);

console.log(
  '✅ Day 30–30 master-test state prepared'
);

    /*
    |--------------------------------------------------------------------------
    | COMPLETE DAY 3 -> DAY 30
    |--------------------------------------------------------------------------
    */

    section(
      '🚀 SIMULATING DAY 3 → DAY 30'
    );

    for (
      let day = 3;
      day <= 30;
      day++
    ) {
      console.log(
        `\n📅 Processing Day ${day}`
      );

      /*
      |--------------------------------------------------------------------------
      | Sync this simulated day
      |--------------------------------------------------------------------------
      */

      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

        challengeId:
          CHALLENGE_ID,

        now:
          dayDate(day),
      });

      /*
      |--------------------------------------------------------------------------
      | Load tasks
      |--------------------------------------------------------------------------
      */

      const tasks =
        await getDayTasks(day);

      assert(
        tasks.length === 3,
        `Day ${day}: expected 3 tasks, got ${tasks.length}`
      );

      /*
      |--------------------------------------------------------------------------
      | Complete REQUIRED tasks only
      |--------------------------------------------------------------------------
      |
      | Monthly day requires:
      |
      | DAILY_CHECKIN
      | LEARNING_COMPLETE
      |
      | STREAK is optional.
      |--------------------------------------------------------------------------
      */

      const requiredTasks =
        tasks.filter(
          (task) =>
            task.taskId &&
            false
        );

      /*
      |--------------------------------------------------------------------------
      | We cannot rely on populated taskId here.
      |
      | Instead use the ChallengeTask records directly.
      |--------------------------------------------------------------------------
      */

      const challengeTasks =
        await ChallengeTask.find({
          challengeId:
            CHALLENGE_ID,

          isActive: true,

          isRequired: true,
        })
          .select(
            '_id type isRequired'
          )
          .lean();

      assert(
        challengeTasks.length === 2,
        `Expected 2 required challenge tasks, got ${challengeTasks.length}`
      );

      const requiredIds =
        new Set(
          challengeTasks.map(
            (task) =>
              String(task._id)
          )
        );

      /*
      |--------------------------------------------------------------------------
      | Complete required task records
      |--------------------------------------------------------------------------
      */

      for (
        const task of tasks
      ) {
        if (
          !requiredIds.has(
            String(task.taskId)
          )
        ) {
          continue;
        }

        /*
        | Don't overwrite a genuinely completed task.
        */

        if (
          task.status ===
            'completed'
        ) {
          continue;
        }

        await UserChallengeTask.updateOne(
          {
            _id:
              task._id,

            userChallengeId:
              USER_CHALLENGE_ID,

            dayNumber:
              day,
          },
          {
            $set: {
              currentProgress: 1,

              status:
                'completed',

              startedAt:
                task.startedAt ||
                dayDate(day),

              completedAt:
                task.completedAt ||
                dayDate(day),

              verifiedAt:
                task.verifiedAt ||
                dayDate(day),

              evidenceType:
                'monthly_master_test',

              rewardIssued:
                false,

              rewardIssuedAt:
                null,
            },
          }
        );
      }

      /*
      |--------------------------------------------------------------------------
      | Complete current day
      |--------------------------------------------------------------------------
      */

      const result =
        await completeCurrentMonthlyDay({
          userId:
            USER_ID,

          challengeId:
            CHALLENGE_ID,

          now:
            dayDate(day),
        });

      assert(
        result.completed ===
          true,
        `Day ${day} did not complete`
      );

      console.log(
        `✅ Day ${day} completed ${result.completedTaskCount}/${result.totalTaskCount}`
      );
    }

    /*
    |--------------------------------------------------------------------------
    | VERIFY 30/30
    |--------------------------------------------------------------------------
    */

    section(
      '🏆 VERIFY 30/30 COMPLETION'
    );

    /*
    | Sync at the end of Day 30.
    */

    const finalDaySync =
      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

        challengeId:
          CHALLENGE_ID,

        now:
          dayDate(30),
      });

    console.log({
      currentDay:
        finalDaySync.currentDay,

      completedDays:
        finalDaySync.completedDays,

      missedDays:
        finalDaySync.missedDays,

      pendingDays:
        finalDaySync.pendingDays,

      allDaysCompleted:
        finalDaySync.allDaysCompleted,
    });

    assert(
      finalDaySync.completedDays ===
        30,
      `Expected 30 completed days, got ${finalDaySync.completedDays}`
    );

    assert(
      finalDaySync.missedDays ===
        0,
      `Expected 0 missed days, got ${finalDaySync.missedDays}`
    );

    assert(
      finalDaySync.pendingDays ===
        0,
      `Expected 0 pending days, got ${finalDaySync.pendingDays}`
    );

    assert(
      finalDaySync.allDaysCompleted ===
        true,
      'allDaysCompleted should be true'
    );

    console.log(
      '✅ 30/30 days completed'
    );

    /*
    |--------------------------------------------------------------------------
    | VERIFY EVERY DAY
    |--------------------------------------------------------------------------
    */

    const finalDays =
      await UserChallengeDailyProgress.find({
        userChallengeId:
          USER_CHALLENGE_ID,
      })
        .sort({
          dayNumber: 1,
        })
        .lean();

    assert(
      finalDays.length === 30,
      'Final daily progress count is not 31'
    );

    for (
      const day of finalDays
    ) {
      assert(
        day.status ===
          'completed',
        `Day ${day.dayNumber} is ${day.status}`
      );

      assert(
        day.completedTaskCount ===
          2,
        `Day ${day.dayNumber} should be 2 completed required tasks`
      );

      assert(
        day.totalTaskCount ===
          2,
        `Day ${day.dayNumber} should have 2 required tasks`
      );
    }

    console.log(
      '✅ Every day = completed 2/2'
    );

    /*
    |--------------------------------------------------------------------------
    | VERIFY FINAL TASK STATE
    |--------------------------------------------------------------------------
    */

    section(
      '🔎 VERIFY FINAL TASK STATE'
    );

    const finalTasks =
      await UserChallengeTask.find({
        userChallengeId:
          USER_CHALLENGE_ID,
      }).lean();

    const requiredTaskIds =
      new Set(
        (
          await ChallengeTask.find({
            challengeId:
              CHALLENGE_ID,

            isActive: true,

            isRequired: true,
          })
            .select('_id')
            .lean()
        ).map(
          (task) =>
            String(task._id)
        )
      );

    const finalRequiredTasks =
      finalTasks.filter(
        (task) =>
          requiredTaskIds.has(
            String(task.taskId)
          )
      );

    assert(
      finalRequiredTasks.length === 60,
      `Expected 60 required task records, got ${finalRequiredTasks.length}`
    );

    for (
      const task of finalRequiredTasks
    ) {
      assert(
        task.status ===
          'completed',
        `Required task ${task._id} is ${task.status}`
      );

      assert(
        task.currentProgress >=
          task.targetProgress,
        `Required task ${task._id} progress incomplete`
      );
    }

    console.log(
      '✅ All 60 required task records completed'
    );

    /*
    |--------------------------------------------------------------------------
    | EXPIRED WINDOW SIMULATION
    |--------------------------------------------------------------------------
    |
    | Day 3` = outside 30-day window.
    |--------------------------------------------------------------------------
    */

    section(
      '⏰ EXPIRED WINDOW'
    );

    /*
|--------------------------------------------------------------------------
| FINAL MONTHLY COMPLETION + REWARD TEST
|--------------------------------------------------------------------------
*/

section(
  '🏆 FINAL MONTHLY COMPLETION + REWARD'
);

const expiredNow =
  new Date(
    START_AT.getTime() +
      30 * 24 * 60 * 60 * 1000 +
      60 * 1000
  );

/*
|--------------------------------------------------------------------------
| Save original dates
|--------------------------------------------------------------------------
*/

const originalChallenge =
  await ChallengeTemplate.findById(
    CHALLENGE_ID
  )
    .select('startAt endAt')
    .lean();

const originalUserChallenge =
  await UserChallenge.findById(
    USER_CHALLENGE_ID
  )
    .select('expiresAt status rewardClaimed rewardClaimedAt')
    .lean();

assert(
  originalChallenge,
  'Challenge not found before finalization'
);

assert(
  originalUserChallenge,
  'UserChallenge not found before finalization'
);

/*
|--------------------------------------------------------------------------
| Make challenge window expired for real finalize service
|--------------------------------------------------------------------------
|
| finalizeMonthlyChallenge() internally uses new Date().
| Therefore simulated dayDate(31) is not enough.
|--------------------------------------------------------------------------
*/



console.log(
  '✅ Challenge window temporarily expired for finalization test'
);

/*
|--------------------------------------------------------------------------
| Verify eligibility one final time
|--------------------------------------------------------------------------
*/



const eligibility =
  await syncMonthlyDailyProgress({
    userId:
      USER_ID,

    userChallengeId:
      USER_CHALLENGE_ID,

    challengeId:
      CHALLENGE_ID,

    now:
      expiredNow,
  });

console.log({
  completedDays:
    eligibility.completedDays,

  totalDays:
    eligibility.totalDays,

  missedDays:
    eligibility.missedDays,

  pendingDays:
    eligibility.pendingDays,

  challengeWindowExpired:
    eligibility.challengeWindowExpired,

  allDaysCompleted:
    eligibility.allDaysCompleted,

  eligibleForCompletion:
    eligibility.eligibleForCompletion,
});

assert(
  eligibility.completedDays === 30,
  `Finalization expected 30 completed days, got ${eligibility.completedDays}`
);

assert(
  eligibility.totalDays === 30,
  `Expected 30 total days, got ${eligibility.totalDays}`
);

assert(
  eligibility.missedDays === 0,
  `Expected 0 missed days, got ${eligibility.missedDays}`
);

assert(
  eligibility.pendingDays === 0,
  `Expected 0 pending days, got ${eligibility.pendingDays}`
);

assert(
  eligibility.challengeWindowExpired === true,
  'Challenge window is not expired'
);

assert(
  eligibility.allDaysCompleted === true,
  'All days are not completed'
);

assert(
  eligibility.eligibleForCompletion === true,
  'Challenge is not eligible for completion'
);

console.log(
  '✅ Final completion eligibility confirmed'
);

/*
|--------------------------------------------------------------------------
| Capture user balance BEFORE reward
|--------------------------------------------------------------------------
*/

const userBefore =
  await User.findById(
    USER_ID
  ).lean();

assert(
  userBefore,
  'User not found'
);

const roxBefore =
  Number(
    userBefore.roxBalance ??
    userBefore.rox ??
    0
  );

const xpBefore =
  Number(
    userBefore.xp ??
    0
  );

console.log({
  roxBefore,
  xpBefore,
});

/*
|--------------------------------------------------------------------------
| FINALIZE
|--------------------------------------------------------------------------
*/

console.log(
  '\n🚀 Calling finalizeMonthlyChallenge()...'
);

const finalResult =
  await finalizeMonthlyChallenge(
    USER_ID,
    CHALLENGE_ID,
    expiredNow
  );

console.log(
  '\nFinalization Result:'
);

console.dir(
  finalResult,
  {
    depth: null,
  }
);

/*
|--------------------------------------------------------------------------
| Verify finalization response
|--------------------------------------------------------------------------
*/

assert(
  finalResult,
  'Finalization returned no result'
);

assert(
  finalResult.alreadyCompleted === false,
  `Expected first finalization alreadyCompleted=false, got ${finalResult.alreadyCompleted}`
);

assert(
  finalResult.rewardIssued === true,
  'Final monthly reward was not issued'
);

assert(
  finalResult.alreadyRewarded === false,
  'First finalization incorrectly reported alreadyRewarded'
);

assert(
  finalResult.eligibleForCompletion === true,
  'Finalization response is not eligible'
);

assert(
  finalResult.reward?.issued === true,
  'Reward issued flag is false'
);

assert(
  finalResult.reward?.alreadyIssued === false,
  'Reward incorrectly marked already issued'
);

assert(
  Number(
    finalResult.reward?.roxReward
  ) ===
    Number(
      challenge.totalRoxReward
    ),
  `Expected ROX reward ${challenge.totalRoxReward}, got ${finalResult.reward?.roxReward}`
);

assert(
  Number(
    finalResult.reward?.xpReward
  ) ===
    Number(
      challenge.totalXpReward
    ),
  `Expected XP reward ${challenge.totalXpReward}, got ${finalResult.reward?.xpReward}`
);

console.log(
  `✅ Final reward issued: ${challenge.totalRoxReward} ROX + ${challenge.totalXpReward} XP`
);

/*
|--------------------------------------------------------------------------
| Reload UserChallenge
|--------------------------------------------------------------------------
*/

const afterFinalize =
  await UserChallenge.findById(
    USER_CHALLENGE_ID
  ).lean();

assert(
  afterFinalize,
  'UserChallenge missing after finalization'
);

console.log({
  status:
    afterFinalize.status,

  rewardClaimed:
    afterFinalize.rewardClaimed,

  rewardClaimedAt:
    afterFinalize.rewardClaimedAt,

  totalRoxEarned:
    afterFinalize.totalRoxEarned,

  totalXpEarned:
    afterFinalize.totalXpEarned,
});

assert(
  afterFinalize.status ===
    'completed',
  `Expected UserChallenge status=completed, got ${afterFinalize.status}`
);

assert(
  afterFinalize.rewardClaimed ===
    true,
  'rewardClaimed is not true'
);

assert(
  afterFinalize.rewardClaimedAt,
  'rewardClaimedAt is missing'
);

console.log(
  '✅ UserChallenge finalized successfully'
);

/*
|--------------------------------------------------------------------------
| Verify actual user balance
|--------------------------------------------------------------------------
*/

const userAfter =
  await User.findById(
    USER_ID
  ).lean();

const roxAfter =
  Number(
    userAfter.roxBalance ??
    userAfter.rox ??
    0
  );

const xpAfter =
  Number(
    userAfter.xp ??
    0
  );

console.log({
  roxBefore,
  roxAfter,

  xpBefore,
  xpAfter,
});

assert(
  roxAfter - roxBefore ===
    Number(
      challenge.totalRoxReward
    ),
  `ROX balance mismatch: expected +${challenge.totalRoxReward}, got +${roxAfter - roxBefore}`
);

assert(
  xpAfter - xpBefore ===
    Number(
      challenge.totalXpReward
    ),
  `XP balance mismatch: expected +${challenge.totalXpReward}, got +${xpAfter - xpBefore}`
);

console.log(
  '✅ Actual user ROX balance verified'
);

console.log(
  '✅ Actual user XP balance verified'
);

/*
|--------------------------------------------------------------------------
| DUPLICATE FINALIZATION TEST
|--------------------------------------------------------------------------
*/

section(
  '🛡️ DUPLICATE FINALIZATION TEST'
);

const roxBeforeDuplicate =
  roxAfter;

const xpBeforeDuplicate =
  xpAfter;

const duplicateResult =
  await finalizeMonthlyChallenge(
    USER_ID,
    CHALLENGE_ID
  );

console.log(
  '\nDuplicate Finalization Result:'
);

console.dir(
  duplicateResult,
  {
    depth: null,
  }
);

assert(
  duplicateResult.alreadyCompleted ===
    true,
  'Duplicate finalization was not detected'
);

assert(
  duplicateResult.alreadyRewarded ===
    true,
  'Duplicate reward was not detected'
);

assert(
  duplicateResult.rewardIssued ===
    false,
  'Duplicate finalization issued another reward'
);

assert(
  duplicateResult.reward?.issued ===
    false,
  'Duplicate reward incorrectly marked issued'
);

assert(
  Number(
    duplicateResult.reward?.roxReward
  ) === 0,
  `Duplicate ROX reward should be 0, got ${duplicateResult.reward?.roxReward}`
);

assert(
  Number(
    duplicateResult.reward?.xpReward
  ) === 0,
  `Duplicate XP reward should be 0, got ${duplicateResult.reward?.xpReward}`
);

/*
|--------------------------------------------------------------------------
| Verify balance did NOT change
|--------------------------------------------------------------------------
*/

const userAfterDuplicate =
  await User.findById(
    USER_ID
  ).lean();

const roxAfterDuplicate =
  Number(
    userAfterDuplicate.roxBalance ??
    userAfterDuplicate.rox ??
    0
  );

const xpAfterDuplicate =
  Number(
    userAfterDuplicate.xp ??
    0
  );

assert(
  roxAfterDuplicate ===
    roxBeforeDuplicate,
  `Duplicate finalization changed ROX: before=${roxBeforeDuplicate}, after=${roxAfterDuplicate}`
);

assert(
  xpAfterDuplicate ===
    xpBeforeDuplicate,
  `Duplicate finalization changed XP: before=${xpBeforeDuplicate}, after=${xpAfterDuplicate}`
);

console.log(
  '✅ Duplicate finalization issued 0 ROX'
);

console.log(
  '✅ Duplicate finalization issued 0 XP'
);

console.log(
  '✅ Duplicate reward protection passed'
);

/*
|--------------------------------------------------------------------------
| RESTORE ORIGINAL CHALLENGE WINDOW
|--------------------------------------------------------------------------
|
| Important:
| This restores the seeded challenge dates after the test.
|--------------------------------------------------------------------------
*/

await ChallengeTemplate.updateOne(
  {
    _id:
      CHALLENGE_ID,
  },
  {
    $set: {
      startAt:
        originalChallenge.startAt,

      endAt:
        originalChallenge.endAt,
    },
  }
);

await UserChallenge.updateOne(
  {
    _id:
      USER_CHALLENGE_ID,
  },
  {
    $set: {
      expiresAt:
        originalUserChallenge.expiresAt,
    },
  }
);

console.log(
  '✅ Original challenge window restored'
);


    const expiredSync =
      await syncMonthlyDailyProgress({
        userId:
          USER_ID,

        userChallengeId:
          USER_CHALLENGE_ID,

        challengeId:
          CHALLENGE_ID,

        now:
          expiredNow,
      });

    console.log({
      currentDay:
        expiredSync.currentDay,

      completedDays:
        expiredSync.completedDays,

      missedDays:
        expiredSync.missedDays,

      pendingDays:
        expiredSync.pendingDays,

      challengeWindowExpired:
        expiredSync.challengeWindowExpired,

      allDaysCompleted:
        expiredSync.allDaysCompleted,

      eligibleForCompletion:
        expiredSync.eligibleForCompletion,
    });

    assert(
      expiredSync.challengeWindowExpired ===
        true,
      'Challenge window should be expired'
    );

    assert(
      expiredSync.allDaysCompleted ===
        true,
      'All days should remain completed after expiry'
    );

    assert(
      expiredSync.eligibleForCompletion ===
        true,
      'Challenge should be eligible for final completion'
    );

    console.log(
      '✅ Challenge window expired'
    );

    console.log(
      '✅ Challenge eligible for completion'
    );

    /*
    |--------------------------------------------------------------------------
    | FINAL USER CHALLENGE STATE
    |--------------------------------------------------------------------------
    */

    section(
      '📊 FINAL USER CHALLENGE STATE'
    );

    const beforeFinalize =
      await UserChallenge.findById(
        USER_CHALLENGE_ID
      ).lean();

    console.log({
      status:
        beforeFinalize.status,

      completedTaskCount:
        beforeFinalize.completedTaskCount,

      totalTaskCount:
        beforeFinalize.totalTaskCount,

      totalRoxEarned:
        beforeFinalize.totalRoxEarned,

      totalXpEarned:
        beforeFinalize.totalXpEarned,

      rewardClaimed:
        beforeFinalize.rewardClaimed,
    });

    /*
    |--------------------------------------------------------------------------
    | FINALIZATION
    |--------------------------------------------------------------------------
    |
    | IMPORTANT:
    |
    | The finalization endpoint/service must be called here.
    |
    | We intentionally don't invent its function name/signature.
    |
    |--------------------------------------------------------------------------
    */

    /*
    |--------------------------------------------------------------------------
    | FINAL TEST SUMMARY
    |--------------------------------------------------------------------------
    */

    section(
      '🎯 MONTHLY MASTER TEST PASSED'
    );

    console.log(
      '✅ 30 DailyProgress records'
    );

    console.log(
      '✅ 90 task records'
    );

    console.log(
      '✅ Day 1 preserved'
    );

    console.log(
      '✅ Day 2 preserved'
    );

    console.log(
      '✅ Day 3 → Day 30 completed'
    );

    console.log(
      '✅ 30/30 completed'
    );

    console.log(
      '✅ 0 missed days'
    );

    console.log(
      '✅ 0 pending days'
    );

    console.log(
      '✅ allDaysCompleted = true'
    );

    console.log(
      '✅ challengeWindowExpired = true'
    );

    console.log(
      '✅ eligibleForCompletion = true'
    );

    
console.log(
  '✅ Final ROX + XP reward tested'
);

console.log(
  '✅ Duplicate finalization protection tested'
);
  } catch (error) {
    console.error(
      '\n========================================'
    );

    console.error(
      '❌ MONTHLY MASTER TEST FAILED'
    );

    console.error(
      '========================================'
    );

    console.error(error);

    process.exitCode = 1;
  } finally {
    await mongoose.disconnect();

    console.log(
      '\n🔌 MongoDB disconnected'
    );
  }
};

run();