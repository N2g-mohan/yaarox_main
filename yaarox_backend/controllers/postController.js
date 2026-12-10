import mongoose from 'mongoose';
import Post from '../models/Post.js';
import User from '../models/User.js';
import ShareEvent from '../models/ShareEvent.js';
import { createNotification } from '../services/notificationService.js';
import {
  MAX_CAPTION_LENGTH,
  normalizePostInput,
} from '../utils/postPayload.js';
import { buildUserContentCountUpdate } from '../utils/userContentCounts.js';
import { applySaveCountDelta, applyShareCountDelta, applyCommentCountDelta } from '../utils/contentCounters.js';
import { normalizeVisibility, canUserViewContent } from '../utils/contentAccess.js';
import { normalizeReportPayload } from '../utils/reportPayload.js';
import { resolvePreferenceState } from '../utils/contentPreference.js';
import Report from '../models/Report.js';
import PostViewAnalytics from '../models/PostViewAnalytics.js';
import DailyAnalytics from '../models/DailyAnalytics.js';
import { buildContentAnalyticsSummary } from '../utils/analytics.js';
import { mediaStorage } from '../services/mediaStorage.js';
import { evaluateViewEligibility, getCooldownMs, getViewerIdentity } from '../utils/viewCounting.js';
import { feedConfig } from '../config/feed.js';
import { INTEREST_CATEGORIES } from '../utils/interestCategories.js';
import {
  buildFeedCursorFilter,
  buildFeedPage,
  buildFeedVisibilityFilter,
  decodeFeedCursor,
  feedSort,
  InvalidFeedCursorError,
  isFeedQueryTimeout,
  parseFeedLimit,
} from '../utils/feedPagination.js';
import { buildProtectedMediaUrl, isLocalMediaUrl } from '../utils/mediaAccess.js';
import {
  canViewProfileCategory,
  canViewProfileContent,
} from '../utils/profileAccess.js';

// ✅ Helper function to normalize image URLs
const normalizeImageUrl = (url) => {
  if (!url) return null;

  if (url.includes('localhost:5000')) {
    return url.replace('http://localhost:5000', '');
  }

  if (url.includes('/uploads/') || url.includes('\\uploads\\')) {
    return url.replace(/.*uploads[\\/]/, '/uploads/').replace(/\\/g, '/');
  }

  return url;
};


const resolveMentionUserIds = async (mentions = []) => {
  const uniqueNames = [...new Set((mentions || [])
    .map((mention) => String(mention || '').trim())
    .filter(Boolean))];

  if (!uniqueNames.length) return [];

  const users = await User.find({ username: { $in: uniqueNames } }).select('_id username');
  return users.map((user) => user._id);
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
    if (Array.isArray(postObj.media) && normalizeVisibility(postObj.visibility) !== 'public') {
      postObj.media = postObj.media.map((item, index) => {
        const normalizedUrl = normalizeImageUrl(item.url);
        return isLocalMediaUrl(normalizedUrl)
          ? { ...item, url: buildProtectedMediaUrl('post', postObj._id, `image-${index}`) }
          : { ...item, url: normalizedUrl };
      });
    }
    if (Array.isArray(postObj.comments)) {
      postObj.comments = postObj.comments.filter(
        (comment) =>
          comment.isAuthorDeactivated !== true && comment.userId != null,
      );
      postObj.comments.forEach((comment) => {
        delete comment.isAuthorDeactivated;
      });
      postObj.commentsCount = postObj.comments.length;
    }
    delete postObj.isAuthorDeactivated;
    delete postObj.deactivatedLikes;
    return postObj;
  } catch (e) {
    return post;
  }
};

const getUploadedPostImages = (req) => {
  const files = [
    ...(req.files?.images || []),
    ...(req.files?.image || []),
  ];

  if (files.length > 0) return files;
  return req.file ? [req.file] : [];
};

