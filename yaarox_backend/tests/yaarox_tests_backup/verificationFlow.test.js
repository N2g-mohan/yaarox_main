import test from 'node:test';
import assert from 'node:assert/strict';
import {
  normalizeVerificationStatus,
  isVerifiedStatus,
  canSubmitVerificationRequest,
  normalizeVerificationCancellationReason,
} from '../utils/verificationStatus.js';

test('normalizeVerificationStatus keeps only supported values', () => {
  assert.equal(normalizeVerificationStatus('verified'), 'verified');
  assert.equal(normalizeVerificationStatus('PENDING'), 'pending');
  assert.equal(normalizeVerificationStatus('cancelled'), 'cancelled');
  assert.equal(normalizeVerificationStatus('unknown'), 'none');
  assert.equal(normalizeVerificationStatus(undefined), 'none');
});

test('verified state is the only badge state', () => {
  assert.equal(isVerifiedStatus('verified'), true);
  assert.equal(isVerifiedStatus('pending'), false);
  assert.equal(isVerifiedStatus('rejected'), false);
  assert.equal(isVerifiedStatus('revoked'), false);
});

test('verification requests are prevented while already pending or verified', () => {
  assert.equal(canSubmitVerificationRequest('none'), true);
  assert.equal(canSubmitVerificationRequest('rejected'), true);
  assert.equal(canSubmitVerificationRequest('cancelled'), true);
  assert.equal(canSubmitVerificationRequest('pending'), false);
  assert.equal(canSubmitVerificationRequest('verified'), false);
  assert.equal(canSubmitVerificationRequest('revoked'), false);
});

test('verification cancellation reasons are trimmed and length-limited', () => {
  assert.equal(normalizeVerificationCancellationReason('  Changed my mind  '), 'Changed my mind');
  assert.equal(normalizeVerificationCancellationReason('no'), null);
  assert.equal(normalizeVerificationCancellationReason('   '), null);
  assert.equal(normalizeVerificationCancellationReason('x'.repeat(501)), null);
  assert.equal(normalizeVerificationCancellationReason(null), null);
});
