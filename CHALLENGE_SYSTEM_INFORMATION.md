# Yaarox Challenge System - Complete Information

This document describes everything currently implemented in the challenge system for the Yaarox app. It is a code-verified inventory of the challenge frontend, Flutter API services/models, backend API, MongoDB models, admin panel, reward store integration, seeding scripts, and test coverage.

## 1. System at a Glance

The challenge system is a full-stack Flutter + Node/Express + MongoDB feature.

- Flutter app entry: `yaarox/lib/Main_page/challenges_page`
- Flutter API layer: `yaarox/lib/Api_services/challenge_service.dart`
- Category API layer: `yaarox/lib/Api_services/challenge_category_service.dart`
- Reward API layer: `yaarox/lib/Api_services/reward_store_service.dart`
- Flutter models: `yaarox/lib/Models/challenge_models.dart` and `yaarox/lib/Models/reward_store_models.dart`
- Backend mounting: `/api/challenges` and `/api` for reward routes
- Database: MongoDB through Mongoose
- Authentication: JWT Bearer token and backend `protect` middleware
- Admin operations: protected `/api/admin/*` routes
- Client cache: SharedPreferences cache for 7-day/monthly progress, leaderboard, rank, and winner data

The system supports normal challenges, personalized missions, 7-day challenges, monthly challenges, daily check-ins, streaks, quizzes, learning completion, battles, teams, leaderboards, winner selection, ROX/XP rewards, and a reward store.

## 2. Challenge Frontend Files

### 2.1 Main challenge UI

- `challenge_page.dart`
  - Main Adventure/Challenge home page.
  - Loads challenge overview, all categories, and personalized missions.
  - Displays the top carousel, category cards, 7-day challenge card, monthly challenge card, popular challenges, and personalized missions.
  - Opens the reward store with a left horizontal swipe or bottom-navigation action.
  - Opens category detail pages, 7-day/monthly screens, generic challenge details, and the reward store.
  - Pull-to-refresh reloads overview/categories/personalized missions.

- `challenge_category/all_challenge_categories_page.dart`
  - Loads all active category metadata.
  - Displays/open category cards and handles navigation to category detail.

- `challenge_category/challenge_category_detail_screen.dart`
  - Loads one category and its challenge list.
  - Splits results into popular and ongoing challenge lists.
  - Supports joining a challenge and refresh/retry states.

- `challenge_category/category_data.dart`
  - Legacy/local category and challenge presentation repository.
  - Defines 8 category hero types and static fallback-like demo data.
  - It is not the authoritative source when the backend category service succeeds.

### 2.2 Category pages

The following pages are wrappers that open `ChallengeCategoryDetailScreen` with fixed category IDs:

- `battle_category_page.dart` -> `battle`
- `daily_category_page.dart` -> `daily`
- `learn_category_page.dart` -> `learn`
- `quiz_knowledge_category_page.dart` -> `quiz_knowledge`
- `reels_video_category_page.dart` -> `reels_video`
- `social_category_page.dart` -> `social`
- `team_category_page.dart` -> `team`
- `tech_coding_category_page.dart` -> `tech_coding`

### 2.3 Challenge detail and time-based screens

- `challenge_screen/challenge_detail_screen.dart`
  - Loads challenge details, participation, and task list.
  - Supports join.
  - Supports task verification.
  - Routes tasks to profile editing, post/reel creation, daily check-in, or quiz.
  - Displays leaderboard and official winner widgets.
  - Runs quiz questions in a bottom sheet and submits answers.

- `challenge_screen/seven_days_challenge_screen.dart`
  - Loads 7-day challenge candidates from `/overview`.
  - Filters 7-day challenges by duration or task mode.
  - Supports join, current-day completion, progress, leaderboard, rank, winner, and finalization.
  - Uses 7-day cache data and refresh support.

- `challenge_screen/monthly_challenge_screen.dart`
  - Loads monthly challenge candidates from `/overview`.
  - Filters monthly challenges by `durationUnit == monthly`, duration >= 30, or category `monthly`.
  - Supports join, current-day completion, progress, leaderboard, rank, winner, and finalization.

### 2.4 Reward store UI