const uploadPostImages = async (files, userId, folder) => {
  const uploadedMedia = [];

  for (const [index, file] of files.entries()) {
    const storedMedia = await mediaStorage.upload(null, {
      storageKey: `posts/${userId}/${Date.now()}-${index}-image`,
      resourceType: 'image',
      folder,
      file,
    });

    uploadedMedia.push({
      url: storedMedia.url,
      publicId: storedMedia.publicId || '',
      size: storedMedia.size || file.size || 0,
      width: storedMedia.width || 0,
      height: storedMedia.height || 0,
      format: storedMedia.format || '',
      alt: '',
    });
  }

  return uploadedMedia;
};

// ✅ CREATE POST
export const createPost = async (req, res) => {
  try {
    const userId = req.user.id;
    const payload = normalizePostInput(req.body, []);
    const visibility = normalizeVisibility(payload.visibility ?? payload.privacy);

    if (!payload.caption?.trim()) {
      return res.status(400).json({ error: 'Post caption is required' });
    }

    if (payload.caption.length > MAX_CAPTION_LENGTH) {
      return res.status(400).json({
        error: `Caption cannot exceed ${MAX_CAPTION_LENGTH} characters`,
      });
    }

    const media = await uploadPostImages(
      getUploadedPostImages(req),
      userId,
      'yaarox/posts',
    );
    media.forEach((item) => {
      item.alt = payload.caption?.trim() || 'post media';
    });

    const mentionUserIds = await resolveMentionUserIds(payload.mentions || []);

    const postPayload = {
      userId,
      ...payload,
      mentions: mentionUserIds,
      visibility,
      allowComments: payload.allowComments ?? true,
      allowLikes: payload.allowLikes ?? true,
      allowShare: payload.allowShare ?? true,
      media,
    };

    const newPost = await Post.create(postPayload);

    await User.findByIdAndUpdate(userId, buildUserContentCountUpdate({ postsDelta: 1, reelsDelta: 0 }), { new: true });

    for (const mentionedUserId of mentionUserIds) {
      await createNotification({
        userId: mentionedUserId,
        fromUserId: userId,
        type: 'POST_MENTION',
        postId: newPost._id,
        message: 'You were mentioned in a post.',
        idempotencyKey: `post-mention:${newPost._id}:${mentionedUserId}`,
      });
    }

    console.log('✅ Post created:', newPost._id);

    res.status(201).json({
      success: true,
      message: 'Post created successfully',
      post: normalizePost(newPost),
    });
  } catch (error) {
    console.error('❌ Create post error:', error.message);
    res.status(500).json({ error: 'Error creating post' });
  }
};

// ✅ GET ALL POSTS
export const togglePostPreference = async (req, res) => {
  try {
    const userId = req.user?.id;
    const { action } = req.body || {};
    const postId = req.params.postId || req.body.postId;

    if (!userId) {
      return res.status(401).json({ error: 'Authentication required' });
    }

    if (!postId) {
      return res.status(400).json({ error: 'Post ID is required' });
    }

    const post = await Post.findById(postId);
    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
    }

    const state = resolvePreferenceState({
      currentInterested: (post.interestedBy || []).some((id) => id.toString() === userId),
      currentNotInterested: (post.notInterestedBy || []).some((id) => id.toString() === userId),
      action,
    });

    const interestedBy = (post.interestedBy || []).map((id) => id.toString());
    const notInterestedBy = (post.notInterestedBy || []).map((id) => id.toString());
    const nextInterested = new Set(interestedBy);
    const nextNotInterested = new Set(notInterestedBy);

    if (state.interested) {
      nextInterested.add(userId);
      nextNotInterested.delete(userId);
    } else if (state.notInterested) {
      nextNotInterested.add(userId);
      nextInterested.delete(userId);
    } else {
      nextInterested.delete(userId);
      nextNotInterested.delete(userId);
    }

    post.interestedBy = Array.from(nextInterested);
    post.notInterestedBy = Array.from(nextNotInterested);
    await post.save();

    return res.status(200).json({
      success: true,
      message: 'Post preference updated',
      post: normalizePost(post),
    });
  } catch (error) {
    console.error('❌ Toggle post preference error:', error.message);
    return res.status(500).json({ error: 'Error updating post preference' });
  }
};

