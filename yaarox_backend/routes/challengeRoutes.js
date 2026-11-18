import express from 'express';

import {
  getChallengeOverview,
  getChallengeCategories,
  getCategoryDetail,
  getChallengeDetails,
  getChallengeTasks,
  joinChallenge,
  getMyChallenges,
  getChallengeProgress,
  verifyTask,
  getPersonalizedMission,
  getAdminControlledMissions,
} from '../controllers/challengeController.js';

import {
  protect,
  requireAdmin,
} from '../middlewares/auth.js';

import {
  startChallengeQuiz,
  submitChallengeQuiz,
} from '../controllers/quizController.js';

import {
  completeLearningController,
  dailyCheckin,
  getStreak,
  createBattleController,
  joinBattleController,
  completeBattleController,
  createTeamController,
  joinTeamController,
  teamContributionController,
} from '../controllers/advancedChallengeController.js';

import {
  getCurrentDayProgressController,
  completeCurrentDayController,
  getSevenDayProgressController,
  getSevenDayCompletionStatusController
} from '../controllers/challengeDailyProgressController.js';

import {
  getSevenDayLeaderboardController,
  getMySevenDayRankController,
} from '../controllers/sevenDayLeaderboardController.js';

import {
  getSevenDayWinnerController,
} from '../controllers/sevenDayWinnerController.js';

import {
  finalizeSevenDayChallengeController,
} from '../controllers/sevenDayCompletionController.js';

import {
  getCurrentMonthlyDay,
  completeMonthlyDay,
  getMonthlyProgress,
  getMonthlyCompletionStatus,
  finalizeMonthly,
} from '../controllers/monthlyChallengeController.js';

import {
  getChallengeWinnerController,
  selectChallengeWinnerController,

  getWeeklyWinnerController,
  selectWeeklyWinnerController,

  getMonthlyWinnerController,
  selectMonthlyWinnerController,

  getHighestStreakWinnerController,
  selectHighestStreakWinnerController,

  getLuckiestWinnerController,
  selectLuckiestWinnerController,

  getTopCreatorWinnerController,
  selectTopCreatorWinnerController,
} from '../controllers/winnerController.js';

import {
  getLeaderboardController,
  getMyRankController,
} from '../controllers/leaderboardController.js';



const router = express.Router();

/*
|--------------------------------------------------------------------------
| Public Challenge Discovery
|--------------------------------------------------------------------------
*/

router.get(
  '/categories',
  getChallengeCategories
);

router.get(
  '/categories/:categoryId',
  getCategoryDetail
);

/*
|--------------------------------------------------------------------------
| Protected Challenge Discovery
|--------------------------------------------------------------------------
*/

router.get(
  '/overview',
  protect,
  getChallengeOverview
);

router.get(
  '/personalized',
  protect,
  getPersonalizedMission
);

router.get(
  '/admin-controlled',
  protect,
  getAdminControlledMissions
);

router.get(
  '/my',
  protect,
  getMyChallenges
);

router.get(
  '/progress',
  protect,
  getChallengeProgress
);

router.get(
  '/:challengeId',
  protect,
  getChallengeDetails
);

/*
|--------------------------------------------------------------------------
| Challenge Tasks
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/tasks',
  protect,
  getChallengeTasks
);

/*
|--------------------------------------------------------------------------
| Challenge Participation
|--------------------------------------------------------------------------
*/

router.post(
  '/:challengeId/join',
  protect,
  joinChallenge
);

router.post(
  '/tasks/:taskId/verify',
  protect,
  verifyTask
);

/*
|--------------------------------------------------------------------------
| Quiz
|--------------------------------------------------------------------------
*/

router.post(
  '/:challengeId/quiz/start',
  protect,
  startChallengeQuiz
);

router.post(
  '/:challengeId/quiz/submit',
  protect,
  submitChallengeQuiz
);

/*
|--------------------------------------------------------------------------
| Advanced Challenge Domain Actions
|--------------------------------------------------------------------------
*/

router.post(
  '/learning/complete',
  protect,
  completeLearningController
);

router.post(
  '/daily/checkin',
  protect,
  dailyCheckin
);

router.get(
  '/daily/streak',
  protect,
  getStreak
);

router.post(
  '/battle/create',
  protect,
  createBattleController
);

router.post(
  '/battle/join',
  protect,
  joinBattleController
);

router.post(
  '/battle/complete',
  protect,
  completeBattleController
);

router.post(
  '/team/create',
  protect,
  createTeamController
);

router.post(
  '/team/join',
  protect,
  joinTeamController
);

router.post(
  '/team/contribution',
  protect,
  teamContributionController
);

