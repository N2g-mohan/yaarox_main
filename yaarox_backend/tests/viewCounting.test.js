import test from 'node:test';
import assert from 'node:assert/strict';
import { evaluateViewEligibility } from '../utils/viewCounting.js';

test('a reel view qualifies after one second of playback', () => {
  const eligible = evaluateViewEligibility({
    contentType: 'reel',
    duration: 1,
  });

  assert.equal(eligible.shouldCount, true);
});

test('a reel view below one second still requires 25 percent watch time', () => {
  const tooShort = evaluateViewEligibility({
    contentType: 'reel',
    duration: 0.9,
    watchPercentage: 24,
  });
  const sufficientPercentage = evaluateViewEligibility({
    contentType: 'reel',
    duration: 0.9,
    watchPercentage: 25,
  });

  assert.equal(tooShort.shouldCount, false);
  assert.equal(sufficientPercentage.shouldCount, true);
});

test('a post view requires at least two seconds', () => {
  assert.equal(
    evaluateViewEligibility({ contentType: 'post', duration: 1.99 }).shouldCount,
    false,
  );
  assert.equal(
    evaluateViewEligibility({ contentType: 'post', duration: 2 }).shouldCount,
    true,
  );
});

test('cooldown only applies when the current viewer has a recent view', () => {
  const viewerWithRecentView = evaluateViewEligibility({
    contentType: 'post',
    duration: 2,
    lastViewedAt: new Date(),
  });
  const differentViewer = evaluateViewEligibility({
    contentType: 'post',
    duration: 2,
  });

  assert.equal(viewerWithRecentView.reason, 'cooldown-active');
  assert.equal(differentViewer.shouldCount, true);
});
