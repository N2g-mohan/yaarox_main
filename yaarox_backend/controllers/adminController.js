import jwt from 'jsonwebtoken';
import bcrypt from 'bcryptjs';
import User from '../models/User.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import Report from '../models/Report.js';
import Message from '../models/Message.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import AuditLog from '../models/AuditLog.js';
import DailyAnalytics from '../models/DailyAnalytics.js';
import { buildUserContentCountUpdate } from '../utils/userContentCounts.js';
import { normalizeVerificationStatus, isVerifiedStatus } from '../utils/verificationStatus.js';
import { isSystemSuperAdmin } from '../middlewares/auth.js';
import { createNotification } from '../services/notificationService.js';

const getJwtSecret = () => {
  const jwtSecret = process.env.JWT_SECRET;
  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable is missing.');
  }
  return jwtSecret;
};

const generateToken = (userId, authVersion = 0) => {
  return jwt.sign({ id: userId, authVersion }, getJwtSecret(), {
    expiresIn: '30d',
  });
};

const createAudit = async (req, action, resource, resourceId, reason = '', details = {}) => {
  try {
    await AuditLog.create({
      adminId: req.user?._id || req.user?.id,
      adminUsername: req.user?.username || 'System',
      action,
      resource,
      resourceId,
      reason,
      details,
      ipAddress: req.ip || req.headers['x-forwarded-for'] || '',
    });
  } catch (err) {
    console.error('AuditLog creation failed:', err.message);
  }
};

// 🔑 1. ADMIN LOGIN
export const adminLogin = async (req, res) => {
  try {
    const { username, email, password } = req.body;
    const identifier = username || email;

    if (!identifier || !password) {
      return res.status(400).json({ success: false, message: 'Username/Email and password are required' });
    }

    const user = await User.findOne({
      $or: [{ username: identifier }, { email: identifier }],
    }).select('+password +authVersion');

    if (!user) {
      return res.status(401).json({ success: false, message: 'Invalid admin credentials' });
    }

    const isMatch = await bcrypt.compare(password, user.password);
    if (!isMatch) {
      return res.status(401).json({ success: false, message: 'Invalid admin credentials' });
    }

    const allowedRoles = ['moderator', 'admin'];
    if (!allowedRoles.includes(user.role)) {
      return res.status(403).json({ success: false, message: 'Access denied: User does not have Admin privileges' });
    }

    if (user.status !== 'active') {
      return res.status(403).json({ success: false, message: `Admin account is ${user.status}` });
    }

    const token = generateToken(user._id, user.authVersion || 0);

    req.user = user;
    await createAudit(req, 'ADMIN_LOGIN', 'Auth', user._id.toString(), 'Successful login');

    return res.status(200).json({
      success: true,
      message: 'Admin authentication successful',
      token,
      admin: {
        id: user._id,
        username: user.username,
        email: user.email,
        fullName: user.fullName,
        role: user.role,
        status: user.status,
        permissions: user.permissions,
        isVerified: user.isVerified,
        profilePicture: user.profilePicture,
      },
    });
  } catch (error) {
    console.error('Admin Login Error:', error.message);
    return res.status(500).json({ success: false, message: error.message || 'Server error during login' });
  }
};

// 👤 2. GET ADMIN PROFILE
export const getAdminProfile = async (req, res) => {
  return res.status(200).json({
    success: true,
    admin: req.user,
  });
};

