import mongoose from 'mongoose';

const REWARD_TYPES = [
  'IN_APP',
  'REAL_WORLD',
];

const REWARD_CATEGORIES = [
  'PROFILE_CUSTOMIZATION',
  'CREATOR_BOOST',
  'CHALLENGE_ENTRY',
  'STREAK_FREEZE',
  'EXCLUSIVE_CONTENT',
  'EASY_REWARD',
  'VOUCHER',
  'PREMIUM_REWARD',
  'LIMITED_EDITION',
  'MERCHANDISE',
];

const PURCHASE_MODES = [
  'ONE_TIME',
  'REPEATABLE',
];

const rewardStoreSchema = new mongoose.Schema(
  {
    /*
    |--------------------------------------------------------------------------
    | Identity
    |--------------------------------------------------------------------------
    */

    title: {
      type: String,
      required: true,
      trim: true,
      minlength: 1,
      maxlength: 150,
    },

    slug: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
      minlength: 1,
      maxlength: 180,
    },

    description: {
      type: String,
      default: '',
      trim: true,
      maxlength: 2000,
    },

    image: {
      type: String,
      default: '',
      trim: true,
      maxlength: 1000,
    },

    /*
    |--------------------------------------------------------------------------
    | Classification
    |--------------------------------------------------------------------------
    */

    type: {
      type: String,
      enum: REWARD_TYPES,
      required: true,
      index: true,
    },

    category: {
      type: String,
      enum: REWARD_CATEGORIES,
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Economics
    |--------------------------------------------------------------------------
    */

    roxCost: {
      type: Number,
      required: true,
      min: 0,
      validate: {
        validator: Number.isSafeInteger,
        message: 'ROX cost must be a safe integer',
      },
    },

    /*
    |--------------------------------------------------------------------------
    | Catalog / Availability
    |--------------------------------------------------------------------------
    */

    isActive: {
      type: Boolean,
      default: false,
      index: true,
    },

    isFeatured: {
      type: Boolean,
      default: false,
      index: true,
    },

    isLimited: {
      type: Boolean,
      default: false,
      index: true,
    },

    startsAt: {
      type: Date,
      default: null,
      index: true,
    },

    endsAt: {
      type: Date,
      default: null,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Inventory
    |--------------------------------------------------------------------------
    |
    | unlimitedStock = true
    |   => stock is ignored for availability.
    |
    | unlimitedStock = false
    |   => stock must be >= 0 and is enforced by purchase logic.
    |--------------------------------------------------------------------------
    */

    stock: {
      type: Number,
      default: 0,
      min: 0,
      validate: {
        validator: Number.isSafeInteger,
        message: 'Stock must be a safe integer',
      },
    },

    unlimitedStock: {
      type: Boolean,
      default: false,
    },

    /*
    |--------------------------------------------------------------------------
    | Purchase Rules
    |--------------------------------------------------------------------------
    */

    purchaseMode: {
      type: String,
      enum: PURCHASE_MODES,
      default: 'ONE_TIME',
      index: true,
    },

    maxPerUser: {
      type: Number,
      default: null,
      min: 1,
      validate: {
        validator: function (value) {
          if (value === null || value === undefined) {
            return true;
          }

          return Number.isSafeInteger(value) && value >= 1;
        },
        message:
          'maxPerUser must be a positive safe integer or null',
      },
    },

    /*
    |--------------------------------------------------------------------------
    | Audit
    |--------------------------------------------------------------------------
    */

    createdBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    updatedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

/*
|--------------------------------------------------------------------------
| Cross-field validation
|--------------------------------------------------------------------------
|
| These rules prevent invalid catalog states from being persisted.
|--------------------------------------------------------------------------
*/

rewardStoreSchema.pre('validate', function (next) {
  /*
  |--------------------------------------------------------------------------
  | Availability window
  |--------------------------------------------------------------------------
  */

  if (this.startsAt && Number.isNaN(this.startsAt.getTime())) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid startsAt')
      )
    );
  }

  if (this.endsAt && Number.isNaN(this.endsAt.getTime())) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid endsAt')
      )
    );
  }

  if (
    this.startsAt &&
    this.endsAt &&
    this.startsAt >= this.endsAt
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('startsAt must be before endsAt')
      )
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Inventory
  |--------------------------------------------------------------------------
  */

  if (
    !this.unlimitedStock &&
    (!Number.isSafeInteger(this.stock) || this.stock < 0)
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'Finite-stock rewards must have a non-negative safe-integer stock'
        )
      )
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Purchase mode
  |--------------------------------------------------------------------------
  |
  | ONE_TIME does not require maxPerUser.
  | REPEATABLE may optionally define maxPerUser.
  |--------------------------------------------------------------------------
  */

  if (
    this.maxPerUser !== null &&
    this.maxPerUser !== undefined &&
    (!Number.isSafeInteger(this.maxPerUser) ||
      this.maxPerUser < 1)
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'maxPerUser must be a positive safe integer or null'
        )
      )
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Limited reward consistency
  |--------------------------------------------------------------------------
  */

  if (
    this.isLimited === true &&
    this.unlimitedStock === true
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'Limited rewards cannot use unlimited stock'
        )
      )
    );
  }

  next();
});

/*
|--------------------------------------------------------------------------
| Query indexes
|--------------------------------------------------------------------------
|
| These support the planned catalog queries without indexing every field.
|--------------------------------------------------------------------------
*/

rewardStoreSchema.index({
  type: 1,
  category: 1,
  isActive: 1,
});

rewardStoreSchema.index({
  isActive: 1,
  isFeatured: 1,
  createdAt: -1,
});

rewardStoreSchema.index({
  isActive: 1,
  isLimited: 1,
  startsAt: 1,
  endsAt: 1,
});

const RewardStore = mongoose.model(
  'RewardStore',
  rewardStoreSchema
);

export default RewardStore;