- `reward_store/reward_store_page.dart`
  - Main reward catalog.
  - Loads featured/all catalog items.
  - Provides category/type/featured/limited/search filtering.
  - Receives the current ROX balance from the challenge overview.
  - Opens reward details and purchase flow.
  - Opens purchases/rewards pages.

- `reward_store/reward_detail_sheet.dart`
  - Displays reward details.
  - Calls the purchase endpoint.
  - Maps backend purchase errors to user-readable messages.
  - Supports idempotency keys and already-processed responses.

- `reward_store/my_purchases_page.dart`
  - Fetches purchase history.
  - Supports status filtering/pagination.

- `reward_store/my_rewards_page.dart`
  - Displays the current user reward summary/owned rewards.

- `reward_store/all_categories_page.dart`
  - Reward-category browsing UI.

- `easy_rewards_page.dart`
  - Displays `EASY_REWARD` items.

- `limited_edition_page.dart`
  - Displays limited/restrictive catalog items.

- `premium_rewards_page.dart`
  - Displays `PREMIUM_REWARD` items.

- `useful_vouchers_page.dart`
  - Displays `VOUCHER` items.

### 2.5 Shared challenge widgets

- `widgets/challenge_leaderboard_widget.dart`
  - `ChallengeLeaderboardWidget` loads generic leaderboard and current-user rank.
  - `ChallengeWinnerWidget` loads the officially selected challenge winner.
  - Handles loading, error, no-data, rank, ROX, XP, and profile display states.

- `widgets/user_header_widget.dart`
  - Shared challenge header/wallet UI.
  - Displays user profile/ROX context and is reused across challenge screens.

## 3. Flutter API Services

### 3.1 `challenge_category_service.dart`

Base URL: `${baseUrl}/challenges`.

Methods:

- `fetchAllCategories()`
  - `GET /api/challenges/categories`
  - Returns active category metadata.
  - Converts backend hex colors to Flutter `Color`.
  - Converts backend icon names to Flutter `IconData`.
  - Returns an empty list on failure.

- `fetchCategoryDetail(categoryId)`
  - `GET /api/challenges/categories/:categoryId`
  - Returns category metadata and challenge cards.
  - Provides popular and ongoing challenge subsets.

### 3.2 `challenge_service.dart`

Singleton service with a 15-second HTTP timeout.

Authentication:

- Reads a valid JWT using `AuthService.getValidToken()`.
- Sends `Authorization: Bearer <token>` and `Content-Type: application/json`.
- Handles 401 responses through `AuthService.handleUnauthorizedResponse()` where implemented.

Discovery:

- `getOverview()` -> `GET /api/challenges/overview`
- `getPersonalizedMissions()` -> `GET /api/challenges/personalized`
- `getAdminControlledMissions()` -> `GET /api/challenges/admin-controlled`
- `getMyChallenges()` -> `GET /api/challenges/my`
- `getChallengeDetails(challengeId)` -> `GET /api/challenges/:challengeId`
- `getChallengeTasks(challengeId)` -> `GET /api/challenges/:challengeId/tasks`

Participation and verification:

- `joinChallenge(challengeId)` -> `POST /api/challenges/:challengeId/join`
- `verifyTask(taskId)` -> `POST /api/challenges/tasks/:taskId/verify`

7-day:

- `getSevenDayCurrent(challengeId)`
- `completeSevenDayCurrent(challengeId)`
- `getSevenDayProgress(challengeId)`
- `getSevenDayCompletionStatus(challengeId)`
- `finalizeSevenDay(challengeId)`
- `getSevenDayLeaderboard(challengeId, limit)`
- `getMySevenDayRank(challengeId)`
- `getSevenDayWinner(challengeId)`

Monthly:

- `getMonthlyCurrent(challengeId)`
- `getMonthlyProgress(challengeId)`
- `getMonthlyCompletionStatus(challengeId)`
- `completeMonthlyDay(challengeId)`
- `finalizeMonthly(challengeId)`
- `getLeaderboard(challengeId, limit)`
- `getMyRank(challengeId)`
- `getWinner(challengeId, type)`

Special actions:

- `startQuiz(challengeId)` -> quiz start
- `submitQuiz(challengeId, answers)` -> quiz submit
- `dailyCheckin()`
- `getDailyStreak()`
- `completeLearning(learningId)`

