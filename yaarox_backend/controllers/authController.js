import mongoose from 'mongoose';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import User from '../models/User.js';
import jwt from 'jsonwebtoken';
import bcryptjs from 'bcryptjs';
import { compressImageFile } from '../utils/mediaCompression.js';
import { saveUser as saveMemoryUser } from '../utils/memoryDB.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import { normalizeVerificationStatus, isVerifiedStatus, canSubmitVerificationRequest } from '../utils/verificationStatus.js';

// ✅ Helper function to normalize image URLs
const normalizeImageUrl = (url) => {
  if (!url) return null;
  // Convert old localhost URLs to relative paths
  if (url && url.includes('localhost:5000')) {
    return url.replace('http://localhost:5000', '');
  }
  return url;
};

const buildLocalUploadUrl = (filePath) => {
  if (!filePath) return null;
  const normalized = filePath.replace(/\\/g, '/');
  const match = normalized.match(/.*(\/uploads\/.*)$/);
  return match ? match[1] : normalized;
};

const createPasswordResetToken = () => {
  const resetToken = crypto.randomBytes(20).toString('hex');
  const resetTokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');
  return { resetToken, resetTokenHash };
};

const generateToken = (userId) => {
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable is missing. Set it before starting the server.');
  }

  return jwt.sign({ id: userId }, jwtSecret, {
    expiresIn: '30d',
  });
};

export const signup = async (req, res) => {
  try {
    const { username, email, password } = req.body;

    if (!username || !email || !password) {
      return res.status(400).json({ error: 'Please provide all required fields' });
    }

    const emailRegex = /^\w+([.-]?\w+)*@\w+([.-]?\w+)*(\.\w{2,3})+$/;
    if (!emailRegex.test(email)) {
      return res.status(400).json({ error: 'Please provide a valid email' });
    }

    const existingUserByEmail = await User.findOne({ email });
    const existingUserByUsername = await User.findOne({ username });
    
    if (existingUserByEmail || existingUserByUsername) {
      return res.status(409).json({ error: 'User already exists with that email or username' });
    }

    // Create new user with default profile data
    const newUser = await User.create({
      username,
      email,
      password: password,
      bio: 'New user',
      followers: 0,
      following: 0,
      posts: 0,
      profilePicture: null,
    });

    // Save to in-memory user DB for offline mode so other services can resolve username
    try {
      saveMemoryUser({ id: newUser._id?.toString ? newUser._id.toString() : newUser._id, username: newUser.username, profilePicture: newUser.profilePicture });
    } catch (e) {
      // ignore memory DB errors
    }

    console.log('✅ User created:', newUser.username);

    const token = generateToken(newUser._id);

    res.status(201).json({
      success: true,
      message: 'User registered successfully',
      token,
      user: {
        id: newUser._id,
        username: newUser.username,
        email: newUser.email,
        bio: newUser.bio,
        followers: newUser.followers,
        following: newUser.following,
        posts: newUser.posts,
        profilePicture: newUser.profilePicture,
        isVerified: newUser.isVerified,
      },
    });
  } catch (error) {
    console.error('❌ Signup error:', error.message);
    res.status(500).json({ error: error.message || 'Server error during registration' });
  }
};

export const login = async (req, res) => {
  try {
    const { username, email, password } = req.body;
    const loginIdentifier = username || email;
    
    console.log('Login attempt for:', loginIdentifier, 'with password:', password ? '***' : 'none');

    if (!loginIdentifier || !password) {
      return res.status(400).json({ error: 'Please provide username/email and password' });
    }

    // Find user by username OR email
    const user = await User.findOne({
      $or: [
        { username: loginIdentifier },
        { email: loginIdentifier }
      ]
    }).select('+password');

    if (!user) {
      console.log('❌ User not found:', loginIdentifier);
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    console.log('✅ User found:', user.username, 'Email:', user.email);
    console.log('📦 Stored password hash length:', user.password.length);
    console.log('🔑 Provided password:', password);

    const isPasswordMatch = await bcryptjs.compare(password, user.password);
    console.log('🔐 Password match result:', isPasswordMatch);
    
    if (!isPasswordMatch) {
      console.log('❌ Password mismatch for user:', user.username);
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    console.log('✅ Password verified for user:', user.username);
    const token = generateToken(user._id);

    res.status(200).json({
      success: true,
      message: 'Login successful',
      token,
      user: {
        id: user._id,
        username: user.username,
        email: user.email,
      },
    });
  } catch (error) {
    console.error('❌ Login error:', error);
    res.status(500).json({ error: 'Server error during login' });
  }
};

export const logout = async (req, res) => {
  try {
    res.status(200).json({
      success: true,
      message: 'Logged out successfully',
    });
  } catch (error) {
    res.status(500).json({ error: 'Server error during logout' });
  }
};

export const getCurrentUser = async (req, res) => {
  try {
    const user = await User.findById(req.user.id);
    
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));

    res.status(200).json({
      success: true,
      user: {
        id: user._id,
        username: user.username,
        email: user.email,
        createdAt: user.createdAt,
        isVerified: isVerifiedStatus(verificationStatus),
        verificationStatus,
        verificationType: user.verificationType || '',
      },
    });
  } catch (error) {
    res.status(500).json({ error: 'Error fetching user' });
  }
};

