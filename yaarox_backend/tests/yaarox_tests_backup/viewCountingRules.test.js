import test from 'node:test';
import assert from 'node:assert/strict';
import { evaluateViewEligibility, getViewerIdentity } from '../utils/viewCounting.js';

test('reels require 2 seconds or 25 percent before counting', () => {
  const eligible = evaluateViewEligibility({
    contentType: 'reel',
    duration: 1,
    watchPercentage: 20,
  });

  assert.equal(eligible.shouldCount, false);
  assert.equal(eligible.reason, 'threshold-not-met');

  const eligibleByDuration = evaluateViewEligibility({
    contentType: 'reel',
    duration: 3,
    watchPercentage: 10,
  });

  assert.equal(eligibleByDuration.shouldCount, true);
  assert.equal(eligibleByDuration.isRepeat, false);
});

test('posts require 2 seconds and cooldown suppresses duplicate counts', () => {
  const eligible = evaluateViewEligibility({
    contentType: 'post',
    duration: 1,
  });
  assert.equal(eligible.shouldCount, false);

  const firstCount = evaluateViewEligibility({
    contentType: 'post',
    duration: 2,
    lastViewedAt: new Date(Date.now() - 1000 * 60 * 60),
  });
  assert.equal(firstCount.shouldCount, true);
  assert.equal(firstCount.isRepeat, false);

  const duplicate = evaluateViewEligibility({
    contentType: 'post',
    duration: 3,
    lastViewedAt: new Date(Date.now() - 1000 * 60),
    cooldownMs: 30 * 60 * 1000,
  });
  assert.equal(duplicate.shouldCount, false);
  assert.equal(duplicate.reason, 'cooldown-active');
});

test('anonymous viewers use a session identity and logged-in viewers use their user id', () => {
  assert.equal(getViewerIdentity({ userId: 'user-1', sessionId: 'abc' }), 'user:user-1');
  assert.equal(getViewerIdentity({ sessionId: 'abc' }), 'session:abc');
});
