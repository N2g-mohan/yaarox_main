import { rateLimitConfig } from '../config/rateLimit.js';

const WINDOW_SECONDS = 60;
const MAX_FALLBACK_ENTRIES = 10000;

const createFallbackStore = () => {
  const entries = new Map();

  const prune = (now) => {
    for (const [key, entry] of entries) {
      if (entry.resetAt <= now) entries.delete(key);
    }
    while (entries.size > MAX_FALLBACK_ENTRIES) {
      entries.delete(entries.keys().next().value);
    }
  };

  return {
    increment(key, max) {
      const now = Date.now();
      prune(now);
      const entry = entries.get(key);
      if (!entry || entry.resetAt <= now) {
        const nextEntry = { count: 1, resetAt: now + WINDOW_SECONDS * 1000 };
        entries.set(key, nextEntry);
        return nextEntry;
      }
      entry.count = Math.min(entry.count + 1, max + 1);
      return entry;
    },
  };
};

const encodePart = (value) => encodeURIComponent(String(value));

const getRateLimitIdentity = (req, scope) => {
  if (scope === 'ip') return req.ip || 'unknown';
  return req.user?.id || req.user?._id?.toString() || req.ip || 'anonymous';
};

const buildRateLimitKey = (route, scope, identity) => (
  `yaarox:rate:v1:${encodePart(route)}:${scope}:${encodePart(identity)}`
);

const sendRateLimitHeaders = (res, { max, count, resetAt }) => {
  const remaining = Math.max(0, max - count);
  const resetSeconds = Math.max(1, Math.ceil((resetAt - Date.now()) / 1000));
  res.setHeader('RateLimit-Limit', max);
  res.setHeader('RateLimit-Remaining', remaining);
  res.setHeader('RateLimit-Reset', resetSeconds);
  return resetSeconds;
};

const rejectRequest = (res, limit) => {
  const retryAfter = sendRateLimitHeaders(res, limit);
  res.setHeader('Retry-After', retryAfter);
  return res.status(429).json({ error: 'Too many requests, please try again later.' });
};

export const createRateLimiter = ({
  route,
  max,
  scope = 'user',
  fallbackStore = createFallbackStore(),
}) => async (req, res, next) => {
  const identity = getRateLimitIdentity(req, scope);
  const requestRoute = typeof route === 'function' ? route(req) : route;
  const key = buildRateLimitKey(requestRoute, scope, identity);
  const requestMax = typeof max === 'function' ? max(req) : max;
  const limit = fallbackStore.increment(key, requestMax);

  if (limit.count > requestMax) return rejectRequest(res, { ...limit, max: requestMax });
  sendRateLimitHeaders(res, { ...limit, max: requestMax });
  return next();
};

export const feedRateLimiter = createRateLimiter({
  route: (req) => (req.query?.cursor ? 'load-more' : 'feed'),
  max: (req) => (req.query?.cursor ? rateLimitConfig.loadMorePerMinute : rateLimitConfig.feedPerMinute),
});
export const loadMoreRateLimiter = createRateLimiter({ route: 'load-more', max: rateLimitConfig.loadMorePerMinute });
export const searchRateLimiter = createRateLimiter({ route: 'search', max: rateLimitConfig.searchPerMinute });
export const likeRateLimiter = createRateLimiter({ route: 'like', max: rateLimitConfig.likePerMinute });
export const saveRateLimiter = createRateLimiter({ route: 'save', max: rateLimitConfig.savePerMinute });
export const shareRateLimiter = createRateLimiter({ route: 'share', max: rateLimitConfig.sharePerMinute });
export const sendMessageRateLimiter = createRateLimiter({ route: 'chat-send', max: rateLimitConfig.chatSendPerMinute });
export const readMessageRateLimiter = createRateLimiter({ route: 'mark-read', max: rateLimitConfig.markReadPerMinute });
export const chatListRateLimiter = createRateLimiter({ route: 'chat-list', max: rateLimitConfig.chatListPerMinute });
export const loginRateLimiter = createRateLimiter({ route: 'login', max: rateLimitConfig.loginPerMinute, scope: 'ip' });
export const commentsReadRateLimiter = createRateLimiter({ route: 'comments-read', max: rateLimitConfig.commentsReadPerMinute });
export const signedMediaUrlRateLimiter = createRateLimiter({ route: 'signed-media-url', max: rateLimitConfig.signedMediaUrlPerMinute });

export { buildRateLimitKey, createFallbackStore };

export default sendMessageRateLimiter;
