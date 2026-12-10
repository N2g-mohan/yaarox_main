import mongoose from 'mongoose';
import crypto from 'crypto';
import User from '../models/User.js';
import { normalizeInterests } from '../utils/interestCategories.js';
import jwt from 'jsonwebtoken';
import bcryptjs from 'bcryptjs';
import { mediaStorage } from '../services/mediaStorage.js';
import { saveUser as saveMemoryUser } from '../utils/memoryDB.js';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import {
  normalizeVerificationStatus,
  isVerifiedStatus,
  canSubmitVerificationRequest,
  normalizeVerificationCancellationReason,
} from '../utils/verificationStatus.js';
import { validatePassword } from '../utils/passwordValidation.js';
import { verifyGoogleIdToken } from '../utils/googleAuth.js';
import {
  clearFollowRequestNotification,
  createNotification,
} from '../services/notificationService.js';
import { setUserPresence, publishUserConversationUpdates } from '../services/userPresence.js';
import {
  getProfileCategoryAccess,
  PROFILE_ACCESS_CATEGORIES,
} from '../utils/profileAccess.js';

// ✅ Helper function to normalize image URLs
const normalizeImageUrl = (url) => {
  if (!url) return null;
  // Convert old localhost URLs to relative paths
  if (url && url.includes('localhost:5000')) {
    return url.replace('http://localhost:5000', '');
  }
  return url;
};

const createPasswordResetToken = () => {
  const resetToken = crypto.randomBytes(20).toString('hex');
  const resetTokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');
  return { resetToken, resetTokenHash };
};

const generateToken = (userId, authVersion = 0) => {
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable is missing. Set it before starting the server.');
  }

  return jwt.sign({ id: userId, authVersion }, jwtSecret, {
    expiresIn: '30d',
  });
};

export const signup = async (req, res) => {
  try {
    const { username, email, password } = req.body;

    if (!username || !email || !password) {
      return res.status(400).json({ error: 'Please provide all required fields' });
    }

    const passwordValidation = validatePassword(password);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ error: passwordValidation.error });
    }

    const emailRegex = /^\w+([.-]?\w+)*@\w+([.-]?\w+)*(\.\w{2,3})+$/;
    if (!emailRegex.test(email)) {
      return res.status(400).json({ error: 'Please provide a valid email' });
    }

    const existingUserByEmail = await User.findOne({ email })
      .setOptions({ includeDeactivatedAccounts: true });
    const existingUserByUsername = await User.findOne({ username })
      .setOptions({ includeDeactivatedAccounts: true });
    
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
    
    if (!loginIdentifier || !password) {
      return res.status(400).json({ error: 'Please provide username/email and password' });
    }

    // Find user by username OR email
    const user = await User.findOne({
      $or: [
        { username: loginIdentifier },
        { email: loginIdentifier }
      ]
    })
      .setOptions({ includeDeactivatedAccounts: true })
      .select('+password +authVersion');

    if (!user) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    if (!user.password) {
      return res.status(400).json({
        success: false,
        isGoogleOnly: true,
        error: 'This account uses Google Sign-In. Continue with Google, or set a password using Forgot Password.',
      });
    }

    const isPasswordMatch = await bcryptjs.compare(password, user.password);
    
    if (!isPasswordMatch) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const token = generateToken(user._id, user.authVersion || 0);

    res.status(200).json({
      success: true,
      message: 'Login successful',
      token,
      user: {
        id: user._id,
        username: user.username,
        email: user.email,
        accountStatus: user.accountStatus || 'active',
        nextDeactivationAllowedAt: user.nextDeactivationAllowedAt || null,
      },
    });
  } catch (error) {
    console.error('❌ Login error:', error.message);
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
        roxBalance: user.roxBalance || 0,
        xp: user.xp || 0,
        level: user.level || 0,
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
    const [activeFollowersCount, activeFollowingCount] = await Promise.all([
      safeFollowers.length > 0
        ? User.countDocuments({ _id: { $in: safeFollowers } })
        : Promise.resolve(user.followers || 0),
      safeFollowing.length > 0
        ? User.countDocuments({ _id: { $in: safeFollowing } })
        : Promise.resolve(user.following || 0),
    ]);
    const followersCount = activeFollowersCount;
    const followingCount = activeFollowingCount;

    await User.findByIdAndUpdate(user._id, {
      $set: {
        posts: postCount,
        reels: reelCount,
        interests: user.interests || [],
        interestsSetupCompleted: user.interestsSetupCompleted === true,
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
        isPrivate: user.isPrivate === true,
        pendingFollowRequests: user.followRequests?.length ?? 0,
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
        roxBalance: user.roxBalance || 0,
        xp: user.xp || 0,
        level: user.level || 0,
        interests: user.interests || [],
        interestsSetupCompleted: user.interestsSetupCompleted === true,
        createdAt: user.createdAt,
      },
    });
  } catch (error) {
    console.error('Profile fetch error:', error);
    res.status(500).json({ error: 'Error fetching profile' });
  }
};

