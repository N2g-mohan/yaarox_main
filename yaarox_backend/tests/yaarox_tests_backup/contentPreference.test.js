import test from 'node:test';
import assert from 'node:assert/strict';
import { resolvePreferenceState } from '../utils/contentPreference.js';

test('marks content as interested and clears not interested', () => {
  const result = resolvePreferenceState({
    currentInterested: false,
    currentNotInterested: true,
    action: 'interested',
  });

  assert.equal(result.interested, true);
  assert.equal(result.notInterested, false);
});

test('marks content as not interested and clears interested', () => {
  const result = resolvePreferenceState({
    currentInterested: true,
    currentNotInterested: false,
    action: 'not-interested',
  });

  assert.equal(result.interested, false);
  assert.equal(result.notInterested, true);
});
