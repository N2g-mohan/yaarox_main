import assert from 'node:assert/strict';
import test from 'node:test';
import {
  DEACTIVATION_COOLDOWN_MS,
  getCooldownRemainingMs,
  validateDeactivationReason,
} from '../utils/accountLifecycle.js';

test('requires a supported reason and text for Other', () => {
  assert.equal(
    validateDeactivationReason({ reason: 'unknown' }).error,
    'Select a valid deactivation reason.',
  );
  assert.equal(
    validateDeactivationReason({ reason: 'other', customReason: '  ' }).error,
    'Enter your reason to continue.',
  );
});

test('normalizes Other text and enforces the maximum length', () => {
  assert.deepEqual(
    validateDeactivationReason({
      reason: 'other',
      customReason: '  Taking a break  ',
    }),
    { reason: 'other', customReason: 'Taking a break' },
  );
  assert.equal(
    validateDeactivationReason({
      reason: 'other',
      customReason: 'x'.repeat(501),
    }).error,
    'Reason must be 500 characters or fewer.',
  );
});

test('calculates the reactivation cooldown boundary', () => {
  const now = new Date('2026-01-01T00:00:00.000Z');
  const allowedAt = new Date(now.getTime() + DEACTIVATION_COOLDOWN_MS);

  assert.equal(getCooldownRemainingMs(allowedAt, now), DEACTIVATION_COOLDOWN_MS);
  assert.equal(getCooldownRemainingMs(allowedAt, allowedAt), 0);
  assert.equal(
    getCooldownRemainingMs(allowedAt, new Date(allowedAt.getTime() + 1)),
    0,
  );
});