The service returns an `ApiResponse<T>` style result. It generally parses `success`, `data`, `message`, `error`, and HTTP status fields and converts network/timeout failures into user-facing errors.

### 3.3 `challenge_cache_service.dart`

SharedPreferences cache implementation.

- 7-day prefix: `cache_7day_`
- Monthly prefix: `cache_monthly_`
- Default TTL: 5 minutes
- Cached values include `_cached_at`.
- Cached entities:
  - 7-day progress
  - 7-day leaderboard
  - 7-day current-user rank
  - 7-day winner
  - monthly progress
  - monthly leaderboard
  - monthly current-user rank
  - monthly winner
- `invalidateSevenDay(challengeId)` removes all matching 7-day keys.
- `invalidateMonthly(challengeId)` removes all matching monthly keys.
- Network methods fall back to cache if available.
- `forceRefresh: true` bypasses cache reads and normal successful writes refresh cache.

### 3.4 `reward_store_service.dart`

Singleton reward store API service with a 15-second timeout.

- `getCatalog(...)`
  - `GET /api/rewards`
- `getRewardById(rewardId)`
  - `GET /api/rewards/:rewardId`
- `purchaseReward(rewardId, quantity, idempotencyKey)`
  - `POST /api/rewards/:rewardId/purchase`
- `getMyPurchases(status, pagination)`
  - `GET /api/my-purchases`
- `getMyRewards(pagination)`
  - `GET /api/my-rewards`

It sends Bearer authentication and optional `Idempotency-Key`. Purchase responses are mapped for insufficient ROX, sold out, inactive/unavailable, limit reached, already owned, unconfigured fulfillment, and reward not found.

## 4. Flutter Models

### 4.1 Challenge models

`challenge_models.dart` contains:

- `ChallengeTemplateModel`
- `TaskUserProgressModel`
- `ChallengeTaskModel`
- `UserParticipationModel`
- `ChallengeDetailResult`
- `ChallengeOverviewUserData`
- `ChallengeOverviewResult`
- `PersonalizedMissionModel`
- `TaskVerificationResult`
- `SevenDayTaskModel`
- `SevenDayDaySummary`
- `SevenDayProgressResult`
- `SevenDayLeaderboardEntry`
- `MonthlyDaySummary`
- `MonthlyProgressResult`
- `LeaderboardEntryModel`
- `UserRankModel`
- `WinnerDataModel`
- `ChallengeWinnerResult`
- `QuizQuestionModel`
- `QuizStartResult`
- `QuizSubmitResult`
- `ApiResponse<T>`

Challenge template fields include category, description, difficulty, type, status, duration, duration unit, task mode, start/end time, ROX/XP rewards, image, feature status, joining state, and task counts.

Task fields include task type, title, target, unit, rewards, required status, order, and user progress.

Participation fields include status, joined/completed/expiry dates, completed task counts, earned ROX/XP, and reward claim state.

Leaderboard models include rank, user profile fields, ROX/XP, task counts, completion percentage, last completion, and `isYou`.

Winner models include winner type, rank, user data, selection time, streak/prize metrics, ROX and XP.

Quiz models include attempt ID, challenge/task ID, questions, options, score, pass state, and earned rewards.

### 4.2 Reward models

`reward_store_models.dart` contains reward catalog, purchase history, owned rewards, and API/purchase result models.

Reward fields include title, slug, description, image, type, category, ROX cost, active/featured/limited status, dates, stock, unlimited stock, purchase mode, max-per-user, and audit timestamps.

Reward types:

- `IN_APP`
- `REAL_WORLD`

Reward categories:

- `PROFILE_CUSTOMIZATION`
- `CREATOR_BOOST`
- `CHALLENGE_ENTRY`
- `STREAK_FREEZE`
- `EXCLUSIVE_CONTENT`
- `EASY_REWARD`
- `VOUCHER`
- `PREMIUM_REWARD`
- `LIMITED_EDITION`
- `MERCHANDISE`

Purchase statuses: `PENDING`, `PROCESSING`, `FULFILLED`, `COMPLETED`, `FAILED`, `CANCELLED`, `REFUNDED`.