export const updateProfileVisibility = async (req, res) => {
  try {
    if (typeof req.body?.isPrivate !== 'boolean') {
      return res.status(400).json({ error: 'isPrivate must be a boolean' });
    }

    const user = await User.findByIdAndUpdate(
      req.user.id,
      { $set: { isPrivate: req.body.isPrivate } },
      { new: true, runValidators: true },
    ).select('isPrivate');

    if (!user) return res.status(404).json({ error: 'User not found' });

    return res.status(200).json({
      success: true,
      isPrivate: user.isPrivate === true,
    });
  } catch (error) {
    console.error('Profile visibility update error:', error.message);
    return res.status(500).json({ error: 'Unable to update profile visibility' });
  }
};

export const updateInterests = async (req, res) => {
  try {
    const interests = normalizeInterests(req.body?.interests);
    const user = await User.findByIdAndUpdate(
      req.user.id,
      { $set: { interests, interestsSetupCompleted: true } },
      { new: true },
    ).select('interests interestsSetupCompleted');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    return res.status(200).json({
      success: true,
      interests: user.interests,
      interestsSetupCompleted: user.interestsSetupCompleted,
    });
  } catch (error) {
    console.error('Interest preference update error:', error.message);
    return res.status(500).json({ error: 'Error updating interests' });
  }
};

export const updateChatSecurity = async (req, res) => {
  try {
    const userId = req.user.id;
    const body = req.body || {};
    const update = {};
    const currentUser = await User.findById(userId)
      .select('chatSeenStatus showActiveStatus')
      .lean();
    if (!currentUser) {
      return res.status(404).json({ error: 'User not found' });
    }

    if (typeof body.chatScreenshotProtection === 'boolean') {
      update.chatScreenshotProtection = body.chatScreenshotProtection;
    }

    if (typeof body.chatSeenStatus === 'boolean') {
      update.chatSeenStatus = body.chatSeenStatus;
    }

    if (typeof body.showActiveStatus === 'boolean') {
      update.showActiveStatus = body.showActiveStatus;
    }

    if (typeof body.chatAutoDelete === 'boolean') {
      update.chatAutoDelete = body.chatAutoDelete;
    }

    if (body.chatAutoDeleteMinutes === null) {
      update.chatAutoDeleteMinutes = null;
    } else if (Number.isInteger(body.chatAutoDeleteMinutes) &&
        body.chatAutoDeleteMinutes >= 1 &&
        body.chatAutoDeleteMinutes <= 10080) {
      update.chatAutoDeleteMinutes = body.chatAutoDeleteMinutes;
    }

    if (Object.keys(update).length === 0) {
      return res.status(400).json({ error: 'No chat security field provided' });
    }

    const user = await User.findByIdAndUpdate(
      userId,
      { $set: update },
      { new: true },
    ).select('chatScreenshotProtection chatSeenStatus showActiveStatus chatAutoDelete chatAutoDeleteMinutes');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    if (
      (typeof body.chatSeenStatus === 'boolean' &&
        currentUser.chatSeenStatus !== user.chatSeenStatus) ||
      (typeof body.showActiveStatus === 'boolean' &&
        currentUser.showActiveStatus !== user.showActiveStatus)
    ) {
      await publishUserConversationUpdates(userId);
    }

    return res.status(200).json({
      success: true,
      message: 'Chat security settings updated successfully',
      chatSecurity: {
        chatScreenshotProtection: user.chatScreenshotProtection ?? false,
        chatSeenStatus: user.chatSeenStatus ?? true,
        showActiveStatus: user.showActiveStatus ?? true,
        chatAutoDelete: user.chatAutoDelete ?? false,
        chatAutoDeleteMinutes: user.chatAutoDeleteMinutes ?? null,
      },
    });
  } catch (error) {
    console.error('Chat security update error:', error.message);
    return res.status(500).json({ error: 'Error updating chat security settings' });
  }
};

