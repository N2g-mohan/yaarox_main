const parsePositiveInteger = (name, fallback) => {
  const rawValue = process.env[name];
  const value = rawValue === undefined || rawValue === '' ? fallback : Number(rawValue);

  if (!Number.isInteger(value) || value <= 0) {
    throw new Error(`${name} must be a positive integer`);
  }

  return value;
};

const parseBodyLimit = () => {
  const value = process.env.REQUEST_BODY_LIMIT || '1mb';
  if (!/^\d+(b|kb|mb|gb)$/i.test(value) || Number.parseInt(value, 10) <= 0) {
    throw new Error('REQUEST_BODY_LIMIT must be a positive byte value such as 1mb');
  }
  return value;
};

export const rateLimitConfig = Object.freeze({
  feedPerMinute: parsePositiveInteger('FEED_RATE_LIMIT_PER_MINUTE', 30),
  loadMorePerMinute: parsePositiveInteger('LOAD_MORE_RATE_LIMIT_PER_MINUTE', 20),
  searchPerMinute: parsePositiveInteger('SEARCH_RATE_LIMIT_PER_MINUTE', 20),
  commentsReadPerMinute: parsePositiveInteger('COMMENTS_READ_RATE_LIMIT_PER_MINUTE', 30),
  likePerMinute: parsePositiveInteger('LIKE_RATE_LIMIT_PER_MINUTE', 30),
  savePerMinute: parsePositiveInteger('SAVE_RATE_LIMIT_PER_MINUTE', 30),
  sharePerMinute: parsePositiveInteger('SHARE_RATE_LIMIT_PER_MINUTE', 20),
  signedMediaUrlPerMinute: parsePositiveInteger('SIGNED_MEDIA_URL_RATE_LIMIT_PER_MINUTE', 30),
  chatSendPerMinute: parsePositiveInteger('CHAT_SEND_RATE_LIMIT_PER_MINUTE', 20),
  markReadPerMinute: parsePositiveInteger('MARK_READ_RATE_LIMIT_PER_MINUTE', 60),
  loginPerMinute: parsePositiveInteger('LOGIN_RATE_LIMIT_PER_MINUTE', 5),
  chatListPerMinute: parsePositiveInteger('CHAT_LIST_RATE_LIMIT', 60),
  requestBodyLimit: parseBodyLimit(),
});