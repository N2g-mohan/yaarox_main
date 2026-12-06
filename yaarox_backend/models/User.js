import mongoose from 'mongoose';
import bcrypt from 'bcryptjs';

const UserSchema = new mongoose.Schema(
  {
    username: {
      type: String,
      required: [true, 'Username is required'],
      unique: true,
      trim: true,
      minlength: 3,
      maxlength: 30,
    },
    fullName: {
      type: String,
      default: 'Yaarox Member',
      maxlength: 100,
    },
    gender: {
      type: String,
      default: '',
      trim: true,
      maxlength: 30,
    },
    dateOfBirth: {
      type: String,
      default: '',
      trim: true,
      maxlength: 20,
    },
    email: {
      type: String,
      required: [true, 'Email is required'],
      unique: true,
      match: [/^\w+([.-]?\w+)*@\w+([.-]?\w+)*(\.\w{2,3})+$/, 'Please provide a valid email'],
    },
    password: {
      type: String,
      required: false,
      default: null,
      select: false, // Don't return password by default
    },
    googleId: {
      type: String,
      default: null,
      sparse: true,
      index: true,
    },
    zohoId: {
      type: String,
      default: null,
      sparse: true,
      index: true,
    },
    providers: {
      local: { type: Boolean, default: true },
      google: { type: Boolean, default: false },
      zoho: { type: Boolean, default: false },
    },
    isEmailVerified: {
      type: Boolean,
      default: false,
    },
    passwordResetToken: {
      type: String,
      select: false,
    },
    passwordResetExpires: {
      type: Date,
    },
    profilePicture: {
      type: String,
      default: null,
    },
    profilePictureSize: {
      type: Number,
      default: 0,
    },
    bio: {
      type: String,
      default: '',
      maxlength: 500,
    },
    followers: {
      type: Number,
      default: 0,
    },
    following: {
      type: Number,
      default: 0,
    },
    posts: {
      type: Number,
      default: 0,
    },
    reels: {
      type: Number,
      default: 0,
    },
    interests: {
      type: [String],
      default: [],
    },
    interestsSetupCompleted: {
      type: Boolean,
      default: false,
    },
    chatScreenshotProtection: {
      type: Boolean,
      default: false,
      index: true,
    },
    chatSeenStatus: {
      type: Boolean,
      default: true,
      index: true,
    },
    groupPrivacy: {
      canBeAddedBy: {
        type: String,
        enum: ['everyone', 'following', 'nobody'],
        default: 'everyone',
      },
    },
    blockedGroupIds: {
      type: [{ type: mongoose.Schema.Types.ObjectId, ref: 'Message' }],
      default: [],
      select: false,
    },
    chatAutoDelete: {
      type: Boolean,
      default: false,
      index: true,
    },
    chatAutoDeleteMinutes: {
      type: Number,
      default: null,
      min: 1,
      max: 10080,
    },
    messageInboxViewedAt: {
      type: Date,
      default: null,
    },
    isVerified: {
      type: Boolean,
      default: false,
      index: true,
    },
    verificationStatus: {
      type: String,
      enum: ['none', 'pending', 'verified', 'rejected', 'revoked', 'cancelled'],
      default: 'none',
      index: true,
    },
    verificationType: {
      type: String,
      enum: ['identity', 'creator', 'organization', 'official', ''],
      default: '',
    },
    verificationRequestedAt: {
      type: Date,
      default: null,
    },
    verifiedAt: {
      type: Date,
      default: null,
    },
    verificationRevokedAt: {
      type: Date,
      default: null,
    },
    verificationRejectedAt: {
      type: Date,
      default: null,
    },
    verificationRejectedReason: {
      type: String,
      default: '',
    },
    verificationCancellationHistory: [
      {
        reason: {
          type: String,
          required: true,
          maxlength: 500,
        },
        requestedAt: {
          type: Date,
          default: null,
        },
        cancelledAt: {
          type: Date,
          required: true,
        },
      },
    ],
    verifiedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    verificationExpiresAt: {
      type: Date,
      default: null,
    },
    location: {
      type: {
        type: String,
        enum: ['Point'],
        default: 'Point',
      },
      coordinates: {
        type: [Number],
        default: undefined,
      },
      updatedAt: {
        type: Date,
        default: null,
      },
    },
    role: {
      type: String,
      enum: ['user', 'moderator', 'admin'],
      default: 'user',
      index: true,
    },
    status: {
      type: String,
      enum: ['active', 'suspended', 'banned'],
      default: 'active',
      index: true,
    },
    accountStatus: {
      type: String,
      enum: ['active', 'deactivated'],
      default: 'active',
      index: true,
    },
    deactivatedAt: {
      type: Date,
      default: null,
    },
    deactivationReason: {
      type: String,
      default: null,
      select: false,
    },
    customDeactivationReason: {
      type: String,
      default: '',
      select: false,
      maxlength: 500,
    },
    reactivatedAt: {
      type: Date,
      default: null,
    },
    nextDeactivationAllowedAt: {
      type: Date,
      default: null,
      index: true,
    },
    authVersion: {
      type: Number,
      default: 0,
      select: false,
    },
    permissions: [
      {
        type: String,
      },
    ],
    followersList: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    followingList: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    savedPosts: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Post',
      },
    ],
    savedReels: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Reel',
      },
    ],
    roxBalance: {
      type: Number,
      default: 0,
      min: 0,
    },
    xp: {
      type: Number,
      default: 0,
      min: 0,
    },
    level: {
      type: Number,
      default: 0,
    },
    badges: [
      {
        type: String,
      },
    ],
    createdAt: {
      type: Date,
      default: Date.now,
    },
    updatedAt: {
      type: Date,
      default: Date.now,
    },
  },
  { timestamps: true }
);

UserSchema.index({ location: '2dsphere' });
UserSchema.index({ accountStatus: 1, createdAt: -1 });

const excludeDeactivatedAccounts = function (next) {
  if (this.getOptions?.().includeDeactivatedAccounts !== true) {
    this.where({ accountStatus: { $ne: 'deactivated' } });
  }
  next();
};

for (const hook of [
  'find',
  'findOne',
  'countDocuments',
  'findOneAndUpdate',
  'findOneAndDelete',
]) {
  UserSchema.pre(hook, excludeDeactivatedAccounts);
}

UserSchema.pre('aggregate', function (next) {
  if (this.options?.includeDeactivatedAccounts !== true) {
    this.pipeline().unshift({ $match: { accountStatus: { $ne: 'deactivated' } } });
  }
  next();
});

// Normalize any legacy GeoJSON object that lost the coordinates array.
UserSchema.pre('save', function (next) {
  if (
    this.location &&
    this.location.type === 'Point' &&
    !Array.isArray(this.location.coordinates)
  ) {
    this.location = {
      type: 'Point',
      coordinates: [0, 0],
    };
  }
  next();
});

// 🔒 Hash password before saving
UserSchema.pre('save', async function (next) {
  if (!this.isModified('password') || !this.password) {
    return next();
  }

  try { 
    const salt = await bcrypt.genSalt(10);
    this.password = await bcrypt.hash(this.password, salt);
    next();
  } catch (error) {
    next(error);
  }
});

// 🔍 Method to compare password during login
UserSchema.methods.matchPassword = async function (enteredPassword) {
  return await bcrypt.compare(enteredPassword, this.password);
};

const User = mongoose.model('User', UserSchema);

export default User;

