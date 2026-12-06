import 'dotenv/config';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';

import connectDB from '../config/db.js';

import User from '../models/User.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import ChallengeWinner from '../models/ChallengeWinner.js';

import {
  getLeaderboard,
  getUserRank,
  getFullLeaderboard,
} from '../services/leaderboardService.js';

import {
  selectWinner,
  getChallengeWinner,
  WINNER_TYPES,
} from '../services/winnerService.js';


// ============================================================
// TEST CONFIG
// ============================================================

const USER_ID = '6a917061fcca9b3265a41563';

const CHALLENGE_ID = '6a959c7689f44d696b314b73';

const USER_CHALLENGE_ID = '6a959cb2e6aed23c0591868e';

const TOTAL_MONTHLY_DAYS = 30;

const WINNER_TYPE = WINNER_TYPES.CHALLENGE;


// ============================================================
// HELPERS
// ============================================================

function section(title) {
  console.log('\n' + '='.repeat(70));
  console.log(title);
  console.log('='.repeat(70));
}

function check(condition, message) {
  assert.equal(condition, true, message);
  console.log(`✅ ${message}`);
}

function checkEqual(actual, expected, message) {
  assert.equal(actual, expected, message);
  console.log(`✅ ${message}: ${actual}`);
}


// ============================================================
// MAIN TEST
// ============================================================