export const getChatSecuritySettings = async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select('chatScreenshotProtection chatSeenStatus showActiveStatus chatAutoDelete chatAutoDeleteMinutes')
      .lean();
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    return res.status(200).json({
      success: true,
      chatSecurity: {
        chatScreenshotProtection: user.chatScreenshotProtection ?? false,
        chatSeenStatus: user.chatSeenStatus ?? true,
        showActiveStatus: user.showActiveStatus ?? true,
        chatAutoDelete: user.chatAutoDelete ?? false,
        chatAutoDeleteMinutes: user.chatAutoDeleteMinutes ?? null,
      },
    });
  } catch (error) {
    console.error('Chat security settings fetch error:', error.message);
    return res.status(500).json({ error: 'Unable to load chat settings' });
  }
};

export const updateUserPresence = async (req, res) => {
  try {
    if (typeof req.body?.isActive !== 'boolean') {
      return res.status(400).json({ error: 'isActive must be a boolean' });
    }
    await setUserPresence(req.user.id, req.body.isActive);
    return res.status(200).json({ success: true });
  } catch (error) {
    console.error('User presence update error:', error.message);
    return res.status(500).json({ error: 'Unable to update user presence' });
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
      'verificationCancellationHistory',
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

    const passwordValidation = validatePassword(newPassword);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ error: passwordValidation.error });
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
    await createNotification({
      userId: user._id,
      type: 'SECURITY_ALERT',
      title: 'Password changed',
      message: 'Your YaaroX password was changed.',
      idempotencyKey: `security-password-change:${user._id}:${user.updatedAt.getTime()}`,
    });

    res.status(200).json({ success: true, message: 'Password changed successfully' });
  } catch (error) {
    console.error('Change password error:', error.message);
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
    }).setOptions({ includeDeactivatedAccounts: true });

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
    console.error('Forgot password error:', error.message);
    res.status(500).json({ error: 'Error processing forgot password request' });
  }
};

export const resetPassword = async (req, res) => {
  try {
    const { resetToken, newPassword } = req.body;

    if (!resetToken || !newPassword) {
      return res.status(400).json({ error: 'Please provide reset token and new password' });
    }

    const passwordValidation = validatePassword(newPassword);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ error: passwordValidation.error });
    }

    const resetTokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');

    const user = await User.findOne({
      passwordResetToken: resetTokenHash,
      passwordResetExpires: { $gt: Date.now() },
    })
      .setOptions({ includeDeactivatedAccounts: true })
      .select('+password');

    if (!user) {
      return res.status(400).json({ error: 'Invalid or expired reset token' });
    }

    user.password = newPassword;
    user.providers = user.providers || {};
    user.providers.local = true;
    user.passwordResetToken = undefined;
    user.passwordResetExpires = undefined;
    await user.save();
    await createNotification({
      userId: user._id,
      type: 'SECURITY_ALERT',
      title: 'Password reset',
      message: 'Your YaaroX password was reset.',
      idempotencyKey: `security-password-reset:${user._id}:${user.updatedAt.getTime()}`,
    });

    res.status(200).json({ success: true, message: 'Password has been reset successfully' });
  } catch (error) {
    console.error('Reset password error:', error.message);
    res.status(500).json({ error: 'Error resetting password' });
  }
};

const generateUniqueUsername = async (baseName) => {
  let cleaned = (baseName || 'user')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9_]/g, '_')
    .replace(/_+/g, '_')
    .replace(/^_+|_+$/g, '');

  if (cleaned.length < 3) {
    cleaned = `user_${cleaned}`;
  }
  if (cleaned.length > 25) {
    cleaned = cleaned.substring(0, 25);
  }

  let candidate = cleaned;
  let counter = 1;

  while (await User.findOne({ username: candidate })
    .setOptions({ includeDeactivatedAccounts: true })) {
    candidate = `${cleaned}_${counter}`;
    counter++;
  }

  return candidate;
};

