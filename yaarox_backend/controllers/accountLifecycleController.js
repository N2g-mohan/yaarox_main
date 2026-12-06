import bcrypt from 'bcryptjs';
import AuditLog from '../models/AuditLog.js';
import User from '../models/User.js';
import {
  hideAccountContent,
  restoreAccountContent,
  runAccountLifecycleUnitOfWork,
} from '../services/accountLifecycleService.js';
import {
  DEACTIVATION_COOLDOWN_MS,
  getCooldownRemainingMs,
  validateDeactivationReason,
} from '../utils/accountLifecycle.js';
import { verifyGoogleIdToken } from '../utils/googleAuth.js';
import jwt from 'jsonwebtoken';

const getJwtSecret = () => {
  if (!process.env.JWT_SECRET) {
    throw new Error('JWT_SECRET environment variable is missing.');
  }
  return process.env.JWT_SECRET;
};

const createToken = (user) => jwt.sign(
  { id: user._id.toString(), authVersion: user.authVersion || 0 },
  getJwtSecret(),
  { expiresIn: '30d' },
);

const getUserForLifecycle = async (userId) => User.findById(userId)
  .setOptions({ includeDeactivatedAccounts: true })
  .select(
    '+password +googleId +authVersion +deactivationReason +customDeactivationReason',
  );

const verifyIdentity = async (user, { password, googleIdToken }) => {
  if (typeof password === 'string' && password.length > 0 && user.password) {
    const verified = await bcrypt.compare(password, user.password);
    return {
      verified,
      code: verified ? null : 'INVALID_PASSWORD',
    };
  }

  if (typeof googleIdToken === 'string' && googleIdToken.length > 0 && user.googleId) {
    const identity = await verifyGoogleIdToken(googleIdToken);
    const verified =
      identity.sub === user.googleId && identity.email_verified === true;
    return {
      verified,
      code: verified ? null : 'INVALID_GOOGLE_IDENTITY',
    };
  }

  return {
    verified: false,
    code: 'IDENTITY_VERIFICATION_FAILED',
  };
};

const writeLifecycleAudit = async ({ user, action, session, ipAddress }) => {
  await AuditLog.create([{
    actorId: user._id,
    actorType: 'user',
    adminUsername: user.username,
    action,
    resource: 'User',
    resourceId: user._id.toString(),
    reason: '',
    ipAddress,
    details: {
      accountStatus: user.accountStatus,
      deactivatedAt: user.deactivatedAt || null,
      reactivatedAt: user.reactivatedAt || null,
      nextDeactivationAllowedAt: user.nextDeactivationAllowedAt || null,
    },
  }], session ? { session } : {});
};

export const getLifecycleStatus = async (req, res) => {
  try {
    const user = await getUserForLifecycle(req.user.id);
    if (!user) return res.status(404).json({ success: false, message: 'User not found' });

    const now = new Date();
    const cooldownRemainingMs = getCooldownRemainingMs(user.nextDeactivationAllowedAt, now);
    return res.status(200).json({
      success: true,
      accountStatus: user.accountStatus || 'active',
      deactivatedAt: user.deactivatedAt || null,
      reactivatedAt: user.reactivatedAt || null,
      nextDeactivationAllowedAt: user.nextDeactivationAllowedAt || null,
      cooldownRemainingMs,
      hasPassword: Boolean(user.password),
      hasGoogleIdentity: Boolean(user.googleId),
    });
  } catch (error) {
    console.error('Account lifecycle status lookup failed:', error);
    return res.status(500).json({
      success: false,
      message: 'Unable to load account status. Please try again.',
    });
  }
};