Fulfillment statuses: `NOT_REQUIRED`, `PENDING`, `PROCESSING`, `FULFILLED`, `FAILED`.

Purchase modes: `ONE_TIME`, `REPEATABLE`.

## 5. Backend Challenge API

The Express app mounts challenge routes at:

- `/api/challenges` -> `routes/challengeRoutes.js`
- `/api/rewards`, `/api/my-purchases`, `/api/my-rewards` -> `routes/rewardStoreRoutes.js`
- `/api/admin/*` -> `routes/adminRoutes.js`

### 5.1 Public discovery

- `GET /api/challenges/categories`
- `GET /api/challenges/categories/:categoryId`

### 5.2 Protected discovery and participation

- `GET /api/challenges/overview`
- `GET /api/challenges/personalized`
- `GET /api/challenges/admin-controlled`
- `GET /api/challenges/my`
- `GET /api/challenges/progress`
- `GET /api/challenges/:challengeId`
- `GET /api/challenges/:challengeId/tasks`
- `POST /api/challenges/:challengeId/join`
- `POST /api/challenges/tasks/:taskId/verify`

### 5.3 Quiz

- `POST /api/challenges/:challengeId/quiz/start`
- `POST /api/challenges/:challengeId/quiz/submit`

### 5.4 Advanced challenge actions

- `POST /api/challenges/learning/complete`
- `POST /api/challenges/daily/checkin`
- `GET /api/challenges/daily/streak`
- `POST /api/challenges/battle/create`
- `POST /api/challenges/battle/join`
- `POST /api/challenges/battle/complete`
- `POST /api/challenges/team/create`
- `POST /api/challenges/team/join`
- `POST /api/challenges/team/contribution`

### 5.5 7-day routes

- `GET /api/challenges/:challengeId/7-day/current`
- `POST /api/challenges/:challengeId/7-day/complete`
- `GET /api/challenges/:challengeId/7-day/progress`
- `GET /api/challenges/:challengeId/7-day/completion-status`
- `GET /api/challenges/:challengeId/7-day/leaderboard`
- `GET /api/challenges/:challengeId/7-day/my-rank`
- `GET /api/challenges/:challengeId/7-day/winner`
- `POST /api/challenges/:challengeId/7-day/finalize`

### 5.6 Monthly routes

- `GET /api/challenges/:challengeId/monthly/current`
- `GET /api/challenges/:challengeId/monthly/progress`
- `GET /api/challenges/:challengeId/monthly/completion-status`
- `POST /api/challenges/:challengeId/monthly/complete-day`
- `POST /api/challenges/:challengeId/monthly/finalize`

### 5.7 Leaderboards and winners

Generic:

- `GET /api/challenges/:challengeId/leaderboard`
- `GET /api/challenges/:challengeId/leaderboard/my-rank`

Winner retrieval:

- `GET /api/challenges/:challengeId/winner`
- `GET /api/challenges/:challengeId/weekly/winner`
- `GET /api/challenges/:challengeId/monthly/winner`
- `GET /api/challenges/:challengeId/highest-streak/winner`
- `GET /api/challenges/:challengeId/luckiest/winner`
- `GET /api/challenges/:challengeId/top-creator/winner`

Winner selection is admin/moderator protected:

- `POST /api/challenges/:challengeId/winner/select`
- `POST /api/challenges/:challengeId/weekly/winner/select`
- `POST /api/challenges/:challengeId/monthly/winner/select`
- `POST /api/challenges/:challengeId/highest-streak/winner/select`
- `POST /api/challenges/:challengeId/luckiest/winner/select`
- `POST /api/challenges/:challengeId/top-creator/winner/select`

## 6. Backend Execution Flow

### 6.1 Challenge discovery

1. Flutter calls overview/category/personalized APIs.
2. Backend loads active/published challenges from MongoDB.
3. Backend joins challenge records with `UserChallenge` data for the logged-in user.
4. User-specific fields such as `isJoined`, status, completed tasks, earned ROX, and earned XP are returned.
5. Category detail loads category metadata plus matching challenge templates.

### 6.2 Joining a challenge

1. Flutter calls `POST /:challengeId/join`.
2. Backend validates challenge existence, status, and ObjectId.
3. It creates or retrieves a unique `UserChallenge` record.
4. It creates `UserChallengeTask` records for active tasks.
5. It calculates expiry from challenge duration:
   - hours
   - days
   - weeks
   - monthly