export const googleAuth = async (req, res) => {
  try {
    const { idToken, username: requestedUsername } = req.body;

    if (!idToken) {
      return res.status(400).json({ error: 'Please provide Google ID token' });
    }

    let payload;
    try {
      payload = await verifyGoogleIdToken(idToken);
    } catch (err) {
      return res.status(401).json({ error: err.message || 'Invalid Google credential token' });
    }

    const { sub: googleId, email, email_verified, name, picture } = payload;

    if (!email_verified) {
      return res.status(401).json({ error: 'Google email is not verified' });
    }

    // 1️⃣ Check if Google ID is ALREADY linked to an existing account
    let user = await User.findOne({ googleId })
      .setOptions({ includeDeactivatedAccounts: true })
      .select('+authVersion');
    if (user) {
      const token = generateToken(user._id, user.authVersion || 0);
      return res.status(200).json({
        success: true,
        message: 'Google login successful',
        token,
        user: {
          id: user._id,
          username: user.username,
          email: user.email,
          bio: user.bio,
          profilePicture: user.profilePicture,
          isVerified: user.isVerified,
          providers: user.providers,
          accountStatus: user.accountStatus || 'active',
          nextDeactivationAllowedAt: user.nextDeactivationAllowedAt || null,
        },
      });
    }

    // 2️⃣ Check if an existing account has the SAME verified email
    const existingUserByEmail = await User.findOne({ email })
      .setOptions({ includeDeactivatedAccounts: true });
    if (existingUserByEmail) {
      return res.status(200).json({
        success: false,
        requiresLinking: true,
        email,
        message: 'An account already exists with this email. Would you like to link your Google account for faster login?',
      });
    }

    // 3️⃣ Create new Google-based YaaroX account
    let finalUsername;
    if (requestedUsername && typeof requestedUsername === 'string' && requestedUsername.trim().length >= 3) {
      const exists = await User.findOne({ username: requestedUsername.trim() })
        .setOptions({ includeDeactivatedAccounts: true });
      if (!exists) {
        finalUsername = requestedUsername.trim();
      }
    }

    if (!finalUsername) {
      finalUsername = await generateUniqueUsername(name || email.split('@')[0]);
    }

    const newUser = await User.create({
      username: finalUsername,
      email,
      googleId,
      password: null,
      providers: {
        local: false,
        google: true,
        zoho: false,
      },
      isEmailVerified: true,
      bio: 'New user',
      followers: 0,
      following: 0,
      posts: 0,
      profilePicture: picture || null,
    });

    try {
      saveMemoryUser({
        id: newUser._id?.toString ? newUser._id.toString() : newUser._id,
        username: newUser.username,
        profilePicture: newUser.profilePicture,
      });
    } catch (_) {}

    const token = generateToken(newUser._id);

    return res.status(201).json({
      success: true,
      isNewUser: true,
      offerPasswordSetup: true,
      message: 'Google account created successfully',
      token,
      user: {
        id: newUser._id,
        username: newUser.username,
        email: newUser.email,
        bio: newUser.bio,
        profilePicture: newUser.profilePicture,
        isVerified: newUser.isVerified,
        providers: newUser.providers,
        accountStatus: newUser.accountStatus || 'active',
      },
    });
  } catch (error) {
    console.error('❌ Google Auth error:', error.message);
    return res.status(500).json({ error: error.message || 'Server error during Google authentication' });
  }
};

export const linkGoogleAccount = async (req, res) => {
  try {
    const { idToken } = req.body;

    if (!idToken) {
      return res.status(400).json({ error: 'Please provide Google ID token' });
    }

    let payload;
    try {
      payload = await verifyGoogleIdToken(idToken);
    } catch (err) {
      return res.status(401).json({ error: err.message || 'Invalid Google credential token' });
    }

    const { sub: googleId, email, email_verified } = payload;

    if (!email_verified) {
      return res.status(401).json({ error: 'Google email is not verified' });
    }

    const user = await User.findOne({ email })
      .setOptions({ includeDeactivatedAccounts: true })
      .select('+authVersion');
    if (!user) {
      return res.status(404).json({ error: 'No account found with this email' });
    }

    // Link Google identity without modifying existing password
    user.googleId = googleId;
    user.providers = user.providers || {};
    user.providers.google = true;
    user.isEmailVerified = true;
    await user.save();

    const token = generateToken(user._id, user.authVersion || 0);

    return res.status(200).json({
      success: true,
      message: 'Google account linked successfully',
      token,
      user: {
        id: user._id,
        username: user.username,
        email: user.email,
        bio: user.bio,
        profilePicture: user.profilePicture,
        isVerified: user.isVerified,
        providers: user.providers,
      },
    });
  } catch (error) {
    console.error('❌ Link Google Account error:', error.message);
    return res.status(500).json({ error: 'Error linking Google account' });
  }
};

export const setupPassword = async (req, res) => {
  try {
    const userId = req.user.id;
    const { password } = req.body;

    if (!password) {
      return res.status(400).json({ error: 'Please provide a password' });
    }

    const passwordValidation = validatePassword(password);
    if (!passwordValidation.isValid) {
      return res.status(400).json({ error: passwordValidation.error });
    }

    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    user.password = password;
    user.providers = user.providers || {};
    user.providers.local = true;
    await user.save();

    return res.status(200).json({
      success: true,
      message: 'Password created successfully',
      user: {
        id: user._id,
        username: user.username,
        email: user.email,
        providers: user.providers,
      },
    });
  } catch (error) {
    console.error('❌ Setup Password error:', error.message);
    return res.status(500).json({ error: 'Error setting up password' });
  }
};