// 📊 3. DASHBOARD STATS
export const getDashboardStats = async (req, res) => {
  try {
    const totalUsers = await User.countDocuments();
    const activeUsers = await User.countDocuments({ status: 'active' });
    const suspendedUsers = await User.countDocuments({ status: 'suspended' });
    const bannedUsers = await User.countDocuments({ status: 'banned' });

    const totalPosts = await Post.countDocuments({ isDeleted: { $ne: true } });
    const totalReels = await Reel.countDocuments();
    const pendingReports = await Report.countDocuments({ status: 'pending' });

    // Recent 7 days user growth
    const sevenDaysAgo = new Date();
    sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);

    const newUsersLast7Days = await User.countDocuments({ createdAt: { $gte: sevenDaysAgo } });
    const newPostsLast7Days = await Post.countDocuments({ createdAt: { $gte: sevenDaysAgo }, isDeleted: { $ne: true } });
    const newReelsLast7Days = await Reel.countDocuments({ createdAt: { $gte: sevenDaysAgo } });

    // Sum total views across posts & reels
    const postViewsAggregation = await Post.aggregate([
      { $match: { isDeleted: { $ne: true } } },
      { $group: { _id: null, totalViews: { $sum: '$views' }, totalLikes: { $sum: '$likes' } } },
    ]);

    const reelViewsAggregation = await Reel.aggregate([
      { $group: { _id: null, totalViews: { $sum: '$views' }, totalLikes: { $sum: '$likes' } } },
    ]);

    const totalPostViews = postViewsAggregation[0]?.totalViews || 0;
    const totalReelViews = reelViewsAggregation[0]?.totalViews || 0;
    const totalViews = totalPostViews + totalReelViews;

    // Daily analytics for chart (last 14 days)
    const fourteenDaysAgo = new Date();
    fourteenDaysAgo.setDate(fourteenDaysAgo.getDate() - 14);

    const dailyStats = await DailyAnalytics.find({
      createdAt: { $gte: fourteenDaysAgo },
    }).sort({ date: 1 });

    return res.status(200).json({
      success: true,
      stats: {
        totalUsers,
        activeUsers,
        suspendedUsers,
        bannedUsers,
        totalPosts,
        totalReels,
        pendingReports,
        totalViews,
        newUsersLast7Days,
        newPostsLast7Days,
        newReelsLast7Days,
        dailySeries: dailyStats,
      },
    });
  } catch (error) {
    console.error('Get Dashboard Stats Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch dashboard statistics' });
  }
};

// 👥 4. GET USERS (Paginated, Search, Filter)
export const getUsers = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '10', 10)));
    const skip = (page - 1) * limit;

    const {
      search,
      role,
      roleType,
      isStaff,
      status,
      accountStatus,
      isVerified,
      sortBy = 'createdAt',
      sortOrder = 'desc',
    } = req.query;

    const filter = {};

    if (search) {
      filter.$or = [
        { username: { $regex: search, $options: 'i' } },
        { email: { $regex: search, $options: 'i' } },
        { fullName: { $regex: search, $options: 'i' } },
      ];
    }

    const STAFF_ROLES = ['moderator', 'admin'];

    // Staff filter takes priority
    if (isStaff === 'true' || roleType === 'staff') {
      if (role && STAFF_ROLES.includes(role)) {
        filter.role = role;
      } else {
        filter.role = { $in: STAFF_ROLES };
      }
    } else if (roleType === 'user') {
      // Regular users: role is 'user' OR role field is missing/null (legacy accounts before RBAC)
      const userRoleCondition = { $or: [{ role: 'user' }, { role: { $exists: false } }, { role: null }] };
      if (filter.$or) {
        // Already have a search $or — combine with $and
        filter.$and = [{ $or: filter.$or }, userRoleCondition];
        delete filter.$or;
      } else {
        Object.assign(filter, userRoleCondition);
      }
    } else if (role) {
      filter.role = role;
    }
    if (status) filter.status = status;
    if (accountStatus === 'deactivated') {
      filter.accountStatus = 'deactivated';
    } else if (accountStatus === 'active') {
      filter.accountStatus = { $ne: 'deactivated' };
    }
    if (isVerified !== undefined && isVerified !== '') {
      filter.isVerified = isVerified === 'true';
    }

    const sortOptions = {};
    sortOptions[sortBy] = sortOrder === 'asc' ? 1 : -1;

    const canViewDeactivationReasons =
      req.user?.role === 'admin' || isSystemSuperAdmin(req.user);
    const userProjection = canViewDeactivationReasons
      ? '-password +deactivationReason +customDeactivationReason'
      : '-password';

    const [users, total] = await Promise.all([
      User.find(filter)
        .setOptions({ includeDeactivatedAccounts: true })
        .select(userProjection)
        .sort(sortOptions)
        .skip(skip)
        .limit(limit),
      User.countDocuments(filter).setOptions({ includeDeactivatedAccounts: true }),
    ]);

    return res.status(200).json({
      success: true,
      users,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Get Users Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch users' });
  }
};

