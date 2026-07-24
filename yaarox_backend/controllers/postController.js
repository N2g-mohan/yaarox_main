import fs from 'fs';
import path from 'path';
import Post from '../models/Post.js';
import User from '../models/User.js';
import { createNotification } from './notificationController.js';
import { compressImageFile } from '../utils/mediaCompression.js';
import { uploadImageToCloudinary } from '../services/cloudinaryService.js';

// ✅ Helper function to normalize image URLs
const normalizeImageUrl = (url) => {
  if (!url) return null;
  // Convert old localhost URLs to relative paths
  if (url.includes('localhost:5000')) {
    return url.replace('http://localhost:5000', '');
  }
  return url;
};

// ✅ Helper function to normalize post data
const normalizePost = (post) => {
  try {
    const postObj = post.toObject ? post.toObject() : post;
    if (postObj.image) {
      postObj.image = normalizeImageUrl(postObj.image);
    }
    if (postObj.userId && postObj.userId.profilePicture) {
      postObj.userId.profilePicture = normalizeImageUrl(postObj.userId.profilePicture);
    }
    return postObj;
  } catch (e) {
    return post;
  }
};

const uploadPostImageToCloudinary = async (filePath) => {
  const optimizedPath = await compressImageFile(filePath, {
    quality: 75,
    maxWidth: 1080,
  });

  const uploadResult = await uploadImageToCloudinary(optimizedPath || filePath, {
    folder: 'yaarox/posts',
  });

  return {
    url: uploadResult.secureUrl,
    size: uploadResult.bytes || 0,
  };
};

// ✅ CREATE POST
export const createPost = async (req, res) => {
  try {
    const userId = req.user.id;
    const { title, description } = req.body;

    if (!title) {
      return res.status(400).json({ error: 'Post title is required' });
    }

    // Handle file upload
    let imageUrl = null;
    let imageSize = 0;
    if (req.file) {
      const uploadResult = await uploadPostImageToCloudinary(req.file.path);
      imageUrl = uploadResult.url;
      imageSize = uploadResult.size;
    }

    const newPost = await Post.create({
      userId,
      title,
      description: description || '',
      image: imageUrl,
      imageSize,
    });

    console.log('✅ Post created:', newPost._id);

    res.status(201).json({
      success: true,
      message: 'Post created successfully',
      post: newPost,
    });
  } catch (error) {
    console.error('❌ Create post error:', error.message);
    res.status(500).json({ error: 'Error creating post' });
  }
};

// ✅ GET ALL POSTS
export const getAllPosts = async (req, res) => {
  try {
    const posts = await Post.find()
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    // Normalize image URLs for all posts
    const normalizedPosts = posts.map(post => normalizePost(post));

    console.log('✅ Fetched', posts.length, 'posts');

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
    });
  } catch (error) {
    console.error('❌ Get posts error:', error.message);
    res.status(500).json({ error: 'Error fetching posts' });
  }
};

// ✅ GET USER POSTS
export const getUserPosts = async (req, res) => {
  try {
    const userId = req.user.id;

    const posts = await Post.find({ userId })
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    // Normalize image URLs
    const normalizedPosts = posts.map(post => normalizePost(post));

    console.log('✅ Fetched', posts.length, 'user posts');

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
    });
  } catch (error) {
    console.error('❌ Get user posts error:', error.message);
    res.status(500).json({ error: 'Error fetching posts' });
  }
};

// ✅ GET USER POSTS BY ID
export const getUserPostsById = async (req, res) => {
  try {
    const { userId } = req.params;

    const posts = await Post.find({ userId })
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedPosts = posts.map(post => normalizePost(post));

    console.log('✅ Fetched', posts.length, `posts for user ${userId}`);

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
    });
  } catch (error) {
    console.error('❌ Get user posts by ID error:', error.message);
    res.status(500).json({ error: 'Error fetching user posts' });
  }
};

// ✅ GET SINGLE POST
export const getPost = async (req, res) => {
  try {
    const { postId } = req.params;

    const post = await Post.findById(postId)
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture');

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    // Normalize image URLs
    const normalizedPost = normalizePost(post);

    console.log('✅ Fetched post:', postId);

    res.status(200).json({
      success: true,
      post: normalizedPost,
    });
  } catch (error) {
    console.error('❌ Get post error:', error.message);
    res.status(500).json({ error: 'Error fetching post' });
  }
};

// ✅ UPDATE POST
export const updatePost = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;
    const { title, description } = req.body;

    let post = await Post.findById(postId);

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    if (post.userId.toString() !== userId) {
      return res.status(403).json({ error: 'Unauthorized to update this post' });
    }

    post.title = title || post.title;
    post.description = description || post.description;
    
    // Handle file upload if provided
    if (req.file) {
      const uploadResult = await uploadPostImageToCloudinary(req.file.path);
      post.image = uploadResult.url;
      post.imageSize = uploadResult.size;
    }
    
    post.updatedAt = Date.now();

    post = await post.save();

    console.log('✅ Post updated:', postId);

    res.status(200).json({
      success: true,
      message: 'Post updated successfully',
      post,
    });
  } catch (error) {
    console.error('❌ Update post error:', error.message);
    res.status(500).json({ error: 'Error updating post' });
  }
};

