import mongoose from 'mongoose';

import User from '../models/User.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import QuizAttempt from '../models/QuizAttempt.js';
import ShareEvent from '../models/ShareEvent.js';
import {
  verifyLearningComplete,
  verifyDailyCheckin,
  verifyStreak,
  verifyBattleParticipation,
  verifyBattleWin,
  verifyTeamJoin,
  verifyTeamContribution,
} from './advancedChallengeService.js';



const DEFAULT_FULL_NAME = 'Yaarox Member';

const normalizeText = (value) => {
  if (typeof value !== 'string') {
    return '';
  }

  return value.trim();
};

/*
|--------------------------------------------------------------------------
| PROFILE
|--------------------------------------------------------------------------
*/

const verifyProfileName = async (user) => {
  const fullName = normalizeText(user.fullName);

  const completed =
    fullName.length > 0 &&
    fullName !== DEFAULT_FULL_NAME;

  return {
    completed,
    currentProgress: completed ? 1 : 0,
    targetProgress: 1,
    evidenceType: 'user_profile',
    evidenceId: user._id,
  };
};

const verifyProfileBio = async (user) => {
  const bio = normalizeText(user.bio);

  const completed = bio.length > 0;

  return {
    completed,
    currentProgress: completed ? 1 : 0,
    targetProgress: 1,
    evidenceType: 'user_profile',
    evidenceId: user._id,
  };
};

const verifyProfilePhoto = async (user) => {
  const profilePicture =
    normalizeText(user.profilePicture);

  const completed = profilePicture.length > 0;

  return {
    completed,
    currentProgress: completed ? 1 : 0,
    targetProgress: 1,
    evidenceType: 'user_profile',
    evidenceId: user._id,
  };
};

/*
|--------------------------------------------------------------------------
| CREATE POST
|--------------------------------------------------------------------------
*/

const verifyCreatePost = async (userId, target) => {
  const count = await Post.countDocuments({
    userId,
    isDeleted: { $ne: true },
  });

  return {
    completed: count >= target,
    currentProgress: Math.min(count, target),
    targetProgress: target,
    evidenceType: 'post',
  };
};

/*
|--------------------------------------------------------------------------
| CREATE REEL
|--------------------------------------------------------------------------
*/

const verifyCreateReel = async (userId, target) => {
  const count = await Reel.countDocuments({
    userId,
    status: 'published',
  });

  return {
    completed: count >= target,
    currentProgress: Math.min(count, target),
    targetProgress: target,
    evidenceType: 'reel',
  };
};

/*
|--------------------------------------------------------------------------
| LIKE CONTENT
|--------------------------------------------------------------------------
|
| Counts unique posts + reels liked by this user.
|
*/

const verifyLikeContent = async (userId, target) => {
  const [postCount, reelCount] = await Promise.all([
    Post.countDocuments({
      likedBy: userId,
      isDeleted: { $ne: true },
    }),

    Reel.countDocuments({
      likedBy: userId,
      status: 'published',
    }),
  ]);

  const total = postCount + reelCount;

  return {
    completed: total >= target,
    currentProgress: Math.min(total, target),
    targetProgress: target,
    evidenceType: 'content_like',
  };
};

/*
|--------------------------------------------------------------------------
| COMMENT CONTENT
|--------------------------------------------------------------------------
*/

const verifyCommentContent = async (userId, target) => {
  const [postResult, reelResult] = await Promise.all([
    Post.aggregate([
      {
        $unwind: '$comments',
      },
      {
        $match: {
          'comments.userId': new mongoose.Types.ObjectId(userId),
          isDeleted: { $ne: true },
        },
      },
      {
        $count: 'count',
      },
    ]),

    Reel.aggregate([
      {
        $unwind: '$comments',
      },
      {
        $match: {
          'comments.userId': new mongoose.Types.ObjectId(userId),
          status: 'published',
        },
      },
      {
        $count: 'count',
      },
    ]),
  ]);

  const postCount = postResult[0]?.count || 0;
  const reelCount = reelResult[0]?.count || 0;

  const total = postCount + reelCount;

  return {
    completed: total >= target,
    currentProgress: Math.min(total, target),
    targetProgress: target,
    evidenceType: 'content_comment',
  };
};

/*
|--------------------------------------------------------------------------
| QUIZ COMPLETE
|--------------------------------------------------------------------------
*/