// 👥 5. GET USER BY ID
export const getUserById = async (req, res) => {
  try {
    const { userId } = req.params;
    const canViewDeactivationReasons =
      req.user?.role === 'admin' || isSystemSuperAdmin(req.user);
    const user = await User.findById(userId)
      .setOptions({ includeDeactivatedAccounts: true })
      .select(
        canViewDeactivationReasons
          ? '-password +deactivationReason +customDeactivationReason'
          : '-password',
      );

    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const [userPosts, userReels, reportsReceived] = await Promise.all([
      Post.find({ userId, isDeleted: { $ne: true } }).sort({ createdAt: -1 }).limit(10),
      Reel.find({ userId }).sort({ createdAt: -1 }).limit(10),
      Report.countDocuments({ contentId: userId }),
    ]);

    return res.status(200).json({
      success: true,
      user,
      userPosts,
      userReels,
      reportsReceivedCount: reportsReceived,
    });
  } catch (error) {
    console.error('Get User By ID Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch user details' });
  }
};

// 🛡️ 6. UPDATE USER STATUS (Suspend / Ban / Activate)
export const updateUserStatus = async (req, res) => {
  try {
    const { userId } = req.params;
    const { status, reason = '' } = req.body;

    if (!['active', 'suspended', 'banned'].includes(status)) {
      return res.status(400).json({ success: false, message: 'Invalid status value' });
    }

    const user = await User.findById(userId)
      .setOptions({ includeDeactivatedAccounts: true });
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    // Backend-configured system super admin is verified outside the user document model.
    const previousStatus = user.status;
    user.status = status;
    await user.save();

    await createAudit(req, 'UPDATE_USER_STATUS', 'User', userId, reason, {
      previousStatus,
      newStatus: status,
      targetUsername: user.username,
    });

    return res.status(200).json({
      success: true,
      message: `User status updated to ${status}`,
      user: {
        id: user._id,
        username: user.username,
        status: user.status,
      },
    });
  } catch (error) {
    console.error('Update User Status Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to update user status' });
  }
};

// 👑 7. UPDATE USER ROLE (Super Admin only)
export const updateUserRole = async (req, res) => {
  try {
    const { userId } = req.params;
    const { role, permissions = [] } = req.body;

    if (!['user', 'moderator', 'admin'].includes(role)) {
      return res.status(400).json({ success: false, message: 'Invalid role value' });
    }

    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const previousRole = user.role;
    user.role = role;
    if (Array.isArray(permissions)) {
      user.permissions = permissions;
    }
    await user.save();

    await createAudit(req, 'UPDATE_USER_ROLE', 'User', userId, `Changed role to ${role}`, {
      previousRole,
      newRole: role,
      targetUsername: user.username,
    });

    return res.status(200).json({
      success: true,
      message: `User role updated to ${role}`,
      user: {
        id: user._id,
        username: user.username,
        role: user.role,
        permissions: user.permissions,
      },
    });
  } catch (error) {
    console.error('Update User Role Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to update user role' });
  }
};