export const getProfile = async (req, res) => {
  try {
    const userId = req.user.id || req.user._id;
    console.log('Fetching profile for user:', userId);

    const user = await User.findById(userId);
    
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const [postCount, reelCount] = await Promise.all([
      Post.countDocuments({ $or: [{ userId: user._id }, { userId: user._id.toString() }] }),
      Reel.countDocuments({ $or: [{ userId: user._id }, { userId: user._id.toString() }] }),
    ]);

    const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
    const safeFollowers = Array.isArray(user.followersList) ? user.followersList : [];
    const safeFollowing = Array.isArray(user.followingList) ? user.followingList : [];
    const followersCount = safeFollowers.length > 0 ? safeFollowers.length : (user.followers || 0);
    const followingCount = safeFollowing.length > 0 ? safeFollowing.length : (user.following || 0);

    await User.findByIdAndUpdate(user._id, {
      $set: {
        posts: postCount,
        reels: reelCount,
        verificationStatus,
        isVerified: verificationStatus === 'verified',
      },
    }, { new: true });

    res.status(200).json({
      success: true,
      user: {
        id: user._id,
        _id: user._id,
        username: user.username,
        fullName: user.fullName,
        email: user.email,
        profilePicture: normalizeImageUrl(user.profilePicture),
        bio: user.bio,
        gender: user.gender,
        dateOfBirth: user.dateOfBirth,
        followers: followersCount,
        following: followingCount,
        posts: postCount,
        reels: reelCount,
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
        createdAt: user.createdAt,
      },
    });
  } catch (error) {
    console.error('Profile fetch error:', error);
    res.status(500).json({ error: 'Error fetching profile' });
  }
};

export const updateProfile = async (req, res) => {
  try {
    const userId = req.user.id;
    const { username, fullName, bio, gender, dateOfBirth } = req.body;

    const protectedVerificationFields = [
      'verificationStatus',
      'verificationType',
      'isVerified',
      'verifiedAt',
      'verifiedBy',
      'verificationExpiresAt',
      'verificationRevokedAt',
    ];

    const attemptedProtectedField = protectedVerificationFields.find((field) => req.body && Object.prototype.hasOwnProperty.call(req.body, field));
    if (attemptedProtectedField) {
      return res.status(403).json({ error: `Verification field ${attemptedProtectedField} is protected and cannot be modified by users.` });
    }

    console.log('🔄 Updating profile for user:', userId);
    console.log('📝 Update data:', { username, fullName, bio, gender, dateOfBirth });

    // Check if username is being changed and if it's unique
    if (username) {
      const existingUser = await User.findOne({ username, _id: { $ne: userId } });
      if (existingUser) {
        return res.status(409).json({ error: 'Username already taken' });
      }
    }

    const normalizedFullName =
      fullName !== undefined && fullName !== null && String(fullName).trim() === ''
        ? 'Yaarox Member'
        : fullName;

    // Build update object only with provided fields
    const updateData = {};
    if (username !== undefined) updateData.username = username;
    if (fullName !== undefined) updateData.fullName = normalizedFullName;
    if (bio !== undefined) updateData.bio = bio;
    if (gender !== undefined) updateData.gender = gender;
    if (dateOfBirth !== undefined) updateData.dateOfBirth = dateOfBirth;

    const user = await User.findByIdAndUpdate(
      userId,
      updateData,
      { new: true, runValidators: true }
    );

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
    console.log('✅ Profile updated successfully');

    res.status(200).json({
      success: true,
      message: 'Profile updated successfully',
      user: {
        id: user._id,
        username: user.username,
        fullName: user.fullName,
        email: user.email,
        profilePicture: normalizeImageUrl(user.profilePicture),
        bio: user.bio,
        gender: user.gender,
        dateOfBirth: user.dateOfBirth,
        followers: user.followers,
        following: user.following,
        posts: user.posts,
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
        createdAt: user.createdAt,
      },
    });
  } catch (error) {
    console.error('❌ Profile update error:', error.message);
    res.status(500).json({ error: 'Error updating profile' });
  }
};