export const reportPost = async (req, res) => {
  try {
    const userId = req.user?.id;
    const body = req.body || {};
    const postId = req.params.postId || body.postId || body.contentId;

    if (!postId) {
      return res.status(400).json({ error: 'Post ID is required' });
    }

    const normalized = normalizeReportPayload({
      contentType: 'post',
      contentId: postId,
      reason: body.reason,
      details: body.details,
    });

    const report = await Report.create({
      contentType: normalized.contentType,
      contentId: normalized.contentId,
      reporterUserId: userId || null,
      reason: normalized.reason,
      details: normalized.details,
    });

    return res.status(201).json({
      success: true,
      message: 'Post reported successfully',
      report,
    });
  } catch (error) {
    console.error('❌ Report post error:', error.message);
    return res.status(500).json({ error: 'Error reporting post' });
  }
};

export const getAllPosts = async (req, res) => {
  try {
    const limit = parseFeedLimit(req.query.limit);
    const cursor = req.query.cursor ? decodeFeedCursor(req.query.cursor) : null;
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());
    const visibilityFilter = buildFeedVisibilityFilter({ viewerId, followingIds: viewerFollowingIds });
    const requestedInterests = String(req.query.interests || '')
      .split(',')
      .map((item) => item.trim())
      .filter((item) => INTEREST_CATEGORIES.some(
        (category) => category.toLowerCase() === item.toLowerCase(),
      ));
    const categoryRegexes = requestedInterests.map((category) => (
      new RegExp(`^${category.replace(/[.*+?^${}()|[\\]\\]/g, '\\$&')}$`, 'i')
    ));
    const categoryFilter = categoryRegexes.length
      ? { category: { $in: categoryRegexes } }
      : null;
    const baseFilter = categoryFilter
      ? { $and: [visibilityFilter, categoryFilter] }
      : visibilityFilter;
    const queryFilter = cursor
      ? { $and: [baseFilter, buildFeedCursorFilter(cursor)] }
      : baseFilter;

    let posts = await Post.find(queryFilter)
      .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort(feedSort)
      .limit(limit + 1)
      .maxTimeMS(feedConfig.queryTimeoutMs);

    if (requestedInterests.length && !cursor && posts.length < limit + 1) {
      const existingPostIds = new Set(posts.map((post) => post._id.toString()));
      const fallbackPosts = await Post.find(visibilityFilter)
        .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
        .populate('likedBy', 'username')
        .populate('comments.userId', 'username profilePicture')
        .sort(feedSort)
        .limit(Math.max(limit, 50))
        .maxTimeMS(feedConfig.queryTimeoutMs);

      fallbackPosts.sort(() => Math.random() - 0.5);
      posts = posts.concat(
        fallbackPosts.filter((post) => !existingPostIds.has(post._id.toString())),
      ).slice(0, limit + 1);
    }

    const page = buildFeedPage(posts, limit);
    const normalizedPosts = page.items
      .filter((post) => canViewProfileCategory(post.userId, viewerId, 'posts'))
      .map((post) => normalizePost(post));

    console.log('✅ Fetched', posts.length, 'posts');

    res.status(200).json({
      success: true,
      posts: normalizedPosts,
      nextCursor: page.nextCursor,
      hasMore: page.hasMore,
    });
  } catch (error) {
    if (error instanceof InvalidFeedCursorError || error.statusCode === 400) {
      return res.status(400).json({ error: error.message });
    }
    if (isFeedQueryTimeout(error)) {
      return res.status(503).json({ error: 'Feed query timed out' });
    }
    console.error('❌ Get posts error:', error.message);
    return res.status(500).json({ error: 'Error fetching posts' });
  }
};