const verifyQuizComplete = async (
  userId,
  task,
  userChallengeId,
  joinedAt
) => {
  if (!userId) {
    throw new Error('User ID is required for quiz verification');
  }

  if (!userChallengeId) {
    throw new Error(
      'User challenge ID is required for quiz verification'
    );
  }

  if (!task?._id) {
    throw new Error(
      'Challenge task ID is required for quiz verification'
    );
  }

  if (!task.challengeId) {
    throw new Error(
      'Challenge ID is required for quiz verification'
    );
  }

  const query = {
    userId,
    userChallengeId,
    challengeId: task.challengeId,
    taskId: task._id,
    status: 'completed',
  };

  if (joinedAt) {
    query.startedAt = {
      $gte: joinedAt,
    };
  }

  const latestAttempt =
    await QuizAttempt.findOne(query)
      .sort({
        completedAt: -1,
      })
      .lean();

  if (!latestAttempt) {
    return {
      completed: false,
      currentProgress: 0,
      targetProgress: 1,
      evidenceType: 'quiz_attempt',
      evidenceId: null,
    };
  }

  return {
    completed: true,
    currentProgress: 1,
    targetProgress: 1,
    evidenceType: 'quiz_attempt',
    evidenceId: latestAttempt._id,
  };
};
/*
|--------------------------------------------------------------------------
| QUIZ SCORE
|--------------------------------------------------------------------------
*/

const verifyQuizScore = async (
  userId,
  task,
  userChallengeId,
  joinedAt
) => {
  if (!userId) {
    throw new Error('User ID is required for quiz verification');
  }

  if (!userChallengeId) {
    throw new Error(
      'User challenge ID is required for quiz verification'
    );
  }

  if (!task?._id) {
    throw new Error(
      'Challenge task ID is required for quiz verification'
    );
  }

  if (!task.challengeId) {
    throw new Error(
      'Challenge ID is required for quiz verification'
    );
  }

  const target = Number(task.target);

  if (!Number.isFinite(target) || target <= 0) {
    throw new Error('Invalid quiz score target');
  }

  if (target > 100) {
    throw new Error(
      'Quiz score target cannot exceed 100'
    );
  }

  const query = {
    userId,
    userChallengeId,
    challengeId: task.challengeId,
    status: 'completed',
  };

  if (joinedAt) {
    query.startedAt = {
      $gte: joinedAt,
    };
  }

  const latestAttempt =
    await QuizAttempt.findOne(query)
      .sort({
        completedAt: -1,
      })
      .lean();

  if (!latestAttempt) {
    return {
      completed: false,
      currentProgress: 0,
      targetProgress: target,
      evidenceType: 'quiz_attempt',
      evidenceId: null,
    };
  }

  const score = Number(latestAttempt.score);

  if (
    !Number.isFinite(score) ||
    score < 0 ||
    score > 100
  ) {
    throw new Error(
      'Invalid quiz attempt score stored in database'
    );
  }

  return {
    completed: score >= target,
    currentProgress: Math.min(score, target),
    targetProgress: target,
    evidenceType: 'quiz_attempt',
    evidenceId: latestAttempt._id,
  };
};
/*
|--------------------------------------------------------------------------
| SHARE CONTENT
|--------------------------------------------------------------------------
|
| Current Post/Reel models only store total share count.
| They do NOT store who shared the content.
|
| Therefore we CANNOT safely verify user-specific shares yet.
|
*/

const verifyShareContent = async (
  userId,
  target,
  joinedAt
) => {
  if (!userId) {
    throw new Error('User ID is required');
  }

  const shareQuery = {
    userId,
  };

  if (joinedAt) {
    shareQuery.createdAt = {
      $gte: joinedAt,
    };
  }

  const shareCount = await ShareEvent.countDocuments(
    shareQuery
  );

  return {
    completed: shareCount >= target,
    currentProgress: Math.min(
      shareCount,
      target
    ),
    targetProgress: target,
    evidenceType: 'share_event',
  };
};

/*
|--------------------------------------------------------------------------
| GAIN FOLLOWERS
|--------------------------------------------------------------------------
*/

const verifyGainFollowers = async (user, target) => {
  const followersCount = Number(user.followers || 0);

  return {
    completed: followersCount >= target,
    currentProgress: Math.min(
      followersCount,
      target
    ),
    targetProgress: target,
    evidenceType: 'user_followers',
  };
};

/*
|--------------------------------------------------------------------------
| MAIN VERIFICATION
|--------------------------------------------------------------------------
*/

