const parseEnvironmentInteger = (name, fallback) => {
  const rawValue = process.env[name];
  if (rawValue === undefined || rawValue === '') return fallback;

  const value = Number(rawValue);
  if (!Number.isInteger(value)) {
    throw new Error(`${name} must be an integer`);
  }

  return value;
};

const buildFeedConfig = () => {
  const defaultPageSize = parseEnvironmentInteger('FEED_DEFAULT_PAGE_SIZE', 20);
  const maxPageSize = parseEnvironmentInteger('FEED_MAX_PAGE_SIZE', 50);
  const queryTimeoutMs = parseEnvironmentInteger('FEED_QUERY_TIMEOUT_MS', 15000);

  if (defaultPageSize < 1 || defaultPageSize > maxPageSize) {
    throw new Error('FEED_DEFAULT_PAGE_SIZE must be between 1 and FEED_MAX_PAGE_SIZE');
  }
  if (maxPageSize < 1 || maxPageSize > 50) {
    throw new Error('FEED_MAX_PAGE_SIZE must be between 1 and 50');
  }
  if (queryTimeoutMs < 1000) {
    throw new Error('FEED_QUERY_TIMEOUT_MS must be at least 1000');
  }

  return Object.freeze({
    defaultPageSize,
    maxPageSize,
    queryTimeoutMs,
  });
};

export const feedConfig = buildFeedConfig();
