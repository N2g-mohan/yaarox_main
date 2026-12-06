import test from 'node:test';
import assert from 'node:assert/strict';
import { createRateLimiter, buildRateLimitKey } from '../middlewares/rateLimiter.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';

const createRequest = ({ userId, ip = '203.0.113.10' } = {}) => ({
  ip,
  user: userId ? { id: userId } : undefined,
});

const createResponse = () => {
  const headers = new Map();
  return {
    headers,
    statusCode: 200,
    body: null,
    setHeader(name, value) { headers.set(name, value); },
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; },
  };
};

const createClockedStore = () => {
  let now = 0;
  const entries = new Map();
  return {
    setNow(value) { now = value; },
    increment(key, max) {
      const current = entries.get(key);
      if (!current || current.resetAt <= now) {
        const next = { count: 1, resetAt: now + 60000 };
        entries.set(key, next);
        return next;
      }
      current.count = Math.min(current.count + 1, max + 1);
      return current;
    },
  };
};

test('local limiter allows the limit, then returns 429 and Retry-After', async () => {
  const limiter = createRateLimiter({ route: 'test', max: 2 });

  for (let attempt = 0; attempt < 2; attempt += 1) {
    const response = createResponse();
    let continued = false;
    await limiter(createRequest({ userId: 'user-1' }), response, () => { continued = true; });
    assert.equal(continued, true);
    assert.equal(response.statusCode, 200);
  }

  const response = createResponse();
  await limiter(createRequest({ userId: 'user-1' }), response, () => {});
  assert.equal(response.statusCode, 429);
  assert.equal(response.headers.get('Retry-After'), 60);
  assert.deepEqual(response.body, { error: 'Too many requests, please try again later.' });
});

test('local rate-limit keys isolate users and IP-based login identities', async () => {
  assert.equal(buildRateLimitKey('login', 'ip', '203.0.113.10'), 'yaarox:rate:v1:login:ip:203.0.113.10');
  assert.notEqual(
    buildRateLimitKey('feed', 'user', 'user-1'),
    buildRateLimitKey('feed', 'user', 'user-2'),
  );
  assert.notEqual(
    buildRateLimitKey('login', 'ip', '203.0.113.10'),
    buildRateLimitKey('login', 'user', '203.0.113.10'),
  );
});

test('window reset permits requests after the local window expires', async () => {
  const fallbackStore = createClockedStore();
  const limiter = createRateLimiter({ route: 'reset', max: 1, fallbackStore });
  const request = createRequest({ userId: 'user-1' });

  await limiter(request, createResponse(), () => {});
  const blocked = createResponse();
  await limiter(request, blocked, () => {});
  assert.equal(blocked.statusCode, 429);

  fallbackStore.setNow(60000);
  const allowed = createResponse();
  let continued = false;
  await limiter(request, allowed, () => { continued = true; });
  assert.equal(continued, true);
  assert.equal(allowed.statusCode, 200);
});

test('local limiter uses bounded state and does not reject the API process', async () => {
  const limiter = createRateLimiter({ route: 'fallback', max: 1 });
  const request = createRequest({ userId: 'user-1' });

  const first = createResponse();
  await limiter(request, first, () => {});
  assert.equal(first.statusCode, 200);

  const second = createResponse();
  await limiter(request, second, () => {});
  assert.equal(second.statusCode, 429);
  assert.equal(second.headers.get('Retry-After'), 60);
});

test('invalid Mongo identifiers are rejected before route handlers', () => {
  const response = createResponse();
  let continued = false;

  validateObjectId('postId')(
    { params: { postId: 'not-an-object-id' } },
    response,
    () => { continued = true; },
  );

  assert.equal(continued, false);
  assert.equal(response.statusCode, 400);
  assert.deepEqual(response.body, { error: 'Invalid postId' });
});