export const changePassword = async (req, res) => {
  try {
    const userId = req.user.id;
    const { currentPassword, newPassword } = req.body;

    if (!currentPassword || !newPassword) {
      return res.status(400).json({ error: 'Please provide current and new password' });
    }

    const user = await User.findById(userId).select('+password');
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const isMatch = await bcryptjs.compare(currentPassword, user.password);
    if (!isMatch) {
      return res.status(401).json({ error: 'Current password is incorrect' });
    }

    user.password = newPassword;
    await user.save();

    res.status(200).json({ success: true, message: 'Password changed successfully' });
  } catch (error) {
    console.error('Change password error:', error);
    res.status(500).json({ error: 'Error changing password' });
  }
};

export const forgotPassword = async (req, res) => {
  try {
    const { usernameOrEmail } = req.body;

    if (!usernameOrEmail) {
      return res.status(400).json({ error: 'Please provide your username or email' });
    }

    const user = await User.findOne({
      $or: [
        { email: usernameOrEmail },
        { username: usernameOrEmail },
      ],
    });

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const { resetToken, resetTokenHash } = createPasswordResetToken();
    user.passwordResetToken = resetTokenHash;
    user.passwordResetExpires = Date.now() + 15 * 60 * 1000; // 15 minutes
    await user.save();

    res.status(200).json({
      success: true,
      message: 'Password reset token generated. Use the token to reset your password.',
      resetToken,
    });
  } catch (error) {
    console.error('Forgot password error:', error);
    res.status(500).json({ error: 'Error processing forgot password request' });
  }
};

export const resetPassword = async (req, res) => {
  try {
    const { resetToken, newPassword } = req.body;

    if (!resetToken || !newPassword) {
      return res.status(400).json({ error: 'Please provide reset token and new password' });
    }

    const resetTokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');

    const user = await User.findOne({
      passwordResetToken: resetTokenHash,
      passwordResetExpires: { $gt: Date.now() },
    }).select('+password');

    if (!user) {
      return res.status(400).json({ error: 'Invalid or expired reset token' });
    }

    user.password = newPassword;
    user.passwordResetToken = undefined;
    user.passwordResetExpires = undefined;
    await user.save();

    res.status(200).json({ success: true, message: 'Password has been reset successfully' });
  } catch (error) {
    console.error('Reset password error:', error);
    res.status(500).json({ error: 'Error resetting password' });
  }
};

export const uploadProfilePicture = async (req, res) => {
  try {
    const userId = req.user.id;

    if (!req.file) {
      return res.status(400).json({ error: 'No file uploaded' });
    }

    const optimizedPath = await compressImageFile(req.file.path, {
      quality: 75,
      maxWidth: 1080,
    });

    const finalPath = optimizedPath || req.file.path;
    const fileUrl = buildLocalUploadUrl(finalPath);
    let optimizedSize = 0;

    try {
      const stats = await fs.promises.stat(finalPath);
      optimizedSize = stats.size;
    } catch (statError) {
      console.warn('Could not read uploaded file size:', statError.message);
    }

    const user = await User.findByIdAndUpdate(
      userId,
      {
        profilePicture: fileUrl,
        profilePictureSize: optimizedSize,
      },
      { new: true }
    );

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.status(200).json({
      success: true,
      message: 'Profile picture updated successfully',
      profilePicture: fileUrl,
      user: {
        id: user._id,
        username: user.username,
        fullName: user.fullName,
        email: user.email,
        profilePicture: normalizeImageUrl(user.profilePicture),
        bio: user.bio,
        followers: user.followers,
        following: user.following,
        posts: user.posts,
        isVerified: user.isVerified,
        createdAt: user.createdAt,
      },
    });
  } catch (error) {
    console.error('Picture upload error:', error);
    res.status(500).json({ error: 'Error uploading picture' });
  }
};

