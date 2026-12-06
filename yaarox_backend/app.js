import 'dotenv/config';
import express from 'express';
import cors from 'cors';

import authRoutes from './routes/authRoutes.js';
import postRoutes from './routes/postRoutes.js';
import reelRoutes from './routes/reelRoutes.js';
import storyRoutes from './routes/storyRoutes.js';
import feedbackRoutes from './routes/feedbackRoutes.js';
import accountLifecycleRoutes from './routes/accountLifecycleRoutes.js';
import legalRoutes from './routes/legalRoutes.js';
import { cleanupExpiredStories } from './controllers/storyController.js';
import challengeRoutes from './routes/challengeRoutes.js';
import messageRoutes from './routes/messageRoutes.js';
import notificationRoutes from './routes/notificationRoutes.js';
import analyticsRoutes from './routes/analyticsRoutes.js';
import adminRoutes from './routes/adminRoutes.js';
import mediaRoutes from './routes/mediaRoutes.js';

import { attachUser } from './middlewares/auth.js';
import { serveLocalMedia } from './middlewares/mediaDelivery.js';
import { rateLimitConfig } from './config/rateLimit.js';
import rewardStoreRoutes from './routes/rewardStoreRoutes.js';

// 🚀 Initialize Express app
const app = express();

const allowedOrigins = (
  process.env.ALLOWED_ORIGINS ||
  'http://localhost:3000,http://localhost:5173,http://localhost:5000,http://10.0.2.2:5000'
).split(',').map(origin => origin.trim());

// 🛑 CORS
app.use(cors({
  origin: (origin, callback) => {
    if (!origin || allowedOrigins.includes(origin)) {
      callback(null, true);
      return;
    }

    callback(new Error('Origin not allowed by CORS'));
  },
  credentials: true,
}));

// 📦 Body parsers
app.use(express.json({
  limit: rateLimitConfig.requestBodyLimit,
}));

app.use(express.urlencoded({
  extended: true,
  limit: rateLimitConfig.requestBodyLimit,
}));

// ⏱️ Request timeout
app.use((req, res, next) => {
  res.setTimeout(60000);
  next();
});

// 🔄 Keep-alive settings
app.use((req, res, next) => {
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('Keep-Alive', 'timeout=30, max=100');
  next();
});

// 📁 Static files for uploads
app.use(
  '/uploads',
  attachUser,
  serveLocalMedia
);

// 📋 Logging middleware
app.use((req, res, next) => {
  console.log(
    `${new Date().toISOString()} - ${req.method} ${req.path}`
  );
  next();
});

// 🔗 Routes
app.use('/api/auth', authRoutes);
app.use('/api/posts', postRoutes);
app.use('/api/reels', reelRoutes);
app.use('/api/stories', storyRoutes);
app.use('/api/feedback', feedbackRoutes);
app.use('/api/account', accountLifecycleRoutes);
app.use('/api/legal-links', legalRoutes);

const storyCleanupTimer = setInterval(() => {
  cleanupExpiredStories().catch((error) => {
    console.error('Story cleanup error:', error.message);
  });
}, 15 * 60 * 1000);
storyCleanupTimer.unref?.();
cleanupExpiredStories().catch((error) => {
  console.error('Initial story cleanup error:', error.message);
});
app.use('/api/challenges', challengeRoutes);
app.use('/api/messages', messageRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api/analytics', analyticsRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/media', mediaRoutes);

app.use(
  '/api',
  rewardStoreRoutes
);

// ❤️ Health check
app.get('/health', (req, res) => {
  res.status(200).json({
    message: 'Server is running',
  });
});

// ❌ 404 Handler
app.use((req, res) => {
  res.status(404).json({
    error: 'Route not found',
  });
});

// 🚨 Error Handler
app.use((err, req, res, next) => {
  console.error('Error:', err);

  if (err.type === 'entity.too.large') {
    return res.status(413).json({
      error: 'Request body too large',
    });
  }

  if (
    err.name === 'MulterError' ||
    err.message?.includes('Invalid file type')
  ) {
    return res.status(400).json({
      error: err.message,
    });
  }

  return res.status(err.status || 500).json({
    error: err.message || 'Internal server error',
  });
});

export default app;