6. Repeated joins return `alreadyJoined=true` instead of duplicating records.

The database uniqueness is enforced by `{userId, challengeId}` in `UserChallenge` and by `{userChallengeId, taskId, dayNumber}` in `UserChallengeTask`.

### 6.3 Task verification

`challengeVerificationService.js` verifies supported task types by checking authoritative database state rather than trusting Flutter.

Profile:

- profile name
- profile bio
- profile photo

Content:

- create post
- create reel
- like content
- comment content
- share content
- save content
- follow users
- gain followers

Challenge-specific:

- quiz completion
- quiz score
- learning completion
- daily check-in
- streak
- battle participation
- battle win
- team join
- team contribution

Verification updates task progress. On completion it calls the reward engine. The verification/reward operation is intended to be atomic through MongoDB sessions and transactions.

### 6.4 Reward engine

`rewardEngineService.js` is the authoritative ROX/XP reward processor.

Guarantees:

- ROX/XP values come from `ChallengeTask`, not the client.
- One task reward is issued only once.
- `UserChallengeTask.rewardIssued` prevents duplicate payout.
- ROX user balance, task state, challenge totals, and ledger are updated together.
- MongoDB transaction rollback protects against partial updates.
- `RoxTransaction.idempotencyKey` prevents duplicate ledger entries.

Task reward ledger key format: `task_reward:<UserChallengeTaskId>`.

Challenge completion is calculated after required tasks are completed. Required task counts determine whether the challenge is complete.

### 6.5 Quiz flow

1. Flutter sends challenge/task ID to start quiz.
2. Backend validates the participation, task, and quiz configuration.
3. An active `QuizAttempt` is reused or a new attempt is created.
4. Questions come from the challenge template or challenge quiz service.
5. Answers are submitted with question ID and selected answer.
6. Backend calculates score and pass state.
7. Completed attempts become evidence for `QUIZ_COMPLETE` / `QUIZ_SCORE` verification.
8. At most one active started attempt is allowed per challenge/task by a partial unique index.

### 6.6 7-day flow

The 7-day service maintains day numbers 1-7 and per-day task progress.

1. Joining creates the participation and associated task/day records.
2. Current-day progress is calculated from challenge timing and completion records.
3. Tasks completed on a day are synced to `UserChallengeDailyProgress`.
4. The day is marked completed/missed/pending/locked based on task completion and dates.
5. Finalization checks that the participant is eligible.
6. Final completion issues the overall challenge reward where configured.
7. Leaderboard is ranked primarily by completed days/percentage.
8. Official winner can be selected and persisted in `ChallengeWinner`.

### 6.7 Monthly flow

The monthly service supports a challenge window of up to 30 days.

1. It calculates the challenge start/end window.
2. It determines current day and expired status.
3. It creates or synchronizes daily task records.
4. Daily progress records track completed task count and total task count.
5. Progress reports completed, missed, pending, current, and locked days.
6. Completion only becomes eligible when the required all-days/task conditions are met.
7. Finalization issues the configured challenge reward once.
8. Generic leaderboard and rank routes expose monthly participant totals.

### 6.8 Advanced actions

Learning:

- Validates learning ID.
- Creates or updates `UserLearningProgress`.
- Sets status completed and progress 100.

Daily check-in:

- One record per user per calendar day.
- Existing check-in is reported as already checked in.
- First check-in of a day updates user streak.

Streak:

- Same-day check-in does not increase streak twice.
- Consecutive yesterday/today increments current streak.
- Missing a day resets streak to 1.
- Best streak is retained.

Battle:

- Creates challenger/opponent pair and battle participants.
- Pending, joined, active, completed, cancelled states are used by battle models/services.
- Completion requires battle and winner IDs and stores challenger/opponent scores.

Team:

- Creates team and leader/member records.
- Supports join/already joined behavior.
- Records team contributions against team tasks.

### 6.9 Leaderboard and winner flow

Generic leaderboard:

- Aggregates `UserChallenge`, completion counts, ROX, XP, and completion percentage.
- Supports rank and current-user rank.

