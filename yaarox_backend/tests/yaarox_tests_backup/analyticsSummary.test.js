import test from 'node:test';
import assert from 'node:assert/strict';
import { buildContentAnalyticsSummary } from '../utils/analytics.js';

test('buildContentAnalyticsSummary calculates growth and engagement initialValues', () => {
  const summary = buildContentAnalyticsSummary({
    totalViews: 120,
    uniqueViews: 85,
    likes: 18,
    comments: 7,
    shares: 3,
    saves: 4,
    totalWatchTime: 3600,
    averageWatchTime: 30,
    completionRate: 0.42,
    rewatchCount: 12,
    dailyGrowth: 24,
  }, {
    contentType: 'reel',
    createdAt: '2026-01-10T10:00:00.000Z',
  });

  assert.equal(summary.totalViews, 120);
  assert.equal(summary.uniqueViewers, 85);
  assert.equal(summary.repeatViews, 35);
  assert.equal(summary.engagementRate, 0.267);
  assert.equal(summary.averageWatchTime, 30);
  assert.equal(summary.completionRate, 0.42);
  assert.equal(summary.rewatchCount, 12);
  assert.equal(summary.dailyGrowth, 24);
});
