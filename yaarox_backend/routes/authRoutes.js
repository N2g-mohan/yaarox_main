import express from 'express';
import {
  signup,
  login,
  logout,
  getCurrentUser,
  getProfile,
  updateInterests,
  updateProfile,
  updateChatSecurity,
  uploadProfilePicture,
  getUserById,
  followUser,
  unfollowUser,
  getFollowers,
  getFollowing,
  searchUsers,
  changePassword,
  forgotPassword,
  resetPassword,
  requestVerification,
  cancelVerificationRequest,
  googleAuth,
  linkGoogleAccount,
  setupPassword,
} from '../controllers/authController.js';
import { protect, attachUser } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';
import { loginRateLimiter } from '../middlewares/rateLimiter.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import {
  getNearbyUsers,
  resetLocation,
  updateLocation,
} from '../controllers/locationController.js';

const router = express.Router();

// 📝 Public Routes
router.post('/signup', signup);
router.post('/login', loginRateLimiter, login);
router.post('/logout', logout);
router.post('/forgot-password', forgotPassword);
router.post('/reset-password', resetPassword);
router.post('/google', googleAuth);
router.post('/google/link', linkGoogleAccount);

// 🔒 Protected Routes
router.get('/me', protect, getCurrentUser);
router.get('/profile', protect, getProfile);
router.put('/interests', protect, updateInterests);
router.put('/profile', protect, updateProfile);
router.put('/chat-security', protect, updateChatSecurity);
router.put('/location', protect, updateLocation);
router.delete('/location', protect, resetLocation);
router.get('/nearby-users', protect, getNearbyUsers);
router.post('/profile/picture', protect, uploadImage, uploadProfilePicture);
router.post('/change-password', protect, changePassword);
router.post('/setup-password', protect, setupPassword);
router.post('/request-verification', protect, requestVerification);
router.post('/cancel-verification-request', protect, cancelVerificationRequest);

// 👥 User Routes
router.get('/user/:userId', validateObjectId('userId'), attachUser, getUserById);
router.post('/user/:userId/follow', validateObjectId('userId'), protect, followUser);
router.post('/user/:userId/unfollow', validateObjectId('userId'), protect, unfollowUser);
router.get('/user/:userId/followers', validateObjectId('userId'), getFollowers);
router.get('/user/:userId/following', validateObjectId('userId'), getFollowing);
router.get('/search/users', protect, searchUsers);

export default router;