/*
|--------------------------------------------------------------------------
| 7-Day Challenge
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/7-day/current',
  protect,
  getCurrentDayProgressController
);

router.post(
  '/:challengeId/7-day/complete',
  protect,
  completeCurrentDayController
);

router.get(
  '/:challengeId/7-day/progress',
  protect,
  getSevenDayProgressController
);

/*
|--------------------------------------------------------------------------
| Generic Challenge
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/7-day/completion-status',
  protect,
  getSevenDayCompletionStatusController
);

/*
|--------------------------------------------------------------------------
| 7-Day Leaderboard
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/7-day/leaderboard',
  protect,
  getSevenDayLeaderboardController
);

router.get(
  '/:challengeId/7-day/my-rank',
  protect,
  getMySevenDayRankController
);

/*
|--------------------------------------------------------------------------
| 7-Day Winner
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/7-day/winner',
  protect,
  getSevenDayWinnerController
);

/*
|--------------------------------------------------------------------------
| 7-Day Final Completion
|--------------------------------------------------------------------------
*/

router.post(
  '/:challengeId/7-day/finalize',
  protect,
  finalizeSevenDayChallengeController
);

/*
|--------------------------------------------------------------------------
| MONTHLY CHALLENGE ROUTES
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/monthly/current',
  protect,
  getCurrentMonthlyDay
);

router.get(
  '/:challengeId/monthly/progress',
  protect,
  getMonthlyProgress
);

router.get(
  '/:challengeId/monthly/completion-status',
  protect,
  getMonthlyCompletionStatus
);

router.post(
  '/:challengeId/monthly/complete-day',
  protect,
  completeMonthlyDay
);

router.post(
  '/:challengeId/monthly/finalize',
  protect,
  finalizeMonthly
);

/*
|--------------------------------------------------------------------------
| Challenge Winner
|--------------------------------------------------------------------------
*/

/*
| Get Existing Winner
|
| Protected because challenge data is authenticated-domain data.
*/

router.get(
  '/:challengeId/winner',
  protect,
  getChallengeWinnerController
);

/*
| Select Official Winner
|
| Winner selection changes persistent state.
| Only moderator/admin/super_admin can perform it.
*/

router.post(
  '/:challengeId/winner/select',
  protect,
  requireAdmin,
  selectChallengeWinnerController
);

/*
|--------------------------------------------------------------------------
| Weekly Winner
|--------------------------------------------------------------------------
*/

/*
| Get Weekly Winner
|
| Protected because winner data belongs to
| the authenticated challenge domain.
*/

router.get(
  '/:challengeId/weekly/winner',
  protect,
  getWeeklyWinnerController
);

/*
| Select Official Weekly Winner
|
| Only moderator/admin/super_admin.
*/

router.post(
  '/:challengeId/weekly/winner/select',
  protect,
  requireAdmin,
  selectWeeklyWinnerController
);


/*
|--------------------------------------------------------------------------
| Monthly Winner
|--------------------------------------------------------------------------
*/

/*
| Get Monthly Winner
*/

router.get(
  '/:challengeId/monthly/winner',
  protect,
  getMonthlyWinnerController
);

/*
| Select Official Monthly Winner
|
| Only moderator/admin/super_admin.
*/

router.post(
  '/:challengeId/monthly/winner/select',
  protect,
  requireAdmin,
  selectMonthlyWinnerController
);

/*
|--------------------------------------------------------------------------
| HIGHEST STREAK WINNER
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/highest-streak/winner',
  protect,
  getHighestStreakWinnerController
);

router.post(
  '/:challengeId/highest-streak/winner/select',
  protect,
  requireAdmin,
  selectHighestStreakWinnerController
);

/*
|--------------------------------------------------------------------------
| LUCKIEST USER WINNER
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/luckiest/winner',
  protect,
  getLuckiestWinnerController
);

router.post(
  '/:challengeId/luckiest/winner/select',
  protect,
  requireAdmin,
  selectLuckiestWinnerController
);

/*
|--------------------------------------------------------------------------
| TOP CREATOR WINNER
|--------------------------------------------------------------------------
*/

router.get(
  '/:challengeId/top-creator/winner',
  protect,
  getTopCreatorWinnerController
);

router.post(
  '/:challengeId/top-creator/winner/select',
  protect,
  requireAdmin,
  selectTopCreatorWinnerController
);

/*
|--------------------------------------------------------------------------
| Generic Leaderboard
|--------------------------------------------------------------------------
*/

/*
| My Rank
*/

router.get(
  '/:challengeId/leaderboard/my-rank',
  protect,
  getMyRankController
);

/*
| Leaderboard
*/

router.get(
  '/:challengeId/leaderboard',
  protect,
  getLeaderboardController
);


export default router;