// ✅ DELETE POST
export const deletePost = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;

    const post = await Post.findById(postId);

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    if (post.userId.toString() !== userId) {
      return res.status(403).json({ error: 'Unauthorized to delete this post' });
    }

    await Post.findByIdAndDelete(postId);

    console.log('✅ Post deleted:', postId);

    res.status(200).json({
      success: true,
      message: 'Post deleted successfully',
    });
  } catch (error) {
    console.error('❌ Delete post error:', error.message);
    res.status(500).json({ error: 'Error deleting post' });
  }
};

// ✅ LIKE POST
export const likePost = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;

    let post = await Post.findById(postId);

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    const isLiked = post.likedBy.includes(userId);

    if (isLiked) {
      post.likedBy = post.likedBy.filter((id) => id.toString() !== userId);
      post.likes = Math.max(0, post.likes - 1);
    } else {
      post.likedBy.push(userId);
      post.likes += 1;
    }

    post = await post.save();

    console.log(isLiked ? '❌ Post unliked:' : '❤️ Post liked:', postId);

    res.status(200).json({
      success: true,
      message: isLiked ? 'Post unliked' : 'Post liked',
      post,
    });
  } catch (error) {
    console.error('❌ Like post error:', error.message);
    res.status(500).json({ error: 'Error liking post' });
  }
};

// ✅ ADD COMMENT
export const addComment = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;
    const { comment } = req.body;

    if (!comment) {
      return res.status(400).json({ error: 'Comment is required' });
    }

    let post = await Post.findById(postId);

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    post.comments.push({
      userId,
      comment,
      createdAt: Date.now(),
    });

    post = await post.save();
    post = await post.populate('comments.userId', 'username profilePicture');

    console.log('✅ Comment added to post:', postId);

    res.status(201).json({
      success: true,
      message: 'Comment added successfully',
      post: post.toObject ? post.toObject() : post,
    });
  } catch (error) {
    console.error('❌ Add comment error:', error.message);
    res.status(500).json({ error: 'Error adding comment' });
  }
};

// ✅ SAVE POST
export const savePost = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;

    const user = await User.findById(userId);
    const post = await Post.findById(postId);

    if (!user || !post) {
      return res.status(404).json({ error: 'User or post not found' });
    }

    const isSaved = user.savedPosts.includes(postId);

    if (isSaved) {
      user.savedPosts = user.savedPosts.filter(id => id.toString() !== postId);
    } else {
      user.savedPosts.push(postId);
    }

    await user.save();

    console.log(isSaved ? '📌 Post unsaved:' : '📌 Post saved:', postId);

    res.status(200).json({
      success: true,
      message: isSaved ? 'Post unsaved' : 'Post saved',
      isSaved: !isSaved,
    });
  } catch (error) {
    console.error('❌ Save post error:', error.message);
    res.status(500).json({ error: 'Error saving post' });
  }
};

// ✅ GET SAVED POSTS
export const getSavedPosts = async (req, res) => {
  try {
    const userId = req.user.id;

    const user = await User.findById(userId).populate({
      path: 'savedPosts',
      populate: [
        { path: 'userId', select: 'username email profilePicture bio' },
        { path: 'likedBy', select: 'username' },
        { path: 'comments.userId', select: 'username profilePicture' },
      ],
    });

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const normalizedPosts = user.savedPosts.map(post => normalizePost(post));

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
    });
  } catch (error) {
    console.error('❌ Get saved posts error:', error.message);
    res.status(500).json({ error: 'Error fetching saved posts' });
  }
};

// ✅ SEARCH POSTS
export const searchPosts = async (req, res) => {
  try {
    const { query } = req.query;

    if (!query || query.length < 2) {
      return res.status(400).json({ error: 'Query must be at least 2 characters' });
    }

    const posts = await Post.find({
      $or: [
        { title: { $regex: query, $options: 'i' } },
        { description: { $regex: query, $options: 'i' } },
      ],
    })
      .populate('userId', 'username email profilePicture bio')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .limit(30)
      .sort({ createdAt: -1 });

    const normalizedPosts = posts.map(post => normalizePost(post));

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
    });
  } catch (error) {
    console.error('❌ Search posts error:', error.message);
    res.status(500).json({ error: 'Error searching posts' });
  }
};

// ✅ RECORD POST VIEW (unique viewer count)
export const recordPostView = async (req, res) => {
  try {
    const userId = req.user.id;
    const { postId } = req.params;

    let post = await Post.findById(postId);
    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }

    const existing = (post.viewsBy || []).find(v => v.userId && v.userId.toString() === userId);
    if (!existing) {
      post.views = (post.views || 0) + 1;
      post.viewsBy = post.viewsBy || [];
      post.viewsBy.push({ userId, createdAt: Date.now() });
      post = await post.save();
    }

    post = await post.populate('userId', 'username email profilePicture bio');
    post = await post.populate('comments.userId', 'username profilePicture');

    console.log('✅ Recorded view for post:', postId, 'by user', userId);

    res.status(200).json({ success: true, post: post.toObject ? post.toObject() : post });
  } catch (error) {
    console.error('❌ Record post view error:', error.message);
    res.status(500).json({ error: 'Error recording post view' });
  }
};
