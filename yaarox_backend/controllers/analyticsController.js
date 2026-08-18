import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import DailyAnalytics from '../models/DailyAnalytics.js';
import { buildContentAnalyticsSummary } from '../utils/analytics.js';

const normalizeNumber = (initialValue, fallback = 0) => {
  const num = Number(initialValue ?? fallback);
  return Number.isFinite(num) ? num : fallback;
};

const buildDailySeries = (items = [], metric = 'views') => {
  const sorted = [...items].sort((a, b) => a.date.localeCompare(b.date));
  return sorted.map((entry) => ({
    date: entry.date,
    initialValue: normalizeNumber(entry[metric], 0),
  }));
};

const buildGrowthSnapshot = (dailyItems = [], metric = 'views') => {
  const sorted = [...dailyItems].sort((a, b) => a.date.localeCompare(b.date));
  const latest = sorted[sorted.length - 1];
  const previous = sorted[sorted.length - 2];
  const latestinitialValue = normalizeNumber(latest?.[metric], 0);
  const previousinitialValue = normalizeNumber(previous?.[metric], 0);
  const change = previousinitialValue > 0 ? latestinitialValue - previousinitialValue : latestinitialValue;
  return {
    today: latestinitialValue,
    yesterday: previousinitialValue,
    last7Days: sorted.slice(-7).reduce((sum, item) => sum + normalizeNumber(item[metric], 0), 0),
    last30Days: sorted.slice(-30).reduce((sum, item) => sum + normalizeNumber(item[metric], 0), 0),
    change,
  };
};

const getAnalyticsPayload = async ({ ownerId, contentType, contentId }) => {
  const query = contentId ? { _id: contentId } : { userId: ownerId };
  const sourceModel = contentType === 'reel' ? Reel : Post;
  const docs = await sourceModel.find(query).sort({ createdAt: -1 });

  if (!docs.length) {
    return {
      summary: buildContentAnalyticsSummary({}, { contentType }),
      items: [],
      daily: [],
      growth: {
        today: 0,
        yesterday: 0,
        last7Days: 0,
        last30Days: 0,
        change: 0,
      },
      audience: {
        newViewers: 0,
        returningViewers: 0,
      },
    };
  }

  const analyticsItems = docs.map((doc) => ({
    _id: doc._id,
    contentType,
    createdAt: doc.createdAt,
    totalViews: normalizeNumber(doc.views, 0),
    uniqueViewers: normalizeNumber(doc.uniqueViews, 0),
    repeatViews: normalizeNumber(doc.repeatViews, 0),
    likes: normalizeNumber(doc.likes, 0),
    comments: normalizeNumber(doc.commentsCount ?? doc.comments?.length ?? 0, 0),
    shares: normalizeNumber(doc.shareCount ?? doc.shares, 0),
    saves: normalizeNumber(doc.saveCount ?? doc.saves, 0),
    totalWatchTime: normalizeNumber(doc.totalWatchTime, 0),
    averageWatchTime: normalizeNumber(doc.averageWatchTime, 0),
    completionRate: normalizeNumber(doc.completionRate, 0),
    rewatchCount: normalizeNumber(doc.rewatchCount ?? doc.repeatViews, 0),
    reach: normalizeNumber(doc.reach, 0),
    impressions: normalizeNumber(doc.impressions, 0),
  }));

  const totals = analyticsItems.reduce(
    (acc, item) => ({
      totalViews: acc.totalViews + item.totalViews,
      uniqueViewers: acc.uniqueViewers + item.uniqueViewers,
      repeatViews: acc.repeatViews + item.repeatViews,
      likes: acc.likes + item.likes,
      comments: acc.comments + item.comments,
      shares: acc.shares + item.shares,
      saves: acc.saves + item.saves,
      totalWatchTime: acc.totalWatchTime + item.totalWatchTime,
      completionRate: acc.completionRate + item.completionRate,
      rewatchCount: acc.rewatchCount + item.rewatchCount,
      reach: acc.reach + item.reach,
      impressions: acc.impressions + item.impressions,
    }),
    {
      totalViews: 0,
      uniqueViewers: 0,
      repeatViews: 0,
      likes: 0,
      comments: 0,
      shares: 0,
      saves: 0,
      totalWatchTime: 0,
      completionRate: 0,
      rewatchCount: 0,
      reach: 0,
      impressions: 0,
    }
  );

  const averageWatchTime = totals.totalViews > 0 ? totals.totalWatchTime / totals.totalViews : 0;
  const completionRate = analyticsItems.length > 0 ? totals.completionRate / analyticsItems.length : 0;
  const dailyItems = await DailyAnalytics.find({ ownerId, contentType }).sort({ date: 1 });

  return {
    summary: buildContentAnalyticsSummary(
      {
        totalViews: totals.totalViews,
        uniqueViews: totals.uniqueViewers,
        likes: totals.likes,
        comments: totals.comments,
        shares: totals.shares,
        saves: totals.saves,
        totalWatchTime: totals.totalWatchTime,
        averageWatchTime,
        completionRate,
        rewatchCount: totals.rewatchCount,
        reach: totals.reach,
        impressions: totals.impressions,
        dailyGrowth: totals.totalViews,
      },
      { contentType, createdAt: docs[0]?.createdAt || null }
    ),
    items: analyticsItems,
    daily: buildDailySeries(dailyItems, 'views'),
    growth: buildGrowthSnapshot(dailyItems, 'views'),
    audience: {
      newViewers: totals.uniqueViewers,
      returningViewers: Math.max(0, totals.totalViews - totals.uniqueViewers),
    },
    likesTrend: buildDailySeries(dailyItems, 'likes'),
    watchTimeTrend: buildDailySeries(dailyItems, 'watchTime'),
  };
};

export const getCurrentUserReelAnalytics = async (req, res) => {
  try {
    const ownerId = req.user?.id;
    if (!ownerId) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    const { reelId } = req.params;
    const result = await getAnalyticsPayload({ ownerId, contentType: 'reel', contentId: reelId || null });
    return res.status(200).json({ success: true, analytics: result });
  } catch (error) {
    console.error('Analytics reel error:', error.message);
    return res.status(500).json({ success: false, error: 'Failed to load reel analytics' });
  }
};

export const getCurrentUserPostAnalytics = async (req, res) => {
  try {
    const ownerId = req.user?.id;
    if (!ownerId) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    const { postId } = req.params;
    const result = await getAnalyticsPayload({ ownerId, contentType: 'post', contentId: postId || null });
    return res.status(200).json({ success: true, analytics: result });
  } catch (error) {
    console.error('Analytics post error:', error.message);
    return res.status(500).json({ success: false, error: 'Failed to load post analytics' });
  }
};

export const getUserReelAnalytics = async (req, res) => {
  try {
    const ownerId = req.query.userId || req.user?.id;
    if (!ownerId) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    const result = await getAnalyticsPayload({ ownerId, contentType: 'reel' });
    return res.status(200).json({ success: true, analytics: result });
  } catch (error) {
    console.error('User reel analytics error:', error.message);
    return res.status(500).json({ success: false, error: 'Failed to load user reel analytics' });
  }
};

export const getUserPostAnalytics = async (req, res) => {
  try {
    const ownerId = req.query.userId || req.user?.id;
    if (!ownerId) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    const result = await getAnalyticsPayload({ ownerId, contentType: 'post' });
    return res.status(200).json({ success: true, analytics: result });
  } catch (error) {
    console.error('User post analytics error:', error.message);
    return res.status(500).json({ success: false, error: 'Failed to load user post analytics' });
  }
};
