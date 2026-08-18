import rateLimit from 'express-rate-limit';

const baseRateLimitConfig = {
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many requests, please try again later.' },
  keyGenerator: (req) => req.user?.id || req.ip || 'anonymous',
};

export const sendMessageRateLimiter = rateLimit({
  ...baseRateLimitConfig,
  windowMs: 60 * 1000,
  max: Number(process.env.SEND_MESSAGE_RATE_LIMIT || 30),
});

export const readMessageRateLimiter = rateLimit({
  ...baseRateLimitConfig,
  windowMs: 60 * 1000,
  max: Number(process.env.MARK_READ_RATE_LIMIT || 120),
});

export const chatListRateLimiter = rateLimit({
  ...baseRateLimitConfig,
  windowMs: 60 * 1000,
  max: Number(process.env.CHAT_LIST_RATE_LIMIT || 60),
});

export const messagesRateLimiter = sendMessageRateLimiter;

export default sendMessageRateLimiter;
