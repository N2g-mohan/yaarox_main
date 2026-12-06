import test, { mock } from 'node:test';
import assert from 'node:assert/strict';
import User from '../models/User.js';
import { googleAuth, linkGoogleAccount, setupPassword, login, forgotPassword, resetPassword } from '../controllers/authController.js';

process.env.JWT_SECRET = 'test-only-jwt-secret';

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

test('Google Auth - rejects invalid/unverified Google credential token', async () => {
  const req = { body: { idToken: 'invalid-token-123' } };
  const res = createResponse();
  await googleAuth(req, res);

  assert.equal(res.statusCode, 401);
  assert.equal(typeof res.body.error, 'string');
});

test('Google Auth - creates new Google user without password when email is unused', async (t) => {
  t.after(() => mock.restoreAll());

  mock.method(User, 'findOne', async () => null);

  let createdUser = null;
  mock.method(User, 'create', async (data) => {
    createdUser = { _id: '507f1f77bcf86cd799439011', ...data };
    return createdUser;
  });

  const token = 'mock-google-token:newguser@example.com:sub-google-001:New Google User';
  const req = { body: { idToken: token } };
  const res = createResponse();

  await googleAuth(req, res);

  assert.equal(res.statusCode, 201);
  assert.equal(res.body.success, true);
  assert.equal(res.body.isNewUser, true);
  assert.equal(res.body.offerPasswordSetup, true);
  assert.equal(res.body.user.email, 'newguser@example.com');
  assert.equal(createdUser.password, null);
  assert.equal(createdUser.googleId, 'sub-google-001');
  assert.equal(createdUser.providers.google, true);
  assert.equal(createdUser.providers.local, false);
});

test('Google Auth - prompts for linking when email matches an existing manual account', async (t) => {
  t.after(() => mock.restoreAll());

  const existingManualUser = {
    _id: '507f1f77bcf86cd799439012',
    username: 'manual_existing_user',
    email: 'manualexisting@example.com',
    password: 'v@l1dP@ssword1',
    googleId: null,
    providers: { local: true, google: false },
  };

  let callCount = 0;
  mock.method(User, 'findOne', async () => {
    callCount++;
    if (callCount === 1) return null; // googleId lookup
    return existingManualUser; // email lookup
  });

  const token = 'mock-google-token:manualexisting@example.com:sub-google-002:Manual User';
  const req = { body: { idToken: token } };
  const res = createResponse();

  await googleAuth(req, res);

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.success, false);
  assert.equal(res.body.requiresLinking, true);
  assert.match(res.body.message, /already exists/i);
});

test('Google Auth - explicit account linking preserves existing password and links Google ID', async (t) => {
  t.after(() => mock.restoreAll());

  const existingManualUser = {
    _id: '507f1f77bcf86cd799439013',
    username: 'manual_link_user',
    email: 'manuallink@example.com',
    password: 'v@l1dP@ssword1',
    googleId: null,
    providers: { local: true, google: false },
    save: async function () { return this; },
  };

  mock.method(User, 'findOne', async () => existingManualUser);

  const token = 'mock-google-token:manuallink@example.com:sub-google-003:Manual Link User';
  const linkReq = { body: { idToken: token } };
  const linkRes = createResponse();

  await linkGoogleAccount(linkReq, linkRes);

  assert.equal(linkRes.statusCode, 200);
  assert.equal(linkRes.body.success, true);
  assert.equal(existingManualUser.googleId, 'sub-google-003');
  assert.equal(existingManualUser.providers.google, true);
  assert.equal(existingManualUser.password, 'v@l1dP@ssword1');
});

test('Google-Only User - password login fails safely and optional password setup works', async (t) => {
  t.after(() => mock.restoreAll());

  const googleOnlyUser = {
    _id: '507f1f77bcf86cd799439014',
    username: 'gonly',
    email: 'gonly@example.com',
    password: null,
    googleId: 'sub-google-004',
    providers: { local: false, google: true },
    save: async function () { return this; },
  };

  mock.method(User, 'findOne', () => ({
    select: async () => googleOnlyUser,
  }));

  // 1. Password login attempt on Google-only account fails safely
  const passLoginRes = createResponse();
  await login({ body: { username: 'gonly', password: 'ArbitraryPassword1!' } }, passLoginRes);
  assert.equal(passLoginRes.statusCode, 400);
  assert.equal(passLoginRes.body.isGoogleOnly, true);
  assert.match(passLoginRes.body.error, /Google Sign-In/i);

  // 2. Setup password endpoint
  mock.method(User, 'findById', async () => googleOnlyUser);
  const setupReq = { user: { id: '507f1f77bcf86cd799439014' }, body: { password: 'v@l1dP@ss1' } };
  const setupRes = createResponse();
  await setupPassword(setupReq, setupRes);
  assert.equal(setupRes.statusCode, 200);
  assert.equal(setupRes.body.success, true);
  assert.equal(googleOnlyUser.password, 'v@l1dP@ss1');
  assert.equal(googleOnlyUser.providers.local, true);
});

test('Google-Only User - Forgot Password reset creates password without breaking Google link', async (t) => {
  t.after(() => mock.restoreAll());

  const googleOnlyUser = {
    _id: '507f1f77bcf86cd799439015',
    username: 'forgotg',
    email: 'forgotg@example.com',
    password: null,
    googleId: 'sub-google-005',
    providers: { local: false, google: true },
    passwordResetToken: null,
    passwordResetExpires: null,
    save: async function () { return this; },
  };

  mock.method(User, 'findOne', (query) => {
    if (query && query.$or) {
      return googleOnlyUser;
    }
    return {
      select: async () => googleOnlyUser,
    };
  });

  // Request forgot password
  const forgotRes = createResponse();
  await forgotPassword({ body: { usernameOrEmail: 'forgotg@example.com' } }, forgotRes);
  assert.equal(forgotRes.statusCode, 200);
  assert.equal(typeof forgotRes.body.resetToken, 'string');

  // Reset password
  const resetRes = createResponse();
  await resetPassword({
    body: { resetToken: forgotRes.body.resetToken, newPassword: 'v@l1dResetP@ss1' },
  }, resetRes);
  assert.equal(resetRes.statusCode, 200);

  // Password set, local provider enabled, googleId preserved!
  assert.equal(googleOnlyUser.password, 'v@l1dResetP@ss1');
  assert.equal(googleOnlyUser.providers.local, true);
  assert.equal(googleOnlyUser.googleId, 'sub-google-005');
  assert.equal(googleOnlyUser.providers.google, true);
});