export const uploadProfilePicture = async (req, res) => {
  try {
    const userId = req.user.id;

    if (!req.file) {
      return res.status(400).json({ error: 'No file uploaded' });
    }

    const storedMedia = await mediaStorage.upload(null, {
      storageKey: `profiles/${userId}/avatar-${Date.now()}`,
      resourceType: 'image',
      folder: 'yaarox/profiles',
      file: req.file,
    });
    const fileUrl = storedMedia.url;

    const user = await User.findByIdAndUpdate(
      userId,
      {
        profilePicture: fileUrl,
        profilePictureSize: storedMedia.size || req.file.size || 0,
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

    if (['super_admin', 'admin', 'moderator'].includes(String(user.role || 'user').toLowerCase())) {
      return res.status(404).json({ error: 'Profile is not available' });
    }
    const isHiddenFromOwner = (user.hiddenUserIds ?? []).some(
      (id) => id.toString() === currentUserId,
    );
    if (isHiddenFromOwner) {
      return res.status(404).json({ error: 'Profile is not available' });
    }

    const verificationStatus = normalizeVerificationStatus(user.verificationStatus || (user.isVerified ? 'verified' : 'none'));
    const safeFollowers = Array.isArray(user.followersList) ? user.followersList : [];
    const safeFollowing = Array.isArray(user.followingList) ? user.followingList : [];
    const profileAccess = getProfileCategoryAccess(user, currentUserId);

    const isFollowing = currentUserId
      ? safeFollowers.some(f => (f?._id?.toString() || f?.toString() || '') === currentUserId)
      : false;
    const hasPendingFollowRequest = currentUserId
      ? (user.followRequests ?? []).some((id) => id.toString() === currentUserId)
      : false;
    const currentUser = currentUserId
      ? await User.findById(currentUserId)
      : null;
    const hasIncomingFollowRequest = currentUserId
      ? (currentUser?.followRequests ?? []).some((id) => id.toString() === userId)
      : false;

    const [postCount, reelCount] = await Promise.all([
      profileAccess.canViewPosts
        ? Post.countDocuments({ userId: user._id })
        : Promise.resolve(0),
      profileAccess.canViewReels
        ? Reel.countDocuments({ userId: user._id })
        : Promise.resolve(0),
    ]);

    const followersCount = profileAccess.canViewFollowers
      ? safeFollowers.length > 0 ? safeFollowers.length : (user.followers || 0)
      : 0;
    const followingCount = profileAccess.canViewFollowing
      ? safeFollowing.length > 0 ? safeFollowing.length : (user.following || 0)
      : 0;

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
        isFollowing,
        isPrivate: user.isPrivate === true,
        hasPendingFollowRequest,
        hasIncomingFollowRequest,
        ...profileAccess,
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
    const alreadyFollowing = user.followersList.some(
      (id) => id.toString() === currentUserId.toString(),
    );
    if (alreadyFollowing) {
      return res.status(400).json({ error: 'Already following this user' });
    }

    if (user.isPrivate === true) {
      const requestAlreadySent = (user.followRequests ?? []).some(
        (id) => id.toString() === currentUserId.toString(),
      );
      if (!requestAlreadySent) {
        user.followRequests.push(currentUserId);
        await user.save();
        await createNotification({
          userId: user._id,
          fromUserId: currentUser._id,
          type: 'FOLLOW_REQUEST',
          message: 'Someone requested to follow you.',
          idempotencyKey: `follow-request:${user._id}:${currentUser._id}`,
        });
      }
      return res.status(200).json({
        success: true,
        message: 'Follow request sent',
        followRequestPending: true,
      });
    }

    user.followRequests = (user.followRequests ?? []).filter(
      (id) => id.toString() !== currentUserId.toString(),
    );

    // Add follower
    user.followersList.push(currentUserId);
    currentUser.followingList.push(userId);

    user.followers = user.followersList.length;
    currentUser.following = currentUser.followingList.length;

    await user.save();
    await currentUser.save();
    await createNotification({
      userId: user._id,
      fromUserId: currentUser._id,
      type: 'FOLLOW',
      message: 'Someone started following you.',
      idempotencyKey: `follow:${user._id}:${currentUser._id}:${Date.now()}`,
    });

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
    const isFollowing = user.followersList.some(
      (id) => id.toString() === currentUserId.toString(),
    );
    if (!isFollowing) {
      const pendingRequest = (user.followRequests ?? []).some(
        (id) => id.toString() === currentUserId.toString(),
      );
      if (pendingRequest) {
        user.followRequests = user.followRequests.filter(
          (id) => id.toString() !== currentUserId.toString(),
        );
        await user.save();
        await clearFollowRequestNotification(user._id, currentUserId);
        return res.status(200).json({
          success: true,
          message: 'Follow request cancelled',
          followRequestPending: false,
        });
      }
    }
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
    user.followerPermissions = (user.followerPermissions ?? []).filter(
      (entry) => entry.userId.toString() !== currentUserId.toString(),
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

export const removeFollowConnection = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const { userId } = req.params;

    if (ownerId === userId) {
      return res.status(400).json({ error: 'Cannot remove yourself' });
    }

    const [owner, otherUser] = await Promise.all([
      User.findById(ownerId),
      User.findById(userId),
    ]);
    if (!owner || !otherUser) {
      return res.status(404).json({ error: 'User not found' });
    }

    owner.followersList = (owner.followersList ?? []).filter(
      (id) => id.toString() !== userId,
    );
    owner.followingList = (owner.followingList ?? []).filter(
      (id) => id.toString() !== userId,
    );
    owner.followRequests = (owner.followRequests ?? []).filter(
      (id) => id.toString() !== userId,
    );
    owner.followerPermissions = (owner.followerPermissions ?? []).filter(
      (entry) => entry.userId.toString() !== userId,
    );

    otherUser.followersList = (otherUser.followersList ?? []).filter(
      (id) => id.toString() !== ownerId,
    );
    otherUser.followingList = (otherUser.followingList ?? []).filter(
      (id) => id.toString() !== ownerId,
    );
    otherUser.followRequests = (otherUser.followRequests ?? []).filter(
      (id) => id.toString() !== ownerId,
    );
    otherUser.followerPermissions = (otherUser.followerPermissions ?? []).filter(
      (entry) => entry.userId.toString() !== ownerId,
    );

    owner.followers = owner.followersList.length;
    owner.following = owner.followingList.length;
    otherUser.followers = otherUser.followersList.length;
    otherUser.following = otherUser.followingList.length;

    await Promise.all([owner.save(), otherUser.save()]);

    return res.status(200).json({
      success: true,
      message: 'User removed from both sides',
    });
  } catch (error) {
    console.error('Remove follow connection error:', error.message);
    return res.status(500).json({ error: 'Unable to remove follow connection' });
  }
};

export const getFollowRequests = async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .populate('followRequests', 'username fullName profilePicture');
    if (!user) return res.status(404).json({ error: 'User not found' });

    return res.status(200).json({
      success: true,
      requests: (user.followRequests ?? []).map((requester) => ({
        id: requester._id,
        username: requester.username,
        fullName: requester.fullName,
        profilePicture: normalizeImageUrl(requester.profilePicture),
      })),
    });
  } catch (error) {
    console.error('Get follow requests error:', error.message);
    return res.status(500).json({ error: 'Unable to load follow requests' });
  }
};

export const approveFollowRequest = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const requesterId = req.params.requesterId;
    const permissions = req.body?.permissions;
    if (
      !Array.isArray(permissions) ||
      permissions.some((permission) => !PROFILE_ACCESS_CATEGORIES.includes(permission))
    ) {
      return res.status(400).json({ error: 'Invalid profile permissions' });
    }

    const [owner, requester] = await Promise.all([
      User.findById(ownerId),
      User.findById(requesterId),
    ]);
    if (!owner || !requester) {
      return res.status(404).json({ error: 'User or follow request not found' });
    }
    if (!(owner.followRequests ?? []).some((id) => id.toString() === requesterId)) {
      return res.status(404).json({ error: 'Follow request not found' });
    }

    owner.followRequests = owner.followRequests.filter(
      (id) => id.toString() !== requesterId,
    );
    if (!(owner.followersList ?? []).some((id) => id.toString() === requesterId)) {
      owner.followersList.push(requester._id);
    }
    if (!(requester.followingList ?? []).some((id) => id.toString() === ownerId)) {
      requester.followingList.push(owner._id);
    }

    const currentPermissions = (owner.followerPermissions ?? []).find(
      (entry) => entry.userId.toString() === requesterId,
    );
    if (currentPermissions) {
      currentPermissions.permissions = [...new Set(permissions)];
    } else {
      owner.followerPermissions.push({
        userId: requester._id,
        permissions: [...new Set(permissions)],
      });
    }
    owner.followers = owner.followersList.length;
    requester.following = requester.followingList.length;

    await Promise.all([owner.save(), requester.save()]);
    await clearFollowRequestNotification(owner._id, requester._id);
    await createNotification({
      userId: requester._id,
      fromUserId: owner._id,
      type: 'FOLLOW_ACCEPTED',
      message: 'Your follow request was accepted.',
      idempotencyKey: `follow-accepted:${owner._id}:${requester._id}:${Date.now()}`,
    });

    return res.status(200).json({
      success: true,
      message: 'Follow request approved',
      permissions: [...new Set(permissions)],
    });
  } catch (error) {
    console.error('Approve follow request error:', error.message);
    return res.status(500).json({ error: 'Unable to approve follow request' });
  }
};