// 👑 7.1 CREATE ADMIN/STAFF USER (system Super Admin only)
export const createAdminUser = async (req, res) => {
  try {
    const { username, email, password, role = 'admin', fullName = '', permissions = [] } = req.body;

    if (!username || !email || !password) {
      return res.status(400).json({ success: false, message: 'Username, email, and password are required' });
    }

    if (!['moderator', 'admin'].includes(role)) {
      return res.status(400).json({ success: false, message: 'Invalid admin role value' });
    }

    const existingUser = await User.findOne({
      $or: [{ username }, { email }],
    });

    if (existingUser) {
      return res.status(409).json({ success: false, message: 'User already exists with that username or email' });
    }

    const newAdmin = await User.create({
      username,
      email,
      password,
      role,
      fullName: fullName || `${role.replace('_', ' ').toUpperCase()} Account`,
      status: 'active',
      isVerified: true,
      permissions,
    });

    await createAudit(req, 'CREATE_ADMIN_USER', 'User', newAdmin._id.toString(), `Created new ${role} account`, {
      username: newAdmin.username,
      role: newAdmin.role,
    });

    return res.status(201).json({
      success: true,
      message: `${role} account created successfully`,
      admin: {
        id: newAdmin._id,
        username: newAdmin.username,
        email: newAdmin.email,
        role: newAdmin.role,
        status: newAdmin.status,
      },
    });
  } catch (error) {
    console.error('Create Admin User Error:', error);
    return res.status(500).json({ success: false, message: error.message || 'Failed to create admin user' });
  }
};

// 👤 7.2 CREATE REGULAR USER (Admin only)
export const createUser = async (req, res) => {
  try {
    const { username, email, password, fullName = '', gender = '', dateOfBirth = '' } = req.body;

    if (!username || !email || !password) {
      return res.status(400).json({ success: false, message: 'Username, email, and password are required' });
    }

    const existingUser = await User.findOne({ $or: [{ username }, { email }] });
    if (existingUser) {
      return res.status(409).json({ success: false, message: 'User with that username or email already exists' });
    }

    const newUser = await User.create({
      username,
      email,
      password,
      fullName: fullName || 'Yaarox Member',
      gender,
      dateOfBirth,
      role: 'user',
      status: 'active',
      isVerified: false,
    });

    await createAudit(req, 'CREATE_USER', 'User', newUser._id.toString(), 'Admin created new user account', {
      username: newUser.username,
    });

    return res.status(201).json({
      success: true,
      message: 'User account created successfully',
      user: {
        id: newUser._id,
        username: newUser.username,
        email: newUser.email,
        role: newUser.role,
        status: newUser.status,
      },
    });
  } catch (error) {
    console.error('Create User Error:', error);
    return res.status(500).json({ success: false, message: error.message || 'Failed to create user' });
  }
};