Winner types:

- `challenge`
- `weekly`
- `monthly`
- `highest_streak`
- `luckiest`
- `top_creator`

Winner selection stores an immutable audit snapshot of rank and winning metrics. A unique index allows only one winner per `{challengeId, winnerType}`.

### 6.10 Reward purchase flow

1. Flutter gets the active catalog and reward detail.
2. Backend validates reward existence, active status, time window, stock, limits, and existing owned quantity.
3. Backend checks user ROX balance.
4. Backend deducts ROX and creates an atomic purchase record.
5. Stock is decremented for limited stock rewards.
6. Purchase status/fulfillment status is recorded.
7. A ROX ledger transaction records redemption.
8. Idempotency key prevents duplicate processing.
9. In-app rewards may be fulfilled automatically; real-world rewards may remain pending for manual fulfillment.

## 7. Backend Challenge Models

### Challenge domain

- `ChallengeTemplate.js`
  - Challenge title, category, description, difficulty, type, lifecycle status, duration, task mode, dates, rewards, image, feature flag, quiz questions, and daily steps.

- `ChallengeTask.js`
  - One task belonging to a challenge.
  - Supported task types are listed in Section 10.
  - Contains target, unit, verification rule, ROX/XP, required flag, order, and active status.

- `UserChallenge.js`
  - Per-user/per-challenge participation.
  - Status, join/expiry/completion dates, earned totals, task counts, and reward claim state.

- `UserChallengeTask.js`
  - Per-user/per-task/per-day progress.
  - Progress, status, evidence, completion/verification times, and reward-issued state.

- `UserChallengeDailyProgress.js`
  - Per-user/per-challenge/per-day status.
  - Tracks date, pending/completed/missed state, and task counts.

- `ChallengeCategoryMeta.js`
  - Category ID and display metadata.
  - Includes title, tagline, subtitle, participant/challenge counts, rating, colors, icon, hero type, order, and active state.

- `ChallengeWinner.js`
  - Winner record by challenge and winner type.
  - Stores winner user, participation, rank, metrics snapshot, selection time, and status.

- `QuizAttempt.js`
  - Quiz participant attempt, answers, question counts, correct answers, score, status, and timestamps.

- `ShareEvent.js`
  - Records share actions used as possible challenge evidence.

### Advanced challenge models

- `Battle.js`
- `BattleParticipant.js`
- Team models: `Team.js`, `TeamMember.js`, `TeamContribution.js`
- Learning: `UserLearningProgress.js`
- Daily check-in: `DailyCheckin.js`
- Streak: `UserStreak.js`

These are part of the challenge implementation even though they live outside the challenge folder. Their purpose is to persist battles, teams, learning completion, check-ins, and streak progress used by task verification.

### Reward models

- `RewardStore.js`
- `RewardPurchase.js`
- `RoxTransaction.js`

They store the reward catalog, purchase history/status, stock, fulfillment, balance ledger, and idempotency.

## 8. Admin Challenge System

The React admin panel is at `yaarox_admin/src/pages/Challenges.jsx`.

Admin Challenge UI tabs:

- Templates
- Admin-controlled missions
- Winner selection

Template operations:

- `GET /api/admin/challenges`
- `POST /api/admin/challenges`
- `PUT /api/admin/challenges/:id`
- `DELETE /api/admin/challenges/:id`

Mission operations:

- `POST /api/admin/challenge-missions`
- `GET /api/admin/challenge-missions`
- `GET /api/admin/challenge-missions/:challengeId`
- `PATCH /api/admin/challenge-missions/:challengeId/publish`
- `PATCH /api/admin/challenge-missions/:challengeId/unpublish`

Admin template/mission controls configure category, difficulty, type, status, duration, task mode, task definitions, rewards, featured state, and image.

Admin routes are behind `protect` and `requireAdmin`; specific super-admin routes exist for staff role operations.

Winner selection routes are role protected with `requireAdmin`. They allow moderator/admin/super-admin winner updates.

There are also admin reward routes under `/api/admin/rewards` for reward create/list/detail/update/activate/deactivate/stock operations.

## 9. Categories

The backend and admin define eight challenge categories:

