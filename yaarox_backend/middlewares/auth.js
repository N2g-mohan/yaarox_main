import jwt from 'jsonwebtoken';
import User from '../models/User.js';

const systemAdminUsername = (process.env.ADMIN_USERNAME || 'superadmin').toLowerCase();
const systemAdminEmail = (process.env.ADMIN_EMAIL || 'admin@yaarox.com').toLowerCase();

export const isSystemSuperAdmin = (user) => {
  if (!user) return false;
  const normalizedUsername = String(user.username || '').toLowerCase();
  const normalizedEmail = String(user.email || '').toLowerCase();

  return normalizedUsername === systemAdminUsername || normalizedEmail === systemAdminEmail;
};

const getJwtSecret = () => {
  const jwtSecret = process.env.JWT_SECRET;
  if (!jwtSecret) {
    throw new Error('JWT_SECRET environment variable is missing. Set it before starting the server.');
  }
  return jwtSecret;
};

const authenticateUser = (allowDeactivated) => async (req, res, next) => {
  let token;

  if (req.headers.authorization && req.headers.authorization.startsWith('Bearer')) {
    token = req.headers.authorization.split(' ')[1];
  }

  if (!token) {
    return res.status(401).json({ success: false, message: 'Not authorized to access this route' });
  }

  try {
    const decoded = jwt.verify(token, getJwtSecret());
    const user = await User.findById(decoded.id)
      .setOptions({ includeDeactivatedAccounts: true })
      .select('-password +authVersion');

    if (!user) {
      return res.status(401).json({ success: false, message: 'User no longer exists' });
    }

    if ((decoded.authVersion ?? 0) !== (user.authVersion ?? 0)) {
      return res.status(401).json({ success: false, message: 'Session has expired. Please sign in again.' });
    }

    if (user.status === 'banned' || user.status === 'suspended') {
      return res.status(403).json({ success: false, message: `Account is ${user.status}. Please contact support.` });
    }

    if (!allowDeactivated && user.accountStatus === 'deactivated') {
      return res.status(403).json({
        success: false,
        code: 'ACCOUNT_DEACTIVATED',
        message: 'This account is deactivated. Reactivate it to continue.',
      });
    }

    req.user = user;
    return next();
  } catch (error) {
    return res.status(401).json({ success: false, message: 'Token is not valid' });
  }
};

export const protect = authenticateUser(false);
export const protectLifecycle = authenticateUser(true);

export const attachUser = async (req, res, next) => {
  let token;

  if (req.headers.authorization && req.headers.authorization.startsWith('Bearer')) {
    token = req.headers.authorization.split(' ')[1];
  }

  if (!token) {
    return next();
  }

  try {
    const decoded = jwt.verify(token, getJwtSecret());
    const user = await User.findById(decoded.id)
      .setOptions({ includeDeactivatedAccounts: true })
      .select('-password +authVersion');
    if (
      user &&
      user.status === 'active' &&
      user.accountStatus !== 'deactivated' &&
      (decoded.authVersion ?? 0) === (user.authVersion ?? 0)
    ) {
      req.user = user;
    }
  } catch (error) {
    req.user = undefined;
  }

  return next();
};

export const requireAdmin = (req, res, next) => {
  if (!req.user) {
    return res.status(401).json({ success: false, message: 'Authentication required' });
  }

  const allowedRoles = ['moderator', 'admin'];
  if (!allowedRoles.includes(req.user.role)) {
    return res.status(403).json({ success: false, message: 'Access denied: Admin role required' });
  }

  next();
};

export const requireSystemSuperAdmin = (req, res, next) => {
  if (!req.user) {
    return res.status(401).json({ success: false, message: 'Authentication required' });
  }

  if (!isSystemSuperAdmin(req.user)) {
    return res.status(403).json({ success: false, message: 'Access denied: backend-configured system super admin required' });
  }

  next();
};

export const requireRole = (...roles) => {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ success: false, message: 'Authentication required' });
    }

    if (!roles.includes(req.user.role)) {
      return res.status(403).json({ success: false, message: `Access denied: Requires one of [${roles.join(', ')}] roles` });
    }

    next();
  };
};