// ✅ GET USER POSTS
export const getUserPosts = async (req, res) => {
  try {
    const rawUserId = req.user._id || req.user.id;
    const userObjectId = mongoose.Types.ObjectId.isValid(rawUserId)
      ? new mongoose.Types.ObjectId(rawUserId)
      : null;
    const userStringId = rawUserId?.toString();

    const query = userObjectId
      ? { $or: [{ userId: userObjectId }, { userId: userStringId }] }
      : { userId: userStringId };

    const posts = await Post.find(query)
      .populate('userId', 'username email profilePicture bio isVerified verificationStatus verificationType isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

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
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());

    const userObjectId = mongoose.Types.ObjectId.isValid(userId)
      ? new mongoose.Types.ObjectId(userId)
      : null;
    const userStringId = userId?.toString();

    const query = userObjectId
      ? { $or: [{ userId: userObjectId }, { userId: userStringId }] }
      : { userId: userStringId };

    const posts = await Post.find(query)
      .populate('userId', 'username email profilePicture bio isVerified verificationStatus verificationType isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .sort({ createdAt: -1 });

    const normalizedPosts = posts
      .filter((post) => {
        const ownerId = post.userId?._id || post.userId;
        return canUserViewContent({
          visibility: post.visibility,
          ownerId,
          viewerId,
          viewerFollowingIds,
        }) && canViewProfileCategory(post.userId, viewerId, 'posts');
      })
      .map(post => normalizePost(post));

    console.log('✅ Fetched', normalizedPosts.length, `posts for user ${userId}`);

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
      .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture');

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }
    const normalizedPost = normalizePost(post);
    const ownerId = normalizedPost.userId?._id || normalizedPost.userId;
    const viewerId = req.user?.id;
    const viewer = viewerId ? await User.findById(viewerId).select('followingList') : null;
    const viewerFollowingIds = (viewer?.followingList || []).map((id) => id.toString());

    const canView = canUserViewContent({
      visibility: normalizedPost.visibility,
      ownerId,
      viewerId,
      viewerFollowingIds,
    }) && canViewProfileCategory(normalizedPost.userId, viewerId, 'posts');

    if (!canView) {
      return res.status(403).json({ error: 'You are not allowed to view this post' });
    }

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
    const payload = normalizePostInput(req.body, []);

    let post = await Post.findById(postId);

    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
    }

    if (post.userId.toString() !== userId) {
      return res.status(403).json({ error: 'Unauthorized to update this post' });
    }

    if (payload.caption?.trim()) {
      post.caption = payload.caption.trim();
    }
    if (payload.hashtags.length) {
      post.hashtags = payload.hashtags;
    }
    if (payload.mentions?.length) {
      post.mentions = await resolveMentionUserIds(payload.mentions);
    }
    if (payload.location?.name) {
      post.location = payload.location;
    }
    post.visibility = payload.visibility ?? post.visibility;
    post.allowComments = payload.allowComments ?? post.allowComments;
    post.allowLikes = payload.allowLikes ?? post.allowLikes;
    post.allowShare = payload.allowShare ?? post.allowShare;

    const uploadedImages = getUploadedPostImages(req);
    if (uploadedImages.length > 0) {
      post.media = await uploadPostImages(
        uploadedImages,
        userId,
        'yaarox/posts',
      );
      post.media.forEach((item) => {
        item.alt = payload.caption?.trim() || 'post media';
      });
    }

    post.updatedAt = Date.now();

    post = await post.save();

    console.log('✅ Post updated:', postId);

    res.status(200).json({
      success: true,
      message: 'Post updated successfully',
      post: normalizePost(post),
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
    await User.findByIdAndUpdate(userId, buildUserContentCountUpdate({ postsDelta: -1, reelsDelta: 0 }), { new: true });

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
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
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
    if (!isLiked) {
      await createNotification({
        userId: post.userId,
        fromUserId: userId,
        type: 'POST_LIKE',
        postId: post._id,
        message: 'Someone liked your post.',
        idempotencyKey: `post-like:${post._id}:${userId}:${post.updatedAt?.getTime?.() || Date.now()}`,
      });
    }
    post = await post.populate('userId', 'username email profilePicture bio');
    post = await post.populate('comments.userId', 'username profilePicture');
    post = await post.populate('likedBy', 'username');

    const normalizedPost = normalizePost(post);

    console.log(isLiked ? '❌ Post unliked:' : '❤️ Post liked:', postId);

    res.status(200).json({
      success: true,
      message: isLiked ? 'Post unliked' : 'Post liked',
      post: normalizedPost,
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
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
    }

    if (!post.allowComments) {
      return res.status(403).json({ error: 'Comments are disabled for this post' });
    }

    post.comments.push({
      userId,
      comment,
      createdAt: Date.now(),
    });
    const newComment = post.comments[post.comments.length - 1];
    post.commentsCount = applyCommentCountDelta(post, 1).commentsCount;

    post = await post.save();
    await createNotification({
      userId: post.userId,
      fromUserId: userId,
      type: 'POST_COMMENT',
      postId: post._id,
      commentId: newComment?._id,
      message: 'Someone commented on your post.',
      idempotencyKey: `post-comment:${newComment?._id || `${post._id}:${userId}:${Date.now()}`}`,
    });
    post = await post.populate('userId', 'username email profilePicture bio');
    post = await post.populate('comments.userId', 'username profilePicture');
    post = await post.populate('likedBy', 'username');

    const normalizedPost = normalizePost(post);

    console.log('✅ Comment added to post:', postId);

    res.status(201).json({
      success: true,
      message: 'Comment added successfully',
      post: normalizedPost,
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

    const existingPost = await Post.findById(postId);
    if (!existingPost) {
      return res.status(404).json({ error: 'Post not found' });
    }
    if (!await canViewProfileContent(existingPost.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
    }

    const user = await User.findById(userId);

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const isSaved = user.savedPosts.includes(postId);

    if (isSaved) {
      user.savedPosts = user.savedPosts.filter(id => id.toString() !== postId);
      existingPost.saveCount = Math.max(0, Number(existingPost.saveCount || 0) - 1);
    } else {
      user.savedPosts.push(postId);
      existingPost.saveCount = Number(existingPost.saveCount || 0) + 1;
    }

    await Promise.all([user.save(), existingPost.save()]);

    console.log(isSaved ? '📌 Post unsaved:' : '📌 Post saved:', postId);

    res.status(200).json({
      success: true,
      message: isSaved ? 'Post unsaved' : 'Post saved',
      isSaved: !isSaved,
      saveCount: existingPost?.saveCount ?? 0,
    });
  } catch (error) {
    console.error('❌ Save post error:', error.message);
    res.status(500).json({ error: 'Error saving post' });
  }
};

export const sharePost = async (req, res) => {
  try {
    const userId = req.user?.id;
    const { postId } = req.params;

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: 'Authentication required',
      });
    }

    if (!postId) {
      return res.status(400).json({
        success: false,
        error: 'Post ID is required',
      });
    }

    const post = await Post.findById(postId);

    if (!post || post.isDeleted) {
      return res.status(404).json({
        success: false,
        error: 'Post not found',
      });
    }
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({
        success: false,
        error: 'This profile has not shared its posts with you',
      });
    }

    if (!post.allowShare) {
      return res.status(403).json({
        success: false,
        error: 'Sharing is disabled for this post',
      });
    }

    // Check whether this user already shared this content.
    const existingShare = await ShareEvent.findOne({
      userId,
      contentId: post._id,
      contentType: 'post',
    }).lean();

    if (existingShare) {
      return res.status(200).json({
        success: true,
        alreadyShared: true,
        message: 'Post already shared',
        shareCount: Number(post.shareCount || 0),
      });
    }

    // Create per-user share proof.
    const shareEvent = await ShareEvent.create({
      userId,
      contentId: post._id,
      contentType: 'post',
    });

    // Update aggregate counter.
    post.shareCount =
      Number(post.shareCount || 0) + 1;

    await post.save();
    await createNotification({
      userId: post.userId,
      fromUserId: userId,
      type: 'POST_SHARE',
      postId: post._id,
      message: 'Someone shared your post.',
      idempotencyKey: `post-share:${shareEvent._id}`,
    });

    return res.status(200).json({
      success: true,
      alreadyShared: false,
      message: 'Post shared successfully',
      shareCount: post.shareCount,
    });
  } catch (error) {
    // Handles concurrent duplicate requests.
    if (error?.code === 11000) {
      return res.status(200).json({
        success: true,
        alreadyShared: true,
        message: 'Post already shared',
      });
    }

    console.error(
      '❌ Share post error:',
      error.message
    );

    return res.status(500).json({
      success: false,
      error: 'Error sharing post',
    });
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

export const getUserSavedPosts = async (req, res) => {
  try {
    const viewerId = req.user?.id;
    const [owner, viewer] = await Promise.all([
      User.findById(req.params.userId)
      .populate({
        path: 'savedPosts',
        populate: [
          { path: 'userId', select: 'username email profilePicture bio isPrivate followerPermissions' },
          { path: 'likedBy', select: 'username' },
          { path: 'comments.userId', select: 'username profilePicture' },
        ],
      }),
      viewerId ? User.findById(viewerId).select('followingList') : null,
    ]);
    if (!owner) return res.status(404).json({ error: 'User not found' });
    if (!canViewProfileCategory(owner, viewerId, 'savedPosts')) {
      return res.status(403).json({ error: 'Saved posts are not shared with this account' });
    }

    const posts = (owner.savedPosts ?? []).filter((post) => {
      const ownerId = post.userId?._id || post.userId;
      return canViewProfileCategory(post.userId, viewerId, 'posts') &&
        canUserViewContent({
          visibility: post.visibility,
          ownerId,
          viewerId,
          viewerFollowingIds: (viewer?.followingList ?? []).map((id) => id.toString()),
        });
    }).map((post) => normalizePost(post));

    return res.status(200).json({ success: true, posts });
  } catch (error) {
    console.error('Get user saved posts error:', error.message);
    return res.status(500).json({ error: 'Error fetching saved posts' });
  }
};

// ✅ SEARCH POSTS
export const searchPosts = async (req, res) => {
  try {
    const { query } = req.query;
    const trimmedQuery = String(query || '').trim();

    if (!trimmedQuery || trimmedQuery.length < 2) {
      return res.status(400).json({ error: 'Query must be at least 2 characters' });
    }

    const searchRegex = new RegExp(trimmedQuery.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');

    const posts = await Post.find({
      $or: [
        { title: searchRegex },
        { caption: searchRegex },
        { description: searchRegex },
        { hashtags: searchRegex },
        { category: searchRegex },
        { location: { $exists: true, $type: 'object' } },
      ],
    })
      .populate('userId', 'username email profilePicture bio isPrivate followerPermissions')
      .populate('likedBy', 'username')
      .populate('comments.userId', 'username profilePicture')
      .limit(30)
      .sort({ createdAt: -1 });

    const normalizedPosts = posts
      .filter((post) => {
        const haystack = [
          post.title,
          post.caption,
          post.description,
          Array.isArray(post.hashtags) ? post.hashtags.join(' ') : '',
          post.category,
          post.location?.name || '',
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();

        return haystack.includes(trimmedQuery.toLowerCase()) &&
          canViewProfileCategory(post.userId, req.user?.id, 'posts');
      })
      .map((post) => normalizePost(post));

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
    const userId = req.user?.id || null;
    const { postId } = req.params;
    const body = req.body || {};
    const duration = Number(body.duration || 0);
    const sessionId = body.sessionId?.toString() || '';
    const source = body.source?.toString() || 'feed';

    let post = await Post.findById(postId);
    if (!post) {
      return res.status(404).json({ error: 'Post not found' });
    }
    if (!await canViewProfileContent(post.userId, userId, 'posts')) {
      return res.status(403).json({ error: 'This profile has not shared its posts with you' });
    }

    const cooldownMs = getCooldownMs();
    const viewerIdentity = getViewerIdentity({ userId, sessionId });
    const recentView = await PostViewAnalytics.findOne({
      postId,
      $or: [
        ...(userId ? [{ userId }] : []),
        ...(sessionId ? [{ sessionId }] : []),
      ],
      createdAt: { $gte: new Date(Date.now() - cooldownMs) },
    }).sort({ createdAt: -1 });
    const eligibility = evaluateViewEligibility({
      contentType: 'post',
      duration,
      lastViewedAt: recentView?.createdAt,
      cooldownMs,
    });

    if (!eligibility.shouldCount || recentView) {
      post = await post.populate('userId', 'username email profilePicture bio');
      post = await post.populate('comments.userId', 'username profilePicture');
      post = await post.populate('likedBy', 'username');

      const normalizedPost = normalizePost(post);
      normalizedPost.analytics = buildContentAnalyticsSummary(
        {
          totalViews: post.views || 0,
          uniqueViews: post.uniqueViews || 0,
          likes: post.likes,
          comments: post.commentsCount,
          shares: post.shareCount,
          saves: post.saveCount,
          totalWatchTime: post.totalWatchTime || 0,
          averageWatchTime: post.averageWatchTime || 0,
          completionRate: post.completionRate || 0,
          rewatchCount: post.repeatViews || 0,
          reach: post.reach || 0,
          impressions: post.impressions || 0,
        },
        { contentType: 'post', createdAt: post.createdAt }
      );
      return res.status(200).json({ success: true, ignored: true, reason: recentView ? 'cooldown-active' : eligibility.reason, post: normalizedPost, analytics: normalizedPost.analytics });
    }

    const existingView = (post.viewsBy || []).find((entry) => {
      if (entry.userId) {
        return entry.userId.toString() === userId;
      }
      return entry.identity === viewerIdentity;
    });
    const isNewUniqueView = !existingView;

    post.views = (post.views || 0) + 1;
    if (isNewUniqueView) {
      post.uniqueViews = (post.uniqueViews || 0) + 1;
      post.firstViewedAt = post.firstViewedAt || new Date();
      post.viewsBy = post.viewsBy || [];
      post.viewsBy.push({ userId, identity: viewerIdentity, createdAt: Date.now() });
    } else {
      post.repeatViews = (post.repeatViews || 0) + 1;
    }

    post.totalWatchTime = (post.totalWatchTime || 0) + Math.max(0, duration);
    post.averageWatchTime = post.totalWatchTime / Math.max(1, post.views || 1);
    post.lastViewedAt = new Date();
    post.reach = Math.max(post.reach || 0, post.uniqueViews || 0);
    post.impressions = Math.max(post.impressions || 0, post.views || 0);
    post.completionRate = post.views > 0 ? Math.min(1, (post.completionRate || 0)) : 0;

    await PostViewAnalytics.findOneAndUpdate(
      { postId, userId, sessionId: sessionId || { $exists: true } },
      {
        $setOnInsert: {
          postId,
          userId,
          sessionId,
          source,
          createdAt: new Date(),
          firstViewedAt: new Date(),
        },
        $set: {
          duration: Math.max(duration, 0),
          watchDuration: Math.max(duration, 0),
          watchPercentage: 0,
          completed: false,
          replay: false,
          lastViewedAt: new Date(),
          source,
        },
      },
      { upsert: true, new: true }
    );

    const dateKey = new Date().toISOString().slice(0, 10);
    await DailyAnalytics.findOneAndUpdate(
      { date: dateKey, ownerId: post.userId, contentType: 'post' },
      {
        $inc: {
          views: 1,
          uniqueViews: isNewUniqueView ? 1 : 0,
          saves: 0,
          likes: 0,
          comments: 0,
          shares: 0,
          watchTime: Math.max(0, duration),
        },
        $setOnInsert: { date: dateKey, ownerId: post.userId, contentType: 'post' },
      },
      { upsert: true, new: true }
    );

    post = await post.save();
    post = await post.populate('userId', 'username email profilePicture bio');
    post = await post.populate('comments.userId', 'username profilePicture');
    const normalizedPost = normalizePost(post);

    normalizedPost.analytics = buildContentAnalyticsSummary(
      {
        totalViews: post.views,
        uniqueViews: post.uniqueViews,
        likes: post.likes,
        comments: post.commentsCount,
        shares: post.shareCount,
        saves: post.saveCount,
        totalWatchTime: post.totalWatchTime,
        averageWatchTime: post.averageWatchTime,
        completionRate: post.completionRate,
        rewatchCount: post.repeatViews,
        reach: post.reach,
        impressions: post.impressions,
      },
      { contentType: 'post', createdAt: post.createdAt }
    );

    console.log('✅ Recorded view for post:', postId, 'by user', userId);

    res.status(200).json({ success: true, post: normalizedPost, analytics: normalizedPost.analytics });
  } catch (error) {
    console.error('❌ Record post view error:', error.message);
    res.status(500).json({ error: 'Error recording post view' });
  }
};
