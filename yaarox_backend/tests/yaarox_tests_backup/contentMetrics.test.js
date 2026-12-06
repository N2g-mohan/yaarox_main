import test from 'node:test';
import assert from 'node:assert/strict';
import {
  applySaveCountDelta,
  applyShareCountDelta,
  applyCommentCountDelta,
} from '../utils/contentCounters.js';

test('increments save counts without going below zero', () => {
  const updated = applySaveCountDelta({ saveCount: 2 }, 1);
  const updatedAgain = applySaveCountDelta({ saveCount: 0 }, -1);

  assert.equal(updated.saveCount, 3);
  assert.equal(updatedAgain.saveCount, 0);
});

test('increments share and comment counts', () => {
  const shared = applyShareCountDelta({ shareCount: 4 }, 1);
  const commented = applyCommentCountDelta({ commentsCount: 1 }, 1);

  assert.equal(shared.shareCount, 5);
  assert.equal(commented.commentsCount, 2);
});
