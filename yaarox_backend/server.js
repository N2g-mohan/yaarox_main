import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import connectDB from './config/db.js';
import authRoutes from './routes/authRoutes.js';
import postRoutes from './routes/postRoutes.js';
import reelRoutes from './routes/reelRoutes.js';
import challengeRoutes from './routes/challengeRoutes.js';
import messageRoutes from './routes/messageRoutes.js';
import notificationRoutes from './routes/notificationRoutes.js';
import analyticsRoutes from './routes/analyticsRoutes.js';
import adminRoutes from './routes/adminRoutes.js';
import { seedChallengeTemplates } from './utils/challengeSeed.js';
import { uploadsDir } from './middlewares/multer.js';

// 🚀 Initialize Express app
const app = express();
const allowedOrigins = (process.env.ALLOWED_ORIGINS || 'http://localhost:3000,http://localhost:5173,http://localhost:5000,http://10.0.2.2:5000').split(',');

// 🛑️ Middleware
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
app.use(express.json({ limit: '100mb' }));
app.use(express.urlencoded({ extended: true, limit: '100mb' }));

// ⏱️ Set timeout for uploads (60 seconds)
app.use((req, res, next) => {
  res.setTimeout(60000); // 60 second timeout for uploads
  next();
  });

// Keep-alive settings
app.use((req, res, next) => {
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('Keep-Alive', 'timeout=30, max=100');
  next();
});

// 📁 Static files for uploads
app.use('/uploads', express.static(uploadsDir));

// 📋 Logging middleware
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
  next();
});

// 🔗 Connect to MongoDB (with error handling)
const startServer = async () => {
  try {
    await connectDB();
    await seedChallengeTemplates();
  } catch (error) {
    console.log('⚠️ MongoDB not available, running in offline mode');
    console.log('💡 To use MongoDB: Install locally (mongod) or setup MongoDB Atlas');
  }
  
  // 🔌 Routes
  app.use('/api/auth', authRoutes);
  app.use('/api/posts', postRoutes);
  app.use('/api/reels', reelRoutes);
  app.use('/api/challenges', challengeRoutes);
  app.use('/api/messages', messageRoutes);
  app.use('/api/notifications', notificationRoutes);
  app.use('/api/analytics', analyticsRoutes);
  app.use('/api/admin', adminRoutes);

  // ✅ Health check
  app.get('/health', (req, res) => {
    res.status(200).json({ message: 'Server is running' });
  });

  // ❌ 404 Handler
  app.use((req, res) => {
    res.status(404).json({ error: 'Route not found' });
  });

  // 🚨 Error Handler
  app.use((err, req, res, next) => {
    console.error('Error:', err);
    
    // Handle multer errors
    if (err.name === 'MulterError' || err.message.includes('Invalid file type')) {
      return res.status(400).json({ error: err.message });
    }
    
    res.status(err.status || 500).json({
      error: err.message || 'Internal server error',
    });
  });

  // 🎯 Start server
  const PORT = process.env.PORT || 5000;
  app.listen(PORT, () => {
    console.log(`\n🎉 Server is running on http://localhost:${PORT}`);
  });
};

startServer();

