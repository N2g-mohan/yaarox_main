import express from 'express';
import {
  createPost,
  getAllPosts,
  getUserPosts,
  getUserPostsById,
  getPost,
  recordPostView,
  updatePost,
  deletePost,
  likePost,
  addComment,
  savePost,
  sharePost,
  getSavedPosts,
  getUserSavedPosts,
  searchPosts,
  reportPost,
  togglePostPreference,
} from '../controllers/postController.js';
import { attachUser, protect } from '../middlewares/auth.js';
import { uploadImage } from '../middlewares/multer.js';
import { validateObjectId } from '../middlewares/validateObjectId.js';
import {
  feedRateLimiter,
  searchRateLimiter,
  likeRateLimiter,
  saveRateLimiter,
  shareRateLimiter,
} from '../middlewares/rateLimiter.js';

const router = express.Router();

// 📝 POST Routes
router.post('/', protect, uploadImage, createPost); // Create post with image
router.get('/', attachUser, feedRateLimiter, getAllPosts); // Get all posts
router.get('/search', attachUser, searchRateLimiter, searchPosts); // Search posts
router.get('/user/posts', protect, getUserPosts); // Get current user's posts
router.get('/user/:userId/posts', validateObjectId('userId'), attachUser, getUserPostsById); // Get another user's posts
router.get('/user/:userId/saved', validateObjectId('userId'), attachUser, getUserSavedPosts);
router.get('/saved', protect, getSavedPosts); // Get saved posts
router.get('/:postId', validateObjectId('postId'), attachUser, getPost); // Get single post
router.post('/:postId/view', validateObjectId('postId'), protect, recordPostView); // Record post view (unique)
router.put('/:postId', validateObjectId('postId'), protect, uploadImage, updatePost); // Update post with image
router.delete('/:postId', validateObjectId('postId'), protect, deletePost); // Delete post
router.post('/:postId/like', validateObjectId('postId'), protect, likeRateLimiter, likePost); // Like/Unlike post
router.post('/:postId/save', validateObjectId('postId'), protect, saveRateLimiter, savePost); // Save/Unsave post
router.post('/:postId/share', validateObjectId('postId'), protect, shareRateLimiter, sharePost); // Share post
router.post('/:postId/comment', validateObjectId('postId'), protect, addComment); // Add comment to post
router.post('/:postId/report', validateObjectId('postId'), protect, reportPost); // Report post
router.post('/:postId/preference', validateObjectId('postId'), protect, togglePostPreference); // Interested / Not interested

export default router;
