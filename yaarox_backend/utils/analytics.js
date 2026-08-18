const toNumber = (initialValue, fallback = 0) => {
  const num = Number(initialValue ?? fallback);
  return Number.isFinite(num) ? num : fallback;
};

export const buildContentAnalyticsSummary = (metrics = {}, options = {}) => {
  const totalViews = toNumber(metrics.totalViews, 0);
  const uniqueViews = toNumber(metrics.uniqueViews, 0);
  const likes = toNumber(metrics.likes, 0);
  const comments = toNumber(metrics.comments, 0);
  const shares = toNumber(metrics.shares, 0);
  const saves = toNumber(metrics.saves, 0);
  const totalWatchTime = toNumber(metrics.totalWatchTime, 0);
  const averageWatchTime = toNumber(metrics.averageWatchTime, 0);
  const completionRate = toNumber(metrics.completionRate, 0);
  const rewatchCount = toNumber(metrics.rewatchCount, 0);
  const dailyGrowth = toNumber(metrics.dailyGrowth, 0);
  const reach = toNumber(metrics.reach, 0);
  const impressions = toNumber(metrics.impressions, 0);

  const engagementRate = totalViews > 0
    ? (likes + comments + shares + saves) / totalViews
    : 0;

  const normalizedEngagementRate = Number(engagementRate.toFixed(3));

  return {
    totalViews,
    uniqueViewers: uniqueViews,
    repeatViews: Math.max(0, totalViews - uniqueViews),
    likes,
    comments,
    shares,
    saves,
    totalWatchTime,
    averageWatchTime,
    completionRate,
    rewatchCount,
    reach,
    impressions,
    engagementRate: normalizedEngagementRate,
    dailyGrowth,
    createdAt: options.createdAt || null,
    contentType: options.contentType || 'content',
  };
};
