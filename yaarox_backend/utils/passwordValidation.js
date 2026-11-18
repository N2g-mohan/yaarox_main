/**
 * Password Validation Utility
 * Authoritative password security policy for YaaroX backend.
 *
 * Enforced Policy:
 * - Minimum length: 8 characters
 * - Maximum length: 15 characters
 * - Reject common / easily guessable passwords
 * - Reject obvious sequential patterns (e.g. 12345678, 87654321, abcdefgh)
 * - Reject obvious repeated-character patterns (e.g. 00000000, 11111111, aaaaaaaa)
 * - Must contain at least 1 lowercase letter
 * - Must contain at least 1 number
 * - Must contain at least 1 special character
 */

const COMMON_PASSWORD_PATTERNS = [
  'password',
  'p@ssword',
  'qwerty',
  'admin',
  'welcome',
  'letmein',
  'iloveyou',
  'yaarox',
  '12345678',
  '87654321',
  'abcdefgh',
  'pass1234',
];

/**
 * Checks if a string contains a sequence of consecutive ascending or descending alphanumeric characters.
 * @param {string} str
 * @param {number} minLength
 * @returns {boolean}
 */
const hasSequentialPattern = (str, minLength = 4) => {
  if (!str || str.length < minLength) return false;

  let ascCount = 1;
  let descCount = 1;

  for (let i = 1; i < str.length; i++) {
    const prevCode = str.charCodeAt(i - 1);
    const currCode = str.charCodeAt(i);

    // Check sequentiality only across alphanumeric character ranges (0-9, a-z)
    const isPrevAlphaNum = (prevCode >= 48 && prevCode <= 57) || (prevCode >= 97 && prevCode <= 122);
    const isCurrAlphaNum = (currCode >= 48 && currCode <= 57) || (currCode >= 97 && currCode <= 122);

    if (isPrevAlphaNum && isCurrAlphaNum) {
      if (currCode === prevCode + 1) {
        ascCount++;
      } else {
        ascCount = 1;
      }

      if (currCode === prevCode - 1) {
        descCount++;
      } else {
        descCount = 1;
      }
    } else {
      ascCount = 1;
      descCount = 1;
    }

    if (ascCount >= minLength || descCount >= minLength) {
      return true;
    }
  }

  return false;
};

export const validatePassword = (password) => {
  if (typeof password !== 'string') {
    return { isValid: false, error: 'Password must be a string' };
  }

  if (password.length < 8) {
    return { isValid: false, error: 'Password must be at least 8 characters long' };
  }

  if (password.length > 15) {
    return { isValid: false, error: 'Password must be at most 15 characters long' };
  }

  if (!/[a-z]/.test(password)) {
    return { isValid: false, error: 'Password must contain at least 1 lowercase letter' };
  }

  if (!/[0-9]/.test(password)) {
    return { isValid: false, error: 'Password must contain at least 1 number' };
  }

  if (!/[^a-zA-Z0-9]/.test(password)) {
    return { isValid: false, error: 'Password must contain at least 1 special character' };
  }

  const lower = password.toLowerCase();

  const isCommon = COMMON_PASSWORD_PATTERNS.some((pattern) => lower.includes(pattern));
  if (isCommon) {
    return { isValid: false, error: 'Password is too common or easily guessable' };
  }

  if (/(.)\1{3,}/.test(password)) {
    return { isValid: false, error: 'Password contains obvious repeated character patterns' };
  }

  if (hasSequentialPattern(lower, 4)) {
    return { isValid: false, error: 'Password contains obvious sequential patterns' };
  }

  return { isValid: true };
};