// ✅ GET USER BY ID (for viewing other user profiles)
export const getUserById = async (req, res) => {
  try {
    const { userId } = req.params;
    const currentUserId = req.user?.id;

    if (!mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(400).json({ error: 'Invalid user ID' });
    }

    const user = await User.findById(userId)
      .populate('followersList', 'username profilePicture')
      .populate('followingList', 'username profilePicture');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
    const safeFollowers = Array.isArray(user.followersList) ? user.followersList : [];
    const safeFollowing = Array.isArray(user.followingList) ? user.followingList : [];

    const isFollowing = currentUserId
      ? safeFollowers.some(f => (f?._id?.toString() || f?.toString() || '') === currentUserId)
      : false;

    const [postCount, reelCount] = await Promise.all([
      Post.countDocuments({ userId: user._id }),
      Reel.countDocuments({ userId: user._id }),
    ]);

    const followersCount = safeFollowers.length > 0 ? safeFollowers.length : (user.followers || 0);
    const followingCount = safeFollowing.length > 0 ? safeFollowing.length : (user.following || 0);

    await User.findByIdAndUpdate(user._id, {
      $set: {
        posts: postCount,
        reels: reelCount,
        verificationStatus,
        isVerified: verificationStatus === 'verified',
      },
    }, { new: true });

    res.status(200).json({
      success: true,
      user: {
        id: user._id,
        username: user.username,
        fullName: user.fullName,
        email: user.email,
        profilePicture: normalizeImageUrl(user.profilePicture),
        bio: user.bio,
        followers: followersCount,
        following: followingCount,
        posts: postCount,
        reels: reelCount,
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
        isFollowing: isFollowing,
        createdAt: user.createdAt,
      },
    });
  } catch (error) {
    console.error('❌ Get user error:', error);
    res.status(500).json({ error: 'Error fetching user' });
  }
};

// ✅ FOLLOW USER
export const followUser = async (req, res) => {
  try {
    const currentUserId = req.user.id;
    const { userId } = req.params;

    if (currentUserId === userId) {
      return res.status(400).json({ error: 'Cannot follow yourself' });
    }

    const user = await User.findById(userId);
    const currentUser = await User.findById(currentUserId);

    if (!user || !currentUser) {
      return res.status(404).json({ error: 'User not found' });
    }

    // Check if already following
    const alreadyFollowing = user.followersList.includes(currentUserId);
    if (alreadyFollowing) {
      return res.status(400).json({ error: 'Already following this user' });
    }

    // Add follower
    user.followersList.push(currentUserId);
    currentUser.followingList.push(userId);

    user.followers = user.followersList.length;
    currentUser.following = currentUser.followingList.length;

    await user.save();
    await currentUser.save();

    console.log(`✅ ${currentUser.username} followed ${user.username}`);

    res.status(200).json({
      success: true,
      message: 'User followed successfully',
      user: {
        id: user._id,
        username: user.username,
        followers: user.followersList.length,
        following: user.followingList.length,
      },
    });
  } catch (error) {
    console.error('❌ Follow error:', error.message);
    res.status(500).json({ error: 'Error following user' });
  }
};

// ✅ UNFOLLOW USER
export const unfollowUser = async (req, res) => {
  try {
    const currentUserId = req.user.id;
    const { userId } = req.params;

    const user = await User.findById(userId);
    const currentUser = await User.findById(currentUserId);

    if (!user || !currentUser) {
      return res.status(404).json({ error: 'User not found' });
    }

    // Check if following
    const isFollowing = user.followersList.includes(currentUserId);
    if (!isFollowing) {
      return res.status(400).json({ error: 'Not following this user' });
    }

    // Remove follower
    user.followersList = user.followersList.filter(
      id => id.toString() !== currentUserId.toString()
    );
    currentUser.followingList = currentUser.followingList.filter(
      id => id.toString() !== userId.toString()
    );

    user.followers = user.followersList.length;
    currentUser.following = currentUser.followingList.length;

    await user.save();
    await currentUser.save();

    console.log(`✅ ${currentUser.username} unfollowed ${user.username}`);

    res.status(200).json({
      success: true,
      message: 'User unfollowed successfully',
      user: {
        id: user._id,
        username: user.username,
        followers: user.followersList.length,
        following: user.followingList.length,
      },
    });
  } catch (error) {
    console.error('❌ Unfollow error:', error.message);
    res.status(500).json({ error: 'Error unfollowing user' });
  }
};

