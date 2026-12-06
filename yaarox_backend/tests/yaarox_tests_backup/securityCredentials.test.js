import test, { mock } from 'node:test';
import assert from 'node:assert/strict';
import bcrypt from 'bcryptjs';
import User from '../models/User.js';
import AuditLog from '../models/AuditLog.js';
import { login } from '../controllers/authController.js';
import { adminLogin } from '../controllers/adminController.js';
import { canUserViewContent } from '../utils/contentAccess.js';
import { validateProductionSecrets } from '../config/security.js';

const passwordHash = bcrypt.hashSync('correct-password', 4);
const userId = '507f1f77bcf86cd799439011';

const createResponse = () => ({
  statusCode: 200,
  body: null,
  status(code) {
    this.statusCode = code;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

const mockUserLookup = (user) => {
  mock.method(User, 'findOne', () => ({
    select: async () => user,
  }));
};

test('login never logs password or request credentials and preserves response compatibility', async (t) => {
  t.after(() => mock.restoreAll());
  process.env.JWT_SECRET = 'test-only-jwt-secret';
  mockUserLookup({ _id: userId, username: 'creator', email: 'creator@example.test', password: passwordHash });
  mock.method(console, 'log', () => {});

  const response = createResponse();
  await login({ body: { email: 'creator@example.test', password: 'correct-password' } }, response);

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.success, true);
  assert.equal(typeof response.body.token, 'string');
  assert.equal('password' in response.body, false);
  assert.equal(console.log.mock.calls.length, 0);
});

test('invalid login remains a 401 and does not log sensitive request data', async (t) => {
  t.after(() => mock.restoreAll());
  mockUserLookup(null);
  mock.method(console, 'log', () => {});

  const response = createResponse();
  await login({ body: { username: 'unknown', password: 'wrong-password' } }, response);

  assert.equal(response.statusCode, 401);
  assert.deepEqual(response.body, { error: 'Invalid credentials' });
  assert.equal(console.log.mock.calls.length, 0);
});

test('admin authentication works without returning or logging the password', async (t) => {
  t.after(() => mock.restoreAll());
  process.env.JWT_SECRET = 'test-only-jwt-secret';
  mockUserLookup({
    _id: userId,
    username: 'admin',
    email: 'admin@example.test',
    password: passwordHash,
    role: 'admin',
    status: 'active',
    permissions: [],
    isVerified: true,
  });
  mock.method(AuditLog, 'create', async () => ({}));
  mock.method(console, 'log', () => {});

  const response = createResponse();
  await adminLogin({
    body: { username: 'admin', password: 'correct-password' },
    ip: '127.0.0.1',
    headers: {},
  }, response);

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.success, true);
  assert.equal(typeof response.body.token, 'string');
  assert.equal('password' in response.body, false);
  assert.equal('password' in response.body.admin, false);
  assert.equal(console.log.mock.calls.length, 0);
});

test('production secret validation rejects placeholders but allows development configuration', () => {
  assert.throws(
    () => validateProductionSecrets({ NODE_ENV: 'production', JWT_SECRET: 'replace_with_secret', ADMIN_PASSWORD: 'real-value' }),
    /JWT_SECRET/,
  );
  assert.throws(
    () => validateProductionSecrets({ NODE_ENV: 'production', JWT_SECRET: 'real-value', ADMIN_PASSWORD: 'change_me' }),
    /ADMIN_PASSWORD/,
  );
  assert.doesNotThrow(() => validateProductionSecrets({ NODE_ENV: 'development' }));
});

test('authorization behavior remains visibility-based', () => {
  assert.equal(canUserViewContent({ visibility: 'private', ownerId: userId, viewerId: userId }), true);
  assert.equal(canUserViewContent({ visibility: 'private', ownerId: userId, viewerId: '507f1f77bcf86cd799439012' }), false);
});