1. `tech_coding` - Tech & Coding
2. `reels_video` - Reels & Video & Profile
3. `quiz_knowledge` - Quiz & Knowledge
4. `social` - Social
5. `battle` - Battle
6. `team` - Team
7. `learn` - Learn
8. `daily` - Daily

Category metadata is stored in `ChallengeCategoryMeta`; the Flutter category service loads it directly from `/api/challenges/categories` and `/api/challenges/categories/:categoryId`.

`category_data.dart` contains matching static metadata and must be treated as legacy/local UI fallback data, not the database authority.

## 10. Challenge Task Types

The backend `ChallengeTask` model currently supports:

- `PROFILE_NAME`
- `PROFILE_BIO`
- `PROFILE_PHOTO`
- `CREATE_POST`
- `CREATE_REEL`
- `LIKE_CONTENT`
- `COMMENT_CONTENT`
- `SHARE_CONTENT`
- `SAVE_CONTENT`
- `FOLLOW_USERS`
- `GAIN_FOLLOWERS`
- `QUIZ_COMPLETE`
- `QUIZ_SCORE`
- `LEARNING_COMPLETE`
- `DAILY_CHECKIN`
- `STREAK`
- `BATTLE_PARTICIPATION`
- `BATTLE_WIN`
- `TEAM_JOIN`
- `TEAM_CONTRIBUTION`

Task status values:

- `locked`
- `available`
- `in_progress`
- `pending_verification`
- `completed`
- `failed`

Challenge participation status values:

- `joined`
- `in_progress`
- `completed`
- `expired`
- `abandoned`

Challenge template types:

- `fixed`
- `personalized`
- `ai_recommended`

Challenge lifecycle values:

- `draft`
- `published`
- `active`
- `completed`
- `expired`
- `archived`

Difficulty values:

- `easy`
- `medium`
- `hard`
- `expert`

Duration units:

- `hours`
- `days`
- `weeks`
- `monthly`

Task modes:

- `single`
- `daily`

## 11. Personalized Missions

Personalized missions are generated from authoritative user state.

Current rules:

1. Missing full name -> `PROFILE_NAME`
2. Missing bio -> `PROFILE_BIO`
3. Missing profile photo -> `PROFILE_PHOTO`
4. No non-deleted post -> `CREATE_POST`
5. No published reel -> `CREATE_REEL`

They are ordered by priority and shown through `/api/challenges/personalized`.

Personalized challenge templates filter their tasks to mission types applicable to the current user. Personalized mission generation decides what to show; verification still uses the real database/service verification layer.

## 12. Seeds and Test Data

Backend seed utilities:

- `seeds/challengeSeed.js`
  - Creates challenge templates/tasks and supporting sample challenge data.

- `seeds/seedChallengeDatapast.js`
  - Seeds category metadata and challenge templates.

- `seeds/seedAdvancedChallenges.js`
  - Creates an advanced fixed challenge with learning, streak, battle, and team activities.

- `seeds/seedSevenDayChallenge.js`
  - Creates a 7-day consistency challenge.

- `seeds/seedMonthlyChallenge.js`
  - Creates/removes monthly test challenge data and sample task definitions.

- `utils/challengeSeed.js`
  - Called during server startup.
  - Currently contains a placeholder implementation that performs no seed operation.

The server also tries to run `seedChallengeTemplates()` after MongoDB connection. `utils/challengeSeed.js` currently makes startup safe but does not add challenge data.

## 13. Backend Services

Main challenge services:

- `challengeVerificationService.js`
- `rewardEngineService.js`
- `advancedChallengeService.js`
- `personalizedMissionService.js`
- `challengeAdminMissionService.js`
- `challengeDailyProgressService.js`
- `monthlyChallengeDailyProgressService.js`
- `monthlyChallengeCompletionService.js`
- `sevenDayCompletionService.js`
- `sevenDayLeaderboardService.js`
- `sevenDayWinnerService.js`
- `leaderboardService.js`
- `winnerService.js`
- `quizService.js`

Reward services:

- `rewardStoreService.js`
- `rewardStorePurchaseService.js`
- `rewardStoreAdminService.js`

These services separate HTTP handling/controllers from database verification, reward issuance, leaderboard calculations, winner selection, daily/monthly synchronization, and reward purchase economics.