// ✅ GET FOLLOWERS
export const getFollowers = async (req, res) => {
  try {
    const { userId } = req.params;

    const user = await User.findById(userId)
      .populate('followersList', 'username profilePicture bio');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const followers = user.followersList.map(follower => ({
      id: follower._id,
      username: follower.username,
      profilePicture: normalizeImageUrl(follower.profilePicture),
      bio: follower.bio,
    }));

    res.status(200).json({
      success: true,
      followers,
    });
  } catch (error) {
    console.error('❌ Get followers error:', error.message);
    res.status(500).json({ error: 'Error fetching followers' });
  }
};

// ✅ GET FOLLOWING
export const getFollowing = async (req, res) => {
  try {
    const { userId } = req.params;

    const user = await User.findById(userId)
      .populate('followingList', 'username profilePicture bio');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const following = user.followingList.map(user => ({
      _id: user._id.toString(),
      id: user._id.toString(),
      userId: user._id.toString(),
      username: user.username,
      profilePicture: normalizeImageUrl(user.profilePicture),
      bio: user.bio,
    }));

    res.status(200).json({
      success: true,
      following,
    });
  } catch (error) {
    console.error('❌ Get following error:', error.message);
    res.status(500).json({ error: 'Error fetching following' });
  }
};

// ✅ SEARCH USERS
export const searchUsers = async (req, res) => {
  try {
    const { query } = req.query;

    if (!query || query.length < 2) {
      return res.status(400).json({ error: 'Query must be at least 2 characters' });
    }

    const users = await User.find({
      $or: [
        { username: { $regex: query, $options: 'i' } },
        { fullName: { $regex: query, $options: 'i' } },
      ],
    }).limit(20);

    const formattedUsers = users.map(user => {
      const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
      return {
        _id: user._id.toString(),
        id: user._id.toString(),
        userId: user._id.toString(),
        username: user.username,
        fullName: user.fullName,
        profilePicture: normalizeImageUrl(user.profilePicture),
        bio: user.bio,
        followers: user.followers,
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
      };
    });

    res.status(200).json({
      success: true,
      users: formattedUsers,
    });
  } catch (error) {
    console.error('❌ Search users error:', error.message);
    res.status(500).json({ error: 'Error searching users' });
  }
};

export const requestVerification = async (req, res) => {
  try {
    const userId = req.user.id;
    const { verificationType = '' } = req.body || {};
    const user = await User.findById(userId);

    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const currentStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
    if (!canSubmitVerificationRequest(currentStatus)) {
      return res.status(409).json({
        success: false,
        message: `Verification request already ${currentStatus === 'pending' ? 'pending' : 'in progress'}.`,
      });
    }

    const normalizedType = ['identity', 'creator', 'organization', 'official'].includes(String(verificationType).trim())
      ? String(verificationType).trim()
      : '';

    user.verificationStatus = 'pending';
    user.verificationType = normalizedType;
    user.verificationRequestedAt = new Date();
    user.isVerified = false;
    user.verifiedAt = null;
    user.verificationRevokedAt = null;
    user.verificationRejectedAt = null;
    user.verificationRejectedReason = '';
    user.verifiedBy = null;
    user.verificationExpiresAt = null;
    await user.save();

    return res.status(201).json({
      success: true,
      message: 'Verification request submitted successfully. Please wait for admin review.',
      data: {
        verificationStatus: user.verificationStatus,
        verificationType: user.verificationType,
        requestedAt: user.verificationRequestedAt,
      },
    });
  } catch (error) {
    console.error('Request verification error:', error);
    return res.status(500).json({ success: false, message: 'Failed to submit verification request' });
  }
};