export const verifyChallengeTask = async (
  userId,
  task,
  joinedAt,
  userChallengeId
) => {
  if (!userId) {
    throw new Error('User ID is required');
  }

  if (!task || !task.type) {
    throw new Error('Challenge task is required');
  }

  const user = await User.findById(userId).select(
    '_id fullName bio profilePicture posts reels followers following savedPosts savedReels followingList'
  );

  if (!user) {
    throw new Error('User not found');
  }

  const taskTarget =
    Number(task.target) > 0
      ? Number(task.target)
      : 1;

  let result;

  switch (task.type) {

    /*
    |----------------------------------------------------------------------
    | Profile
    |----------------------------------------------------------------------
    */

    case 'PROFILE_NAME':
      result = await verifyProfileName(user);
      break;

    case 'PROFILE_BIO':
      result = await verifyProfileBio(user);
      break;

    case 'PROFILE_PHOTO':
      result = await verifyProfilePhoto(user);
      break;

    /*
    |----------------------------------------------------------------------
    | Content Creation
    |----------------------------------------------------------------------
    */

    case 'CREATE_POST':
      result = await verifyCreatePost(
        userId,
        taskTarget
      );
      break;

    case 'CREATE_REEL':
      result = await verifyCreateReel(
        userId,
        taskTarget
      );
      break;

    /*
    |----------------------------------------------------------------------
    | Engagement
    |----------------------------------------------------------------------
    */

    case 'LIKE_CONTENT':
      result = await verifyLikeContent(
        userId,
        taskTarget
      );
      break;

    case 'COMMENT_CONTENT':
      result = await verifyCommentContent(
        userId,
        taskTarget
      );
      break;

    case 'SHARE_CONTENT':
      result = await verifyShareContent(
        userId,
        taskTarget,
        joinedAt
      );
      break;

    case 'SAVE_CONTENT':
      result = await verifySaveContent(
        user,
        taskTarget
      );
      break;

    /*
    |----------------------------------------------------------------------
    | Social
    |----------------------------------------------------------------------
    */

    case 'FOLLOW_USERS':
      result = await verifyFollowUsers(
        user,
        taskTarget
      );
      break;

    case 'GAIN_FOLLOWERS':
      result = await verifyGainFollowers(
        user,
        taskTarget
      );
      break;

    case 'QUIZ_COMPLETE':
      result = await verifyQuizComplete(
        userId,
        task,
        userChallengeId,
        joinedAt
      );
      break;

    case 'QUIZ_SCORE':
      result = await verifyQuizScore(
        userId,
        task,
        userChallengeId,
        joinedAt
      );
      break;

    /*
    |--------------------------------------------------------------------------
    | Learning
    |--------------------------------------------------------------------------
    */

    case 'LEARNING_COMPLETE':
      result = await verifyLearningComplete(
        userId,
        task,
        userChallengeId,
        joinedAt
      );
      break;

    /*
    |--------------------------------------------------------------------------
    | Daily
    |--------------------------------------------------------------------------
    */

    case 'DAILY_CHECKIN':
      result = await verifyDailyCheckin(
        userId,
        task,
        userChallengeId,
        joinedAt
      );
      break;

    /*
    |--------------------------------------------------------------------------
    | Streak
    |--------------------------------------------------------------------------
    */

    case 'STREAK':
      result = await verifyStreak(
        userId,
        task,
        userChallengeId
      );
      break;

    /*
    |--------------------------------------------------------------------------
    | Battle
    |--------------------------------------------------------------------------
    */

    case 'BATTLE_PARTICIPATION':
      result =
        await verifyBattleParticipation(
          userId,
          task
        );
      break;

    case 'BATTLE_WIN':
      result =
        await verifyBattleWin(
          userId,
          task
        );
      break;

    /*
    |--------------------------------------------------------------------------
    | Team
    |--------------------------------------------------------------------------
    */

    case 'TEAM_JOIN':
      result = await verifyTeamJoin(
        userId,
        task
      );
      break;

    case 'TEAM_CONTRIBUTION':
      result =
        await verifyTeamContribution(
          userId,
          task
        );
      break;

    default:
      throw new Error(
        `Unsupported challenge task type: ${task.type}`
      );
  }

  const currentProgress = Math.min(
    Number(result.currentProgress) || 0,
    taskTarget
  );

  const completed =
    currentProgress >= taskTarget;

  return {
    verified: completed,

    currentProgress,

    targetProgress: taskTarget,

    status: completed
      ? 'completed'
      : 'in_progress',

    evidenceType:
      result.evidenceType || null,

    evidenceId:
      result.evidenceId || null,
  };
};

export default verifyChallengeTask;