// Review and update verification status for user requests
export const toggleUserVerify = async (req, res) => {
  try {
    const { userId } = req.params;
    const { action, reason = '' } = req.body || {};
    const normalizedAction = String(action || '').trim().toLowerCase();
    const validActions = ['approve', 'reject', 'revoke'];

    if (!validActions.includes(normalizedAction)) {
      return res.status(400).json({ success: false, message: 'Action must be approve, reject, or revoke' });
    }

    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const wasVerified = user.verificationStatus === 'verified' || user.isVerified === true;
    const update = {
      verifiedBy: req.user?._id || req.user?.id || user._id,
      verificationRejectedReason: '',
      verificationRevokedAt: null,
      verificationRejectedAt: null,
      verifiedAt: null,
      verificationExpiresAt: null,
      verificationRequestedAt: user.verificationRequestedAt || new Date(),
    };

    if (normalizedAction === 'approve') {
      update.verificationStatus = 'verified';
      update.isVerified = true;
      update.verifiedAt = new Date();
      update.verificationRejectedReason = '';
      update.verificationRejectedAt = null;
      update.verificationRevokedAt = null;
      update.verificationExpiresAt = null;
    }

    if (normalizedAction === 'reject') {
      update.verificationStatus = 'rejected';
      update.isVerified = false;
      update.verificationRejectedAt = new Date();
      update.verificationRejectedReason = reason || 'Verification request was not approved.';
      update.verificationRevokedAt = null;
      update.verifiedAt = null;
      update.verificationExpiresAt = null;
    }

    if (normalizedAction === 'revoke') {
      update.verificationStatus = 'revoked';
      update.isVerified = false;
      update.verificationRevokedAt = new Date();
      update.verifiedAt = null;
      update.verificationExpiresAt = null;
      update.verificationRejectedAt = null;
      update.verificationRejectedReason = '';
    }

    Object.assign(user, update);
    await user.save();

    if (normalizedAction === 'approve' && !wasVerified) {
      await createNotification({
        userId: user._id,
        type: 'ACCOUNT_VERIFIED',
        message: 'Your YaaroX account is now verified.',
        idempotencyKey: `account-verified:${user._id}:${user.verifiedAt?.getTime?.() || Date.now()}`,
      });
    }

    await createAudit(req, `VERIFICATION_${normalizedAction.toUpperCase()}`, 'User', userId, `Verification ${normalizedAction} applied`, {
      targetUsername: user.username,
      verificationStatus: user.verificationStatus,
      isVerified: user.isVerified,
      reason,
    });

    return res.status(200).json({
      success: true,
      message: `User verification ${normalizedAction}d`,
      user: {
        id: user._id,
        username: user.username,
        isVerified: user.isVerified,
        verificationStatus: user.verificationStatus,
        verificationType: user.verificationType,
      },
    });
  } catch (error) {
    console.error('Toggle User Verify Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to update verification status' });
  }
};

// GET PENDING VERIFICATION REQUESTS
export const getVerificationRequests = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '20', 10)));
    const skip = (page - 1) * limit;
    const search = String(req.query.search || '').trim();
    const filter = { verificationStatus: 'pending' };

    if (search) {
      filter.$or = [
        { username: { $regex: search, $options: 'i' } },
        { email: { $regex: search, $options: 'i' } },
        { fullName: { $regex: search, $options: 'i' } },
      ];
    }

    const [requests, total] = await Promise.all([
      User.find(filter)
        .select('-password')
        .sort({ verificationRequestedAt: -1, createdAt: -1 })
        .skip(skip)
        .limit(limit),
      User.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      requests,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.max(1, Math.ceil(total / limit)),
      },
    });
  } catch (error) {
    console.error('Get Verification Requests Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch verification requests' });
  }
};

// 📝 8. GET POSTS (Admin view with pagination & search)
export const getPosts = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '10', 10)));
    const skip = (page - 1) * limit;

    const { search, userId, category, isDeleted } = req.query;

    const filter = {};
    if (search) {
      filter.$or = [
        { caption: { $regex: search, $options: 'i' } },
        { category: { $regex: search, $options: 'i' } },
        { hashtags: { $in: [search.toLowerCase()] } },
      ];
    }
    if (userId) filter.userId = userId;
    if (category) filter.category = category;
    if (isDeleted !== undefined && isDeleted !== '') {
      filter.isDeleted = isDeleted === 'true';
    }

    const [posts, total] = await Promise.all([
      Post.find(filter)
        .populate('userId', 'username email profilePicture fullName')
        .populate('likedBy', 'username email profilePicture fullName')
        .populate('comments.userId', 'username email profilePicture fullName')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit),
      Post.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      posts,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Get Posts Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch posts' });
  }
};

