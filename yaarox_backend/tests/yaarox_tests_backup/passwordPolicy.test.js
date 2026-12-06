import test from 'node:test';
import assert from 'node:assert/strict';
import { validatePassword } from '../utils/passwordValidation.js';
import { signup } from '../controllers/authController.js';
import User from '../models/User.js';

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

test('Password Policy - enforces minimum length of 8 characters', () => {
  const result = validatePassword('a1!b2@c'); // length 7
  assert.equal(result.isValid, false);
  assert.match(result.error, /at least 8 characters/i);
});

test('Password Policy - enforces maximum length of 15 characters', () => {
  const result = validatePassword('a1!b2@c3d4$e5%f6^g'); // length 18
  assert.equal(result.isValid, false);
  assert.match(result.error, /at most 15 characters/i);
});

test('Password Policy - requires at least 1 lowercase letter', () => {
  const result = validatePassword('A1!B2@C3');
  assert.equal(result.isValid, false);
  assert.match(result.error, /lowercase/i);
});

test('Password Policy - requires at least 1 number', () => {
  const result = validatePassword('mySecret!');
  assert.equal(result.isValid, false);
  assert.match(result.error, /number/i);
});

test('Password Policy - requires at least 1 special character', () => {
  const result = validatePassword('mySecret1');
  assert.equal(result.isValid, false);
  assert.match(result.error, /special character/i);
});

test('Password Policy - rejects common and easily guessable passwords', () => {
  const badPasswords = [
    'password123!',
    'p@ssword123',
    'qwerty123!',
    'admin123!',
    'welcome123!',
    'letmein123!',
    'iloveyou123!',
  ];
  for (const pwd of badPasswords) {
    const result = validatePassword(pwd);
    assert.equal(result.isValid, false, `Expected '${pwd}' to be rejected as common`);
    assert.match(result.error, /common or easily guessable/i);
  }
});

test('Password Policy - rejects obvious sequential patterns', () => {
  const sequentialPasswords = [
    '12345678',
    '87654321',
    'abcdefgh',
    'hgfedcba',
    'myPass1234!',
    'a1!23456',
  ];
  for (const pwd of sequentialPasswords) {
    const result = validatePassword(pwd);
    assert.equal(result.isValid, false, `Expected '${pwd}' to be rejected as sequential`);
  }
});

test('Password Policy - rejects obvious repeated character patterns', () => {
  const repeatedPasswords = [
    '00000000',
    '11111111',
    'aaaaaaaa',
    'a1!00000',
    'a1!bbbbbb',
  ];
  for (const pwd of repeatedPasswords) {
    const result = validatePassword(pwd);
    assert.equal(result.isValid, false, `Expected '${pwd}' to be rejected as repeated`);
  }
});

test('Password Policy - accepts valid passwords meeting all criteria', () => {
  const validPasswords = [
    'v@l1dP@ss',
    'x9#m2$k4',
    'secr3t!pass',
    'myP@ssw0rd!',
    'a1!b2@c3',
  ];
  for (const pwd of validPasswords) {
    const result = validatePassword(pwd);
    assert.equal(result.isValid, true, `Expected '${pwd}' to be valid. Error: ${result.error}`);
  }
});

test('Signup Endpoint - rejects invalid password with 400 status', async (t) => {
  const res = createResponse();
  await signup({
    body: {
      username: 'testuser',
      email: 'test@example.com',
      password: '12345678', // fails policy
    },
  }, res);

  assert.equal(res.statusCode, 400);
  assert.equal(typeof res.body.error, 'string');
  assert.match(res.body.error, /lowercase|number|special|common|sequential|repeated|at least 8/i);
});
