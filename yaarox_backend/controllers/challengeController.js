import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import User from '../models/User.js';
import { sendError, sendSuccess } from '../utils/response.js';

const ensureUserChallenge = async (userId) => {
  let progress = await UserChallenge.findOne({ userId });

  if (!progress) {
    const templates = await ChallengeTemplate.find({ isActive: true }).sort({ order: 1, createdAt: 1 });
    const items = templates.map((template) => ({
      challengeId: template.slug,
      category: template.category,
      title: template.title,
      description: template.description,
      icon: template.icon,
      type: template.type,
      targetProgress: template.targetProgress,
      xpReward: template.xpReward,
      coinReward: template.coinReward,
      rewardText: template.rewardText,
      isUnlocked: template.isUnlocked,
      metadata: template.metadata || {},
    }));

    progress = await UserChallenge.create({ userId, items });
  }

  return progress;
};

const normalizeChallengeItem = (item) => {
  if (!item) return item;

  const progress = item.targetProgress > 0 ? Math.min(item.currentProgress / item.targetProgress, 1) : 0;

  return {
    challengeId: item.challengeId,
    category: item.category,
    title: item.title,
    description: item.description,
    icon: item.icon,
    type: item.type,
    currentProgress: item.currentProgress,
    targetProgress: item.targetProgress,
    progress,
    xpReward: item.xpReward,
    coinReward: item.coinReward,
    rewardText: item.rewardText,
    isCompleted: item.isCompleted,
    isClaimed: item.isClaimed,
    isUnlocked: item.isUnlocked,
    metadata: item.metadata || {},
  };
};

export const getChallengeOverview = async (req, res) => {
  try {
    const userId = req.user.id;
    const progress = await ensureUserChallenge(userId);

    const categories = progress.items.reduce(
      (acc, item) => {
        const category = item.category || 'daily';
        if (!acc[category]) acc[category] = [];
        acc[category].push(normalizeChallengeItem(item));
        return acc;
      },
      {},
    );

    return sendSuccess(res, 'Challenge overview fetched successfully.', {
      overview: {
        xp: progress.xp,
        coins: progress.coins,
        level: progress.level,
        rank: progress.rank,
        rankPoints: progress.rankPoints,
      },
      categories,
    }, 200, { data: { overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints }, categories } });
  } catch (error) {
    console.error('Get challenge overview error:', error.message);
    return sendError(res, 'Error fetching challenge overview', 500);
  }
};

export const updateChallengeProgress = async (req, res) => {
  try {
    const userId = req.user.id;
    const { challengeId } = req.params;
    const { delta, currentProgress, markCompleted } = req.body;

    if (delta === undefined && currentProgress === undefined && !markCompleted) {
      return sendError(res, 'No progress update provided', 400);
    }

    const progress = await ensureUserChallenge(userId);
    const item = progress.items.find((item) => item.challengeId === challengeId);

    if (!item) {
      return sendError(res, 'Challenge not found', 404);
    }

    if (markCompleted) {
      item.currentProgress = item.targetProgress;
      item.isCompleted = true;
    }

    if (typeof currentProgress === 'number') {
      item.currentProgress = Math.max(0, Math.min(currentProgress, item.targetProgress));
      item.isCompleted = item.currentProgress >= item.targetProgress;
    }

    if (typeof delta === 'number') {
      item.currentProgress = Math.max(0, item.currentProgress + delta);
      item.isCompleted = item.currentProgress >= item.targetProgress;
    }

    if (item.isCompleted && !item.isClaimed) {
      item.isClaimed = false;
    }

    await progress.save();
    return sendSuccess(res, 'Challenge progress updated successfully.', normalizeChallengeItem(item), 200, { challenge: normalizeChallengeItem(item) });
  } catch (error) {
    console.error('Update challenge progress error:', error.message);
    return sendError(res, 'Error updating challenge progress', 500);
  }
};

export const claimChallengeReward = async (req, res) => {
  try {
    const userId = req.user.id;
    const { challengeId } = req.params;

    const progress = await ensureUserChallenge(userId);
    const item = progress.items.find((item) => item.challengeId === challengeId);

    if (!item) {
      return sendError(res, 'Challenge not found', 404);
    }

    if (!item.isCompleted) {
      return sendError(res, 'Challenge is not completed yet', 400);
    }

    if (item.isClaimed) {
      return sendError(res, 'Reward already claimed', 400);
    }

    item.isClaimed = true;
    progress.xp += item.xpReward;
    progress.coins += item.coinReward;
    progress.rankPoints += item.xpReward + item.coinReward;

    if (progress.rankPoints >= 5000) {
      progress.rank = 'Legend';
      progress.level = Math.max(progress.level, 18);
    } else if (progress.rankPoints >= 2500) {
      progress.rank = 'Champion';
      progress.level = Math.max(progress.level, 12);
    } else if (progress.rankPoints >= 1000) {
      progress.rank = 'Creator';
      progress.level = Math.max(progress.level, 8);
    }

    await progress.save();

    return sendSuccess(res, 'Reward claimed successfully.', { challenge: normalizeChallengeItem(item), overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints } }, 200, { challenge: normalizeChallengeItem(item), overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints } });
  } catch (error) {
    console.error('Claim challenge reward error:', error.message);
    return sendError(res, 'Error claiming challenge reward', 500);
  }
};

export const getChallengeProgress = async (req, res) => {
  try {
    const userId = req.user.id;
    const progress = await ensureUserChallenge(userId);
    return sendSuccess(res, 'Challenge progress fetched successfully.', { overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints }, items: progress.items.map(normalizeChallengeItem) }, 200, { overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints }, items: progress.items.map(normalizeChallengeItem) });
  } catch (error) {
    console.error('Get challenge progress error:', error.message);
    return sendError(res, 'Error fetching challenge progress', 500);
  }
};

export const resetChallenges = async (req, res) => {
  try {
    const userId = req.user.id;
    const progress = await ensureUserChallenge(userId);
    progress.items.forEach((item) => {
      item.currentProgress = 0;
      item.isCompleted = false;
      item.isClaimed = false;
    });
    progress.xp = 0;
    progress.coins = 0;
    progress.level = 1;
    progress.rank = 'Rookie';
    progress.rankPoints = 0;
    await progress.save();
    return sendSuccess(res, 'Challenges reset successfully.', { overview: { xp: progress.xp, coins: progress.coins, level: progress.level, rank: progress.rank, rankPoints: progress.rankPoints }, items: progress.items.map(normalizeChallengeItem) });
  } catch (error) {
    console.error('Reset challenges error:', error.message);
    return sendError(res, 'Error resetting challenges', 500);
  }
};