## 14. Backend Controllers

- `challengeController.js`
- `advancedChallengeController.js`
- `challengeDailyProgressController.js`
- `monthlyChallengeController.js`
- `sevenDayCompletionController.js`
- `sevenDayLeaderboardController.js`
- `sevenDayWinnerController.js`
- `leaderboardController.js`
- `winnerController.js`
- `quizController.js`
- `challengeAdminMissionController.js`
- `rewardStoreController.js`
- `rewardStoreAdminController.js`
- `adminController.js`

## 15. Tests

Challenge-related tests are present in `yaarox_backend/tests/yaarox_tests_backup/`.

The backup suite includes coverage for:

- 7-day final rewards
- missed 7-day days
- monthly challenge master flows
- monthly day 2 check-ins
- monthly day 2 completion
- monthly learning streak
- monthly unlocking
- monthly verification
- monthly task records
- generic/weekly/monthly/highest-streak/luckiest/top-creator winners
- leaderboard APIs
- winner selection
- concurrency behavior

These tests are under a `yaarox_tests_backup` directory and may not be active in the normal test root. They document intended/previously validated challenge behavior and should be considered integration/regression evidence rather than active default test configuration unless the project runner explicitly includes them.

## 16. Authentication and Security Behavior

- Challenge discovery categories is public.
- Most challenge data and actions use JWT `protect`.
- Winner selection and admin challenge operations require admin/moderator role middleware.
- Admin challenge routes additionally validate ObjectIds.
- Reward catalog/purchase routes use `protect`.
- The backend uses CORS allowlisting, JSON/urlencoded body limits, 60-second request timeout, and global error handling.
- Reward and task rewards use server-side authoritative values.
- Repeated task verification/reward issue is protected by reward-issued/idempotency state.
- Repeated challenge join is blocked by unique participation index.
- Repeated active quiz attempts are protected by partial unique index.
- Winner uniqueness is enforced by challenge/type index.

## 17. ROX and XP

ROX is the redeemable challenge currency.

XP is the experience/progression value.

Sources:

- Individual task rewards (`ChallengeTask.roxReward/xpReward`)
- Final 7-day/monthly challenge reward
- Quiz reward handling
- Winner reward fields

ROX is stored on `User` and recorded in `RoxTransaction`.

The ROX ledger types include:

- `challenge_reward`
- `task_reward`
- `reward_redemption`
- `creator_boost`
- `streak_freeze`
- `admin_adjustment`
- `refund`

## 18. Important Cross-File Dependencies

- `challenge_page.dart` is the challenge root and decides navigation to category, 7-day, monthly, detail, and reward screens.
- Category cards depend on `challenge_category_service.dart`.
- Generic challenge data depends on `ChallengeTemplate`, `ChallengeTask`, `UserChallenge`, and `UserChallengeTask`.
- Task Verify depends on `challengeVerificationService.js` and `rewardEngineService.js`.
- Daily/7-day progress depends on `UserChallengeDailyProgress` and `UserChallengeTask`.
- Monthly progress depends on monthly progress/completion services.
- Leaderboards depend on leaderboard service and cached Flutter leaderboards.
- Winners depend on `ChallengeWinner` and winner service/controller.
- Quiz tasks depend on `ChallengeTemplate.quizQuestions` or quiz service data plus `QuizAttempt`.
- Reward store depends on reward catalog/purchase/ledger models and the same authenticated user.
- Admin challenge controls depend on admin routes, challenge admin mission service, and legacy `adminController` challenge CRUD.

## 19. Current Implementation Notes

- Category IDs are centralized as eight IDs and should match seed/admin/category metadata.
- `category_data.dart` is static/local and is not the backend's source of truth.
- `utils/challengeSeed.js` is a startup hook but currently does nothing.
- Several specialized seed files exist and must be run manually if sample data is needed.
- Challenge, leaderboard, winner, and reward operations require MongoDB; offline fallback is mostly limited to Flutter caching and UI error states.
- SharedPreferences cache is for 7-day/monthly live data; it is not an offline database for challenge joining/task verification.
- The reward store is protected and uses idempotency for purchases.
- Admin Missions and legacy Challenge Templates are separate creation surfaces both backed by challenge/admin APIs.