export const updateFollowerPermissions = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const followerId = req.params.followerId;
    const permissions = req.body?.permissions;
    if (
      !Array.isArray(permissions) ||
      permissions.some((permission) => !PROFILE_ACCESS_CATEGORIES.includes(permission))
    ) {
      return res.status(400).json({ error: 'Invalid profile permissions' });
    }

    const owner = await User.findById(ownerId);
    if (!owner) return res.status(404).json({ error: 'User not found' });
    if (!(owner.followersList ?? []).some((id) => id.toString() === followerId)) {
      return res.status(404).json({ error: 'Follower not found' });
    }

    const existing = (owner.followerPermissions ?? []).find(
      (entry) => entry.userId.toString() === followerId,
    );
    if (existing) {
      existing.permissions = [...new Set(permissions)];
    } else {
      owner.followerPermissions.push({
        userId: followerId,
        permissions: [...new Set(permissions)],
      });
    }
    await owner.save();

    return res.status(200).json({
      success: true,
      permissions: [...new Set(permissions)],
    });
  } catch (error) {
    console.error('Update follower permissions error:', error.message);
    return res.status(500).json({ error: 'Unable to update follower permissions' });
  }
};

export const rejectFollowRequest = async (req, res) => {
  try {
    const user = await User.findById(req.user.id);
    if (!user) return res.status(404).json({ error: 'User not found' });
    const requesterId = req.params.requesterId;
    const hasRequest = (user.followRequests ?? []).some(
      (id) => id.toString() === requesterId,
    );
    if (!hasRequest) return res.status(404).json({ error: 'Follow request not found' });

    user.followRequests = user.followRequests.filter(
      (id) => id.toString() !== requesterId,
    );
    await user.save();
    await clearFollowRequestNotification(user._id, requesterId);
    return res.status(200).json({ success: true });
  } catch (error) {
    console.error('Reject follow request error:', error.message);
    return res.status(500).json({ error: 'Unable to reject follow request' });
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
    if (!getProfileCategoryAccess(user, req.user?.id).canViewFollowers) {
      return res.status(403).json({ error: 'Followers are not visible to this account' });
    }

    const followers = user.followersList.map(follower => ({
      id: follower._id,
      username: follower.username,
      profilePicture: normalizeImageUrl(follower.profilePicture),
      bio: follower.bio,
      ...(req.user?.id === user._id.toString()
        ? {
            permissions: (user.followerPermissions ?? []).find(
              (entry) => entry.userId.toString() === follower._id.toString(),
            )?.permissions ?? [],
          }
        : {}),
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
      .populate('followingList', 'username profilePicture bio followersList');

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    if (!getProfileCategoryAccess(user, req.user?.id).canViewFollowing) {
      return res.status(403).json({ error: 'Following list is not visible to this account' });
    }

    const following = user.followingList.map((followedUser) => {
      const isFollowerOfYou = (followedUser.followersList ?? []).some(
        (id) => id.toString() === userId,
      );
      return {
        _id: followedUser._id.toString(),
        id: followedUser._id.toString(),
        userId: followedUser._id.toString(),
        username: followedUser.username,
        profilePicture: normalizeImageUrl(followedUser.profilePicture),
        bio: followedUser.bio,
        ...(req.user?.id === userId && isFollowerOfYou
          ? {
              isFollowerOfYou: true,
              permissions: (user.followerPermissions ?? []).find(
                (entry) => entry.userId.toString() === followedUser._id.toString(),
              )?.permissions ?? [],
            }
          : { isFollowerOfYou }),
      };
    });

    res.status(200).json({
      success: true,
      following,
    });
  } catch (error) {
    console.error('❌ Get following error:', error.message);
    res.status(500).json({ error: 'Error fetching following' });
  }
};

export const hideAccountFromUser = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const { userId } = req.params;

    if (ownerId === userId) {
      return res.status(400).json({ error: 'Cannot hide yourself' });
    }

    const [owner, target] = await Promise.all([
      User.findById(ownerId),
      User.findById(userId),
    ]);
    if (!owner || !target) {
      return res.status(404).json({ error: 'User not found' });
    }

    owner.hiddenUserIds ??= [];

    if (!owner.hiddenUserIds.some((id) => id.toString() === userId)) {
      owner.hiddenUserIds.push(target._id);
    }

    await owner.save();

    return res.status(200).json({
      success: true,
      message: 'Account hidden from this user',
    });
  } catch (error) {
    console.error('Hide account error:', error.message);
    return res.status(500).json({ error: 'Unable to hide account' });
  }
};

export const blockUser = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const { userId } = req.params;

    if (ownerId === userId) {
      return res.status(400).json({ error: 'Cannot block yourself' });
    }

    const [owner, target] = await Promise.all([
      User.findById(ownerId).select('+blockedUserIds'),
      User.findById(userId),
    ]);
    if (!owner || !target) {
      return res.status(404).json({ error: 'User not found' });
    }

    owner.blockedUserIds ??= [];
    if (!owner.blockedUserIds.some((id) => id.toString() === userId)) {
      owner.blockedUserIds.push(target._id);
    }
    await owner.save();

    return res.status(200).json({
      success: true,
      message: 'User blocked',
    });
  } catch (error) {
    console.error('Block user error:', error.message);
    return res.status(500).json({ error: 'Unable to block user' });
  }
};