// 🗑️ 9. DELETE POST (Admin Moderation)
export const deletePost = async (req, res) => {
  try {
    const { postId } = req.params;
    const { reason = 'Violates community guidelines', hardDelete = false } = req.body;

    const post = await Post.findById(postId);
    if (!post) {
      return res.status(404).json({ success: false, message: 'Post not found' });
    }

    if (hardDelete) {
      await Post.findByIdAndDelete(postId);
    } else {
      post.isDeleted = true;
      await post.save();
    }

    // Decrement user post count
    if (post.userId) {
      await User.findByIdAndUpdate(post.userId, buildUserContentCountUpdate({ postsDelta: -1, reelsDelta: 0 }));
    }

    await createAudit(req, hardDelete ? 'HARD_DELETE_POST' : 'SOFT_DELETE_POST', 'Post', postId, reason, {
      authorId: post.userId,
      caption: post.caption?.substring(0, 50),
    });

    return res.status(200).json({
      success: true,
      message: hardDelete ? 'Post permanently deleted' : 'Post soft-deleted successfully',
    });
  } catch (error) {
    console.error('Delete Post Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to delete post' });
  }
};

// 🎬 10. GET REELS (Admin view with pagination & search)
export const getReels = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '10', 10)));
    const skip = (page - 1) * limit;

    const { search, userId, category, status } = req.query;

    const filter = {};
    if (search) {
      filter.$or = [
        { caption: { $regex: search, $options: 'i' } },
        { category: { $regex: search, $options: 'i' } },
      ];
    }
    if (userId) filter.userId = userId;
    if (category) filter.category = category;
    if (status) filter.status = status;

    const [reels, total] = await Promise.all([
      Reel.find(filter)
        .populate('userId', 'username email profilePicture fullName')
        .populate('likedBy', 'username email profilePicture fullName')
        .populate('comments.userId', 'username email profilePicture fullName')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit),
      Reel.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      reels,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Get Reels Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch reels' });
  }
};

// 🗑️ 11. DELETE REEL (Admin Moderation)
export const deleteReel = async (req, res) => {
  try {
    const { reelId } = req.params;
    const { reason = 'Violates community guidelines' } = req.body;

    const reel = await Reel.findById(reelId);
    if (!reel) {
      return res.status(404).json({ success: false, message: 'Reel not found' });
    }

    await Reel.findByIdAndDelete(reelId);

    if (reel.userId) {
      await User.findByIdAndUpdate(reel.userId, buildUserContentCountUpdate({ postsDelta: 0, reelsDelta: -1 }));
    }

    await createAudit(req, 'DELETE_REEL', 'Reel', reelId, reason, {
      authorId: reel.userId,
      caption: reel.caption?.substring(0, 50),
    });

    return res.status(200).json({
      success: true,
      message: 'Reel deleted successfully',
    });
  } catch (error) {
    console.error('Delete Reel Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to delete reel' });
  }
};

// 🚩 12. GET REPORTS (Moderation Queue)
export const getReports = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '10', 10)));
    const skip = (page - 1) * limit;

    const { status = 'pending', contentType } = req.query;

    const filter = {};
    if (status) filter.status = status;
    if (contentType) filter.contentType = contentType;

    const [reports, total] = await Promise.all([
      Report.find(filter)
        .populate('reporterUserId', 'username email profilePicture')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit),
      Report.countDocuments(filter),
    ]);

    // Attach target content object for each report
    const populatedReports = await Promise.all(
      reports.map(async (rep) => {
        const repObj = rep.toObject();
        if (repObj.contentType === 'post') {
          repObj.targetContent = await Post.findById(repObj.contentId).populate('userId', 'username profilePicture');
        } else if (repObj.contentType === 'reel') {
          repObj.targetContent = await Reel.findById(repObj.contentId).populate('userId', 'username profilePicture');
        } else if (repObj.contentType === 'group') {
          repObj.targetContent = await Message.findOne({
            _id: repObj.contentId,
            isGroup: true,
          }).select('groupName groupImage groupMembers');
        }
        return repObj;
      })
    );

    return res.status(200).json({
      success: true,
      reports: populatedReports,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Get Reports Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch moderation reports' });
  }
};