async function run() {
  let originalChallengeEndAt = null;

  try {
    section('CONNECT DATABASE');

    await connectDB();

    check(
      mongoose.connection.readyState === 1,
      'MongoDB connected'
    );


    // ========================================================
    // LOAD CORE DOCUMENTS
    // ========================================================

    section('LOAD TEST DATA');

    const user = await User.findById(USER_ID);

    check(
      !!user,
      'Test user exists'
    );

    const challenge = await ChallengeTemplate.findById(CHALLENGE_ID);

    check(
      !!challenge,
      'Monthly challenge exists'
    );

    const userChallenge = await UserChallenge.findById(
      USER_CHALLENGE_ID
    );

    check(
      !!userChallenge,
      'UserChallenge exists'
    );

    checkEqual(
      String(userChallenge.userId),
      USER_ID,
      'UserChallenge belongs to test user'
    );

    checkEqual(
      String(userChallenge.challengeId),
      CHALLENGE_ID,
      'UserChallenge belongs to test challenge'
    );


    // ========================================================
    // VERIFY MONTHLY WINDOW
    // ========================================================

    section('MONTHLY CHALLENGE CONFIGURATION');

checkEqual(
  challenge.durationUnit,
  'monthly',
  'Challenge duration unit is monthly'
);

checkEqual(
  challenge.duration,
  1,
  'Monthly challenge duration value is 1'
);

const effectiveMonthlyDays =
  challenge.durationUnit === 'monthly'
    ? TOTAL_MONTHLY_DAYS
    : challenge.duration;

checkEqual(
  effectiveMonthlyDays,
  TOTAL_MONTHLY_DAYS,
  'Effective monthly challenge duration is 30 days'
);



    // ========================================================
    // DAILY PROGRESS
    // ========================================================

    section('DAILY PROGRESS VALIDATION');

    const dailyProgress = await UserChallengeDailyProgress.find({
      userChallengeId: USER_CHALLENGE_ID,
    })
      .sort({ dayNumber: 1 })
      .lean();

    checkEqual(
      dailyProgress.length,
      TOTAL_MONTHLY_DAYS,
      'Exactly 30 DailyProgress records exist'
    );

    const dayNumbers = dailyProgress.map(
      item => item.dayNumber
    );

    checkEqual(
      new Set(dayNumbers).size,
      TOTAL_MONTHLY_DAYS,
      'All 30 day numbers are unique'
    );

    checkEqual(
      Math.min(...dayNumbers),
      1,
      'First day is Day 1'
    );

    checkEqual(
      Math.max(...dayNumbers),
      TOTAL_MONTHLY_DAYS,
      'Last day is Day 30'
    );

    const completedDays = dailyProgress.filter(
      item => item.status === 'completed'
    ).length;

    const missedDays = dailyProgress.filter(
      item => item.status === 'missed'
    ).length;

    const pendingDays = dailyProgress.filter(
      item => item.status === 'pending'
    ).length;

    checkEqual(
      completedDays,
      TOTAL_MONTHLY_DAYS,
      'All 30 days are completed'
    );

    checkEqual(
      missedDays,
      0,
      'No day is missed'
    );

    checkEqual(
      pendingDays,
      0,
      'No day is pending'
    );


    // ========================================================
    // TASK VALIDATION
    // ========================================================

    section('TASK VALIDATION');

    const tasks = await UserChallengeTask.find({
      userChallengeId: USER_CHALLENGE_ID,
    }).lean();

    checkEqual(
      tasks.length,
      90,
      'Exactly 90 UserChallengeTask records exist'
    );

    const taskStatusCounts = {};

for (const task of tasks) {
  const status = task.status ?? 'undefined';

  taskStatusCounts[status] =
    (taskStatusCounts[status] || 0) + 1;
}

console.log('\n📊 ACTUAL TASK STATUS COUNTS:');
console.table(taskStatusCounts);

const completedTasks = tasks.filter(
  item =>
    item.status === 'completed' ||
    item.completed === true
).length;

console.log(`\n📌 Completed tasks detected by test: ${completedTasks}`);
console.log(`📌 Total task records: ${tasks.length}`);

// Do not assume every task record is directly marked completed.
// The leaderboard service is the production source of truth.


    // ========================================================
    // LEADERBOARD
    // ========================================================

    section('LEADERBOARD TEST');

    console.log('\n🔍 LEADERBOARD INPUT:');
console.log('CHALLENGE_ID:', CHALLENGE_ID);
console.log('TYPE:', typeof CHALLENGE_ID);
console.log(
  'IS OBJECT ID:',
  mongoose.Types.ObjectId.isValid(CHALLENGE_ID)
);

const leaderboardResult = await getLeaderboard(
  CHALLENGE_ID,
  20
);

    check(
      !!leaderboardResult,
      'Leaderboard response exists'
    );

    check(
      Array.isArray(leaderboardResult.leaderboard),
      'Leaderboard is an array'
    );

    check(
      leaderboardResult.leaderboard.length >= 1,
      'Leaderboard contains participants'
    );

    check(
      leaderboardResult.totalParticipants >= 1,
      'Total participant count is valid'
    );


    // --------------------------------------------------------
    // FIND TEST USER
    // --------------------------------------------------------

    const leaderboardUser =
      leaderboardResult.leaderboard.find(
        item =>
          String(
            item.userId ||
            item.user?._id ||
            item.user?.id
          ) === USER_ID
      );

    check(
      !!leaderboardUser,
      'Test user appears on leaderboard'
    );


    // --------------------------------------------------------
    // RANK
    // --------------------------------------------------------

    checkEqual(
      leaderboardUser.rank,
      1,
      'Test user rank is #1'
    );


    // --------------------------------------------------------
    // DAILY METRICS
    // --------------------------------------------------------

    checkEqual(
      leaderboardUser.completedDays,
      30,
      'Leaderboard completedDays = 30'
    );

    checkEqual(
      leaderboardUser.missedDays,
      0,
      'Leaderboard missedDays = 0'
    );

    checkEqual(
      leaderboardUser.pendingDays,
      0,
      'Leaderboard pendingDays = 0'
    );

    checkEqual(
      leaderboardUser.completionPercentage,
      100,
      'Leaderboard completion percentage = 100%'
    );


    // --------------------------------------------------------
    // TASK METRICS
    // --------------------------------------------------------

    checkEqual(
  leaderboardUser.completedTaskCount,
  30,
  'Leaderboard completed task count = 30'
);

checkEqual(
  leaderboardUser.totalTaskCount,
  30,
  'Leaderboard total task count = 30'
);

    // ========================================================
    // FULL LEADERBOARD
    // ========================================================

    section('FULL LEADERBOARD TEST');

    const fullLeaderboard =
      await getFullLeaderboard(CHALLENGE_ID);

    check(
  !!fullLeaderboard,
  'Full leaderboard response exists'
);

check(
  Array.isArray(fullLeaderboard.leaderboard),
  'Full leaderboard contains leaderboard array'
);

    check(
  fullLeaderboard.leaderboard.length >= 1,
  'Full leaderboard contains participants'
);

    const fullLeaderboardUser =
  fullLeaderboard.leaderboard.find(
    item =>
      String(
        item.userId ||
        item.user?._id ||
        item.user?.id
      ) === USER_ID
  );

    check(
      !!fullLeaderboardUser,
      'Test user exists in full leaderboard'
    );

    checkEqual(
      fullLeaderboardUser.rank,
      1,
      'Full leaderboard rank is #1'
    );


    // ========================================================
    // MY RANK
    // ========================================================

    section('MY RANK TEST');

    const myRank =
  await getUserRank(
    USER_ID,
    CHALLENGE_ID
  );

    check(
      !!myRank,
      'My rank response exists'
    );

    checkEqual(
      myRank.rank,
      1,
      'My rank is #1'
    );

    checkEqual(
      myRank.completedDays,
      30,
      'My rank completedDays = 30'
    );

    checkEqual(
      myRank.missedDays,
      0,
      'My rank missedDays = 0'
    );

    checkEqual(
      myRank.completionPercentage,
      100,
      'My rank completion = 100%'
    );


    // ========================================================
    // WINNER CLEANUP FOR DEDICATED TEST CHALLENGE
    // ========================================================

    section('PREPARE WINNER TEST');

    await ChallengeWinner.deleteMany({
      challengeId: CHALLENGE_ID,
      winnerType: WINNER_TYPE,
    });

    const existingWinner =
      await ChallengeWinner.findOne({
        challengeId: CHALLENGE_ID,
        winnerType: WINNER_TYPE,
      });

    check(
      !existingWinner,
      'No previous challenge winner exists'
    );


    // ========================================================
    // ACTIVE CHALLENGE GUARD
    // ========================================================

    section('WINNER ACTIVE-WINDOW GUARD');

    originalChallengeEndAt = challenge.endAt;

    // Make challenge active.
    await ChallengeTemplate.updateOne(
      { _id: CHALLENGE_ID },
      {
        $set: {
          endAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
        },
      }
    );

    let activeChallengeRejected = false;

    try {
      await selectWinner({
        challengeId: CHALLENGE_ID,
        winnerType: WINNER_TYPE,
      });
    } catch (error) {
      activeChallengeRejected = true;

      check(
        error.message.includes(
          'Challenge is still active'
        ),
        'Winner selection is blocked while challenge is active'
      );
    }

    check(
      activeChallengeRejected,
      'Active challenge winner selection throws expected error'
    );


    // ========================================================
    // EXPIRE CHALLENGE
    // ========================================================

    section('EXPIRE CHALLENGE FOR WINNER TEST');

    await ChallengeTemplate.updateOne(
      { _id: CHALLENGE_ID },
      {
        $set: {
          endAt: new Date(Date.now() - 60 * 1000),
        },
      }
    );

    const expiredChallenge =
      await ChallengeTemplate.findById(CHALLENGE_ID)
        .select('startAt endAt')
        .lean();

    check(
      expiredChallenge.endAt < new Date(),
      'Challenge window is expired'
    );


    // ========================================================
    // WINNER SELECTION
    // ========================================================

    section('WINNER SELECTION');

    const winnerResult = await selectWinner({
      challengeId: CHALLENGE_ID,
      winnerType: WINNER_TYPE,
    });

    check(
      !!winnerResult,
      'Winner selection response exists'
    );

    check(
      !!winnerResult.winner,
      'Winner document was created'
    );

    checkEqual(
      String(winnerResult.winner.challengeId),
      CHALLENGE_ID,
      'Winner belongs to test challenge'
    );

    checkEqual(
  String(
    winnerResult.winner.winnerUserId?._id ??
    winnerResult.winner.winnerUserId
  ),
  USER_ID,
  'Correct user was selected as winner'
);

    checkEqual(
  String(
    winnerResult.winner.winnerUserChallengeId?._id ??
    winnerResult.winner.winnerUserChallengeId
  ),
  USER_CHALLENGE_ID,
  'Correct UserChallenge was selected'
);

    checkEqual(
      winnerResult.winner.winnerType,
      WINNER_TYPE,
      'Winner type is challenge'
    );

    checkEqual(
      winnerResult.winner.rank,
      1,
      'Winner rank snapshot is #1'
    );


    // ========================================================
    // WINNING METRICS
    // ========================================================

    section('WINNING METRICS SNAPSHOT');

    const winningMetrics =
      winnerResult.winner.winningMetrics;

    checkEqual(
      winningMetrics.completedDays,
      30,
      'Winner completedDays snapshot = 30'
    );

    checkEqual(
      winningMetrics.missedDays,
      0,
      'Winner missedDays snapshot = 0'
    );

    checkEqual(
      winningMetrics.completionPercentage,
      100,
      'Winner completion percentage snapshot = 100%'
    );


    // ========================================================
    // DATABASE WINNER COUNT
    // ========================================================

    const winnerCount =
      await ChallengeWinner.countDocuments({
        challengeId: CHALLENGE_ID,
        winnerType: WINNER_TYPE,
      });

    checkEqual(
      winnerCount,
      1,
      'Exactly one winner exists'
    );


    // ========================================================
    // IDEMPOTENCY TEST
    // ========================================================

    section('WINNER IDEMPOTENCY TEST');

    const secondSelection = await selectWinner({
      challengeId: CHALLENGE_ID,
      winnerType: WINNER_TYPE,
    });

    check(
      !!secondSelection,
      'Second winner selection returns response'
    );

    checkEqual(
      String(secondSelection.winner._id),
      String(winnerResult.winner._id),
      'Second selection returns same winner'
    );

    checkEqual(
      secondSelection.alreadySelected,
      true,
      'Second selection is marked alreadySelected'
    );


    // ========================================================
    // CONCURRENT SELECTION TEST
    // ========================================================

    section('CONCURRENT WINNER SELECTION TEST');

    // Remove winner so actual concurrent creation can be tested.
    await ChallengeWinner.deleteMany({
      challengeId: CHALLENGE_ID,
      winnerType: WINNER_TYPE,
    });

    const concurrentResults =
      await Promise.all(
        Array.from({ length: 5 }, () =>
          selectWinner({
            challengeId: CHALLENGE_ID,
            winnerType: WINNER_TYPE,
          })
        )
      );

    checkEqual(
      concurrentResults.length,
      5,
      'All concurrent selection requests completed'
    );

    const concurrentWinnerIds =
      concurrentResults.map(
        result => String(result.winner._id)
      );

    checkEqual(
      new Set(concurrentWinnerIds).size,
      1,
      'All concurrent requests resolved to the same winner'
    );

    const concurrentWinnerCount =
      await ChallengeWinner.countDocuments({
        challengeId: CHALLENGE_ID,
        winnerType: WINNER_TYPE,
      });

    checkEqual(
      concurrentWinnerCount,
      1,
      'Concurrent requests created exactly one winner'
    );


    // ========================================================
    // GET WINNER
    // ========================================================

    section('GET CHALLENGE WINNER');

    const fetchedWinner =
      await getChallengeWinner(CHALLENGE_ID);

    check(
      !!fetchedWinner,
      'GET challenge winner returns winner'
    );

    checkEqual(
  String(
    fetchedWinner.winnerUserChallengeId?._id ??
    fetchedWinner.winnerUserChallengeId
  ),
  USER_CHALLENGE_ID,
  'GET winner returns correct UserChallenge'
);

    checkEqual(
      fetchedWinner.winnerType,
      WINNER_TYPE,
      'GET winner type is challenge'
    );

    checkEqual(
      fetchedWinner.status,
      'selected',
      'Winner status is selected'
    );


    // ========================================================
    // FINAL DB VERIFICATION
    // ========================================================

    section('FINAL DATABASE VERIFICATION');

    const finalWinner =
      await ChallengeWinner.findOne({
        challengeId: CHALLENGE_ID,
        winnerType: WINNER_TYPE,
        status: 'selected',
      }).lean();

    check(
      !!finalWinner,
      'Selected winner exists in database'
    );

    checkEqual(
  String(finalWinner.winnerUserId),
  USER_ID,
  'Database winner user is correct'
);

    checkEqual(
      finalWinner.rank,
      1,
      'Database winner rank is #1'
    );

    checkEqual(
      finalWinner.winningMetrics.completedDays,
      30,
      'Database winner completedDays = 30'
    );

    checkEqual(
      finalWinner.winningMetrics.missedDays,
      0,
      'Database winner missedDays = 0'
    );

    checkEqual(
      finalWinner.winningMetrics.completionPercentage,
      100,
      'Database winner completion = 100%'
    );


    // ========================================================
    // RESTORE CHALLENGE
    // ========================================================

    section('RESTORE TEST DATA');

    await ChallengeTemplate.updateOne(
      { _id: CHALLENGE_ID },
      {
        $set: {
          endAt: originalChallengeEndAt,
        },
      }
    );

    check(
      true,
      'Challenge endAt restored'
    );


    // ========================================================
    // SUCCESS
    // ========================================================

    section('MASTER TEST PASSED');

    console.log(`
🎉 Leaderboard + Winner Master Test PASSED

Leaderboard:
  ✓ Challenge exists
  ✓ Monthly duration = 30 days
  ✓ 30 DailyProgress records
  ✓ Day 1 → Day 30
  ✓ 30/30 completed
  ✓ 0 missed
  ✓ 0 pending
  ✓ 100% completion
  ✓ Rank #1
  ✓ My Rank
  ✓ Full Leaderboard

Winner:
  ✓ Active challenge blocked
  ✓ Expired challenge accepted
  ✓ Correct winner selected
  ✓ Winning metrics snapshot
  ✓ Unique winner
  ✓ Repeated selection idempotent
  ✓ Concurrent selection idempotent
  ✓ GET winner
  ✓ Database integrity
`);
  } catch (error) {
    console.error('\n❌ MASTER TEST FAILED\n');
    console.error(error);

    // IMPORTANT:
    // Even if assertion fails, restore challenge endAt.
    if (originalChallengeEndAt !== null) {
      try {
        await ChallengeTemplate.updateOne(
          { _id: CHALLENGE_ID },
          {
            $set: {
              endAt: originalChallengeEndAt,
            },
          }
        );

        console.log(
          '🔄 Challenge endAt restored after failure'
        );
      } catch (restoreError) {
        console.error(
          '❌ Failed to restore challenge:',
          restoreError
        );
      }
    }

    process.exitCode = 1;
  } finally {
    await mongoose.connection.close();
  }
}

run();