export const unhideAccountFromUser = async (req, res) => {
  try {
    const ownerId = req.user.id;
    const { userId } = req.params;

    if (ownerId === userId) {
      return res.status(400).json({ error: 'Cannot unhide yourself' });
    }

    const owner = await User.findById(ownerId);
    if (!owner) {
      return res.status(404).json({ error: 'User not found' });
    }

    owner.hiddenUserIds = (owner.hiddenUserIds ?? []).filter(
      (id) => id.toString() !== userId,
    );
    await owner.save();

    return res.status(200).json({
      success: true,
      message: 'Account is visible to this user again',
    });
  } catch (error) {
    console.error('Unhide account error:', error.message);
    return res.status(500).json({ error: 'Unable to unhide account' });
  }
};

// ✅ SEARCH USERS
export const searchUsers = async (req, res) => {
  try {
    const { query } = req.query;
    const currentUserId = req.user?.id;

    if (!query || query.length < 2) {
      return res.status(400).json({ error: 'Query must be at least 2 characters' });
    }

    const currentUser = await User.findById(currentUserId)
      .select('hiddenUserIds');
    const hiddenUserIds = new Set(
      (currentUser?.hiddenUserIds ?? []).map((id) => id.toString()),
    );

    const users = await User.find({
      role: { $nin: ['super_admin', 'admin', 'moderator'] },
      hiddenUserIds: { $ne: currentUserId },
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
        role: user.role || 'user',
        isVerified: verificationStatus === 'verified',
        verificationStatus,
        verificationType: user.verificationType || '',
        isFollowing: (user.followersList ?? []).some(
          (id) => id.toString() === currentUserId,
        ),
        hasPendingFollowRequest: (user.followRequests ?? []).some(
          (id) => id.toString() === currentUserId,
        ),
        isHiddenByMe: hiddenUserIds.has(user._id.toString()),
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

export const cancelVerificationRequest = async (req, res) => {
  try {
    const userId = req.user.id || req.user._id;
    const reason = normalizeVerificationCancellationReason(req.body?.reason);
    if (!reason) {
      return res.status(400).json({
        success: false,
        message: 'Cancellation reason must be between 5 and 500 characters.',
      });
    }

    const user = await User.findById(userId).select('verificationStatus isVerified verificationRequestedAt');
    if (!user) {
      return res.status(404).json({ success: false, message: 'User not found.' });
    }

    const currentStatus = normalizeVerificationStatus(
      user.verificationStatus || (user.isVerified ? 'verified' : 'none'),
    );
    if (currentStatus !== 'pending' || user.isVerified) {
      return res.status(409).json({
        success: false,
        message: 'There is no pending verification request to cancel.',
      });
    }

    const cancelledAt = new Date();
    const updatedUser = await User.findOneAndUpdate(
      { _id: userId, verificationStatus: 'pending', isVerified: { $ne: true } },
      {
        $set: { verificationStatus: 'cancelled' },
        $push: {
          verificationCancellationHistory: {
            reason,
            requestedAt: user.verificationRequestedAt,
            cancelledAt,
          },
        },
      },
      { new: true, runValidators: true },
    );

    if (!updatedUser) {
      return res.status(409).json({
        success: false,
        message: 'The verification request is no longer pending.',
      });
    }

    return res.status(200).json({
      success: true,
      message: 'Verification request cancelled successfully.',
      data: {
        verificationStatus: updatedUser.verificationStatus,
        cancelledAt,
      },
    });
  } catch (error) {
    console.error('Cancel verification request error:', error);
    return res.status(500).json({
      success: false,
      message: 'Failed to cancel verification request.',
    });
  }
};