export const deactivateAccount = async (req, res) => {
  try {
    const { reason, customReason = '', password, googleIdToken } = req.body || {};
    const validatedReason = validateDeactivationReason({ reason, customReason });
    if (validatedReason.error) {
      return res.status(400).json({
        success: false,
        message: validatedReason.error,
      });
    }

    const user = await getUserForLifecycle(req.user.id);
    if (!user) return res.status(404).json({ success: false, message: 'User not found' });

    let identityResult;
    try {
      identityResult = await verifyIdentity(user, { password, googleIdToken });
    } catch (error) {
      console.error('Account deactivation identity verification failed:', error.message);
      identityResult = { verified: false, code: 'IDENTITY_VERIFICATION_FAILED' };
    }
    if (!identityResult.verified) {
      return res.status(400).json({
        success: false,
        code: identityResult.code,
        message: identityResult.code === 'INVALID_PASSWORD'
          ? 'You entered the wrong password. Please try again.'
          : 'Identity verification failed.',
      });
    }

    if (user.accountStatus === 'deactivated') {
      return res.status(409).json({ success: false, message: 'Account is already deactivated.' });
    }

    const now = new Date();
    const cooldownRemainingMs = getCooldownRemainingMs(user.nextDeactivationAllowedAt, now);
    if (cooldownRemainingMs > 0) {
      return res.status(409).json({
        success: false,
        code: 'DEACTIVATION_COOLDOWN',
        message: 'You can deactivate your account again after the cooldown.',
        nextDeactivationAllowedAt: user.nextDeactivationAllowedAt,
        cooldownRemainingMs,
      });
    }

    const updatedUser = await runAccountLifecycleUnitOfWork(async (session) => {
      const options = {
        new: true,
        runValidators: true,
        includeDeactivatedAccounts: true,
        ...(session ? { session } : {}),
      };
      const nextUser = await User.findOneAndUpdate(
        {
          _id: user._id,
          accountStatus: { $ne: 'deactivated' },
          $or: [
            { nextDeactivationAllowedAt: null },
            { nextDeactivationAllowedAt: { $lte: now } },
            { nextDeactivationAllowedAt: { $exists: false } },
          ],
        },
        {
          $set: {
            accountStatus: 'deactivated',
            deactivatedAt: now,
            deactivationReason: reason,
            customDeactivationReason: validatedReason.customReason,
          },
          $inc: { authVersion: 1 },
        },
        options,
      ).select('+authVersion');

      if (!nextUser) return null;
      try {
        await hideAccountContent(user._id, session);
      } catch (error) {
        if (session) throw error;
        try {
          await hideAccountContent(user._id);
        } catch (retryError) {
          throw new AggregateError(
            [error, retryError],
            'Account content hiding and its retry both failed.',
          );
        }
      }
      await writeLifecycleAudit({
        user: nextUser,
        action: 'ACCOUNT_DEACTIVATED',
        session,
        ipAddress: req.ip || req.headers['x-forwarded-for'] || '',
      });
      return nextUser;
    });

    if (!updatedUser) {
      return res.status(409).json({ success: false, message: 'Account status changed. Please refresh and try again.' });
    }

    return res.status(200).json({
      success: true,
      message: 'Your account has been deactivated.',
      accountStatus: updatedUser.accountStatus,
    });
  } catch (error) {
    console.error('Account deactivation failed:', error);
    return res.status(500).json({
      success: false,
      message: 'Unable to complete account deactivation. Please try again.',
    });
  }
};

export const reactivateAccount = async (req, res) => {
  try {
    const user = await getUserForLifecycle(req.user.id);
    if (!user) return res.status(404).json({ success: false, message: 'User not found' });
    if (user.accountStatus !== 'deactivated') {
      return res.status(409).json({ success: false, message: 'Account is not deactivated.' });
    }

    const now = new Date();
    const updatedUser = await runAccountLifecycleUnitOfWork(async (session) => {
      const nextUser = await User.findOneAndUpdate(
        { _id: user._id, accountStatus: 'deactivated' },
        {
          $set: {
            accountStatus: 'active',
            reactivatedAt: now,
            nextDeactivationAllowedAt: new Date(now.getTime() + DEACTIVATION_COOLDOWN_MS),
          },
          $inc: { authVersion: 1 },
        },
        {
          new: true,
          runValidators: true,
          includeDeactivatedAccounts: true,
          ...(session ? { session } : {}),
        },
      ).select('+authVersion');

      if (!nextUser) return null;
      try {
        await restoreAccountContent(user._id, session);
        await writeLifecycleAudit({
          user: nextUser,
          action: 'ACCOUNT_REACTIVATED',
          session,
          ipAddress: req.ip || req.headers['x-forwarded-for'] || '',
        });
      } catch (error) {
        if (session) throw error;
        try {
          await User.findOneAndUpdate(
            {
              _id: user._id,
              accountStatus: 'active',
              authVersion: nextUser.authVersion,
            },
            {
              $set: {
                accountStatus: 'deactivated',
                deactivatedAt: user.deactivatedAt,
                deactivationReason: user.deactivationReason,
                customDeactivationReason: user.customDeactivationReason || '',
                reactivatedAt: user.reactivatedAt || null,
                nextDeactivationAllowedAt: user.nextDeactivationAllowedAt || null,
              },
              $inc: { authVersion: 1 },
            },
            { includeDeactivatedAccounts: true },
          );
          await hideAccountContent(user._id);
        } catch (rollbackError) {
          console.error('Account reactivation rollback failed:', rollbackError);
          throw new AggregateError(
            [error, rollbackError],
            'Account reactivation and rollback both failed.',
          );
        }
        throw error;
      }
      return nextUser;
    });

    if (!updatedUser) {
      return res.status(409).json({ success: false, message: 'Account status changed. Please try signing in again.' });
    }

    return res.status(200).json({
      success: true,
      message: 'Your account has been reactivated.',
      accountStatus: updatedUser.accountStatus,
      nextDeactivationAllowedAt: updatedUser.nextDeactivationAllowedAt,
      token: createToken(updatedUser),
    });
  } catch (error) {
    console.error('Account reactivation failed:', error);
    return res.status(500).json({
      success: false,
      message: 'Unable to reactivate your account. Please try again.',
    });
  }
};