// 🚩 13. UPDATE REPORT STATUS
export const updateReportStatus = async (req, res) => {
  try {
    const { reportId } = req.params;
    const { status, actionNotes = '' } = req.body;

    if (!['pending', 'reviewed', 'dismissed'].includes(status)) {
      return res.status(400).json({ success: false, message: 'Invalid status value' });
    }

    const report = await Report.findById(reportId);
    if (!report) {
      return res.status(404).json({ success: false, message: 'Report not found' });
    }

    report.status = status;
    if (report.details) {
      report.details = actionNotes ? `${report.details} | Admin Note: ${actionNotes}` : report.details;
    }
    await report.save();

    await createAudit(req, 'RESOLVE_REPORT', 'Report', reportId, actionNotes || `Status updated to ${status}`, {
      status,
      contentType: report.contentType,
      contentId: report.contentId,
    });

    return res.status(200).json({
      success: true,
      message: `Report status updated to ${status}`,
      report,
    });
  } catch (error) {
    console.error('Update Report Status Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to update report status' });
  }
};

// 🎮 14. CHALLENGE TEMPLATES MANAGEMENT
export const getChallenges = async (req, res) => {
  try {
    const challenges = await ChallengeTemplate.find().sort({ order: 1, createdAt: -1 });
    return res.status(200).json({ success: true, challenges });
  } catch (error) {
    console.error('Get Challenges Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch challenge templates' });
  }
};

export const createChallenge = async (req, res) => {
  try {
    const payload = req.body;
    const challenge = await ChallengeTemplate.create(payload);

    await createAudit(req, 'CREATE_CHALLENGE', 'ChallengeTemplate', challenge._id.toString(), 'Created new challenge', {
      title: challenge.title,
      category: challenge.category,
    });

    return res.status(201).json({ success: true, message: 'Challenge created successfully', challenge });
  } catch (error) {
    console.error('Create Challenge Error:', error);
    return res.status(500).json({ success: false, message: error.message || 'Failed to create challenge' });
  }
};

export const updateChallenge = async (req, res) => {
  try {
    const { id } = req.params;
    const challenge = await ChallengeTemplate.findByIdAndUpdate(id, req.body, { new: true });

    if (!challenge) {
      return res.status(404).json({ success: false, message: 'Challenge template not found' });
    }

    await createAudit(req, 'UPDATE_CHALLENGE', 'ChallengeTemplate', id, 'Updated challenge details', {
      title: challenge.title,
    });

    return res.status(200).json({ success: true, message: 'Challenge updated successfully', challenge });
  } catch (error) {
    console.error('Update Challenge Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to update challenge' });
  }
};

export const deleteChallenge = async (req, res) => {
  try {
    const { id } = req.params;
    const challenge = await ChallengeTemplate.findByIdAndDelete(id);

    if (!challenge) {
      return res.status(404).json({ success: false, message: 'Challenge template not found' });
    }

    await createAudit(req, 'DELETE_CHALLENGE', 'ChallengeTemplate', id, 'Deleted challenge template', {
      title: challenge.title,
    });

    return res.status(200).json({ success: true, message: 'Challenge deleted successfully' });
  } catch (error) {
    console.error('Delete Challenge Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to delete challenge' });
  }
};

// 📋 15. GET AUDIT LOGS
export const getAuditLogs = async (req, res) => {
  try {
    const page = Math.max(1, parseInt(req.query.page || '1', 10));
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '15', 10)));
    const skip = (page - 1) * limit;

    const { action, search } = req.query;

    const filter = {};
    if (action) filter.action = action;
    if (search) {
      filter.$or = [
        { adminUsername: { $regex: search, $options: 'i' } },
        { action: { $regex: search, $options: 'i' } },
        { resource: { $regex: search, $options: 'i' } },
        { reason: { $regex: search, $options: 'i' } },
      ];
    }

    const [logs, total] = await Promise.all([
      AuditLog.find(filter)
        .populate('adminId', 'username email role profilePicture')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit),
      AuditLog.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      logs,
      pagination: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Get Audit Logs Error:', error);
    return res.status(500).json({ success: false, message: 'Failed to fetch audit logs' });
  }
};
