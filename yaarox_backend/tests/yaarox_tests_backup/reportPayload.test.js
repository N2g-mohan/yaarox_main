import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeReportPayload } from '../utils/reportPayload.js';

test('normalizes report payload initialValues for posts and reels', () => {
  const payload = normalizeReportPayload({
    contentType: 'post',
    contentId: '64f000000000000000000001',
    reason: '  Other  ',
    details: '   Needs review  ',
  });

  assert.equal(payload.contentType, 'post');
  assert.equal(payload.reason, 'Other');
  assert.equal(payload.details, 'Needs review');
  assert.equal(payload.contentId, '64f000000000000000000001');
});

test('defaults to Other when no explicit reason is provided', () => {
  const payload = normalizeReportPayload({
    contentType: 'reel',
    contentId: '64f000000000000000000002',
    reason: '',
    details: '',
  });

  assert.equal(payload.reason, 'Other');
  assert.equal(payload.details, '');
  assert.equal(payload.contentType, 'reel');
});
