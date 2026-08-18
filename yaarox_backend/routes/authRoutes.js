import express from 'express';
import {
  signup,
  login,
  logout,
  getCurrentUser,
  getProfile,
  updateProfile,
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
} from '../controllers/authController.js';
import { protect, attachUser } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';

const router = express.Router();

// 📝 Public Routes
router.post('/signup', signup);
router.post('/login', login);
router.post('/logout', logout);
router.post('/forgot-password', forgotPassword);
router.post('/reset-password', resetPassword);

// 🔒 Protected Routes
router.get('/me', protect, getCurrentUser);
router.get('/profile', protect, getProfile);
router.put('/profile', protect, updateProfile);
router.post('/profile/picture', protect, uploadImage, uploadProfilePicture);
router.post('/change-password', protect, changePassword);
router.post('/request-verification', protect, requestVerification);

// 👥 User Routes
router.get('/user/:userId', attachUser, getUserById);
router.post('/user/:userId/follow', protect, followUser);
router.post('/user/:userId/unfollow', protect, unfollowUser);
router.get('/user/:userId/followers', getFollowers);
router.get('/user/:userId/following', getFollowing);
router.get('/search/users', protect, searchUsers);

export default router;
