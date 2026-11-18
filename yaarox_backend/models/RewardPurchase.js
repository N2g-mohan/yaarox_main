import mongoose from 'mongoose';

const PURCHASE_TYPES = [
  'IN_APP',
  'REAL_WORLD',
];

const PURCHASE_STATUSES = [
  'PENDING',
  'PROCESSING',
  'FULFILLED',
  'COMPLETED',
  'FAILED',
  'CANCELLED',
  'REFUNDED',
];

const FULFILLMENT_STATUSES = [
  'NOT_REQUIRED',
  'PENDING',
  'PROCESSING',
  'FULFILLED',
  'FAILED',
];

/*
|--------------------------------------------------------------------------
| Reward Purchase Schema
|--------------------------------------------------------------------------
|
| This model stores the permanent historical record of a user's
| Reward Store purchase.
|
| Important:
| - roxPaid is a historical snapshot.
| - reward information is snapshotted so old purchases remain readable
|   even when the RewardStore document is later changed/deactivated.
| - ROX balance itself is NOT stored here.
| - Actual ROX accounting remains in RoxTransaction.
|--------------------------------------------------------------------------
*/

const rewardPurchaseSchema = new mongoose.Schema(
  {
    /*
    |--------------------------------------------------------------------------
    | User
    |--------------------------------------------------------------------------
    */

    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Reward Reference
    |--------------------------------------------------------------------------
    |
    | This points to the current RewardStore catalog document.
    | Historical snapshot fields below prevent old history from depending
    | entirely on this document remaining unchanged.
    |--------------------------------------------------------------------------
    */

    rewardId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'RewardStore',
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Reward Snapshot
    |--------------------------------------------------------------------------
    |
    | These values represent what the user actually purchased.
    | They must not silently change if admin edits the catalog later.
    |--------------------------------------------------------------------------
    */

    rewardTitle: {
      type: String,
      required: true,
      trim: true,
      maxlength: 150,
    },

    rewardSlug: {
      type: String,
      required: true,
      trim: true,
      lowercase: true,
      maxlength: 180,
    },

    rewardType: {
      type: String,
      enum: PURCHASE_TYPES,
      required: true,
      index: true,
    },

    rewardCategory: {
      type: String,
      required: true,
      trim: true,
      maxlength: 100,
    },

    /*
    |--------------------------------------------------------------------------
    | Purchase Economics
    |--------------------------------------------------------------------------
    */

    quantity: {
      type: Number,
      required: true,
      min: 1,
      validate: {
        validator: Number.isSafeInteger,
        message: 'Quantity must be a positive safe integer',
      },
    },

    roxUnitCost: {
      type: Number,
      required: true,
      min: 0,
      validate: {
        validator: Number.isSafeInteger,
        message: 'ROX unit cost must be a non-negative safe integer',
      },
    },

    roxPaid: {
      type: Number,
      required: true,
      min: 0,
      validate: {
        validator: Number.isSafeInteger,
        message: 'ROX paid must be a non-negative safe integer',
      },
    },

    /*
    |--------------------------------------------------------------------------
    | Purchase Lifecycle
    |--------------------------------------------------------------------------
    */

    status: {
      type: String,
      enum: PURCHASE_STATUSES,
      required: true,
      default: 'PENDING',
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Fulfillment
    |--------------------------------------------------------------------------
    |
    | IN_APP rewards generally do not require an external fulfillment step.
    | REAL_WORLD rewards do.
    |--------------------------------------------------------------------------
    */

    fulfillmentStatus: {
      type: String,
      enum: FULFILLMENT_STATUSES,
      required: true,
      default: 'NOT_REQUIRED',
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Reference / Idempotency
    |--------------------------------------------------------------------------
    |
    | purchaseReference is a stable human/API-facing reference.
    |
    | idempotencyKey prevents the same logical purchase request from
    | accidentally creating duplicate purchase records.
    |--------------------------------------------------------------------------
    */

    purchaseReference: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      immutable: true,
      index: true,
    },

    idempotencyKey: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      immutable: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | ROX Ledger Reference
    |--------------------------------------------------------------------------
    |
    | This links the purchase to the actual ROX ledger entry.
    | It does NOT replace RoxTransaction.
    |--------------------------------------------------------------------------
    */

    roxTransactionId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'RoxTransaction',
      required: true,
      index: true,
    },

    /*
    |--------------------------------------------------------------------------
    | Entitlement Reference
    |--------------------------------------------------------------------------
    |
    | For IN_APP rewards this can point to the eventual UserReward /
    | entitlement record.
    |
    | Kept nullable because REAL_WORLD rewards may not have an entitlement.
    |--------------------------------------------------------------------------
    */

    // userRewardId: {
    //   type: mongoose.Schema.Types.ObjectId,
    //   ref: 'UserReward',
    //   default: null,
    //   index: true,
    // },

    /*
    |--------------------------------------------------------------------------
    | Fulfillment Information
    |--------------------------------------------------------------------------
    |
    | The actual sensitive fulfillment data should be kept out of normal
    | public responses.
    |
    | fulfillmentReference can later contain a shipment/order/provider
    | reference without storing sensitive secrets in API payloads.
    |--------------------------------------------------------------------------
    */

    fulfillmentReference: {
      type: String,
      default: null,
      trim: true,
      maxlength: 200,
    },

    failureReason: {
      type: String,
      default: '',
      trim: true,
      maxlength: 1000,
    },

    cancellationReason: {
      type: String,
      default: '',
      trim: true,
      maxlength: 1000,
    },

    refundReason: {
      type: String,
      default: '',
      trim: true,
      maxlength: 1000,
    },

    /*
    |--------------------------------------------------------------------------
    | Timestamped State Transitions
    |--------------------------------------------------------------------------
    */

    fulfilledAt: {
      type: Date,
      default: null,
    },

    completedAt: {
      type: Date,
      default: null,
    },

    failedAt: {
      type: Date,
      default: null,
    },

    cancelledAt: {
      type: Date,
      default: null,
    },

    refundedAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

/*
|--------------------------------------------------------------------------
| Validation
|--------------------------------------------------------------------------
*/

rewardPurchaseSchema.pre('validate', function (next) {
  /*
  |--------------------------------------------------------------------------
  | Total price integrity
  |--------------------------------------------------------------------------
  |
  | roxPaid must always equal:
  |
  | quantity × roxUnitCost
  |
  | This is a historical purchase snapshot and therefore should never
  | contain an internally inconsistent total.
  |--------------------------------------------------------------------------
  */

  const expectedRoxPaid =
    Number(this.quantity) *
    Number(this.roxUnitCost);

  if (
    !Number.isSafeInteger(expectedRoxPaid) ||
    expectedRoxPaid < 0
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'Invalid purchase amount calculation'
        )
      )
    );
  }

  if (Number(this.roxPaid) !== expectedRoxPaid) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'roxPaid must equal quantity multiplied by roxUnitCost'
        )
      )
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Fulfillment rules
  |--------------------------------------------------------------------------
  */

  if (
    this.rewardType === 'IN_APP' &&
    this.fulfillmentStatus !== 'NOT_REQUIRED'
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'IN_APP rewards must use NOT_REQUIRED fulfillment status'
        )
      )
    );
  }

  if (
    this.rewardType === 'REAL_WORLD' &&
    this.fulfillmentStatus === 'NOT_REQUIRED'
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error(
          'REAL_WORLD rewards require a fulfillment status'
        )
      )
    );
  }

  /*
  |--------------------------------------------------------------------------
  | State timestamps
  |--------------------------------------------------------------------------
  */

  if (
    this.fulfilledAt &&
    Number.isNaN(this.fulfilledAt.getTime())
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid fulfilledAt')
      )
    );
  }

  if (
    this.completedAt &&
    Number.isNaN(this.completedAt.getTime())
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid completedAt')
      )
    );
  }

  if (
    this.failedAt &&
    Number.isNaN(this.failedAt.getTime())
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid failedAt')
      )
    );
  }

  if (
    this.cancelledAt &&
    Number.isNaN(this.cancelledAt.getTime())
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid cancelledAt')
      )
    );
  }

  if (
    this.refundedAt &&
    Number.isNaN(this.refundedAt.getTime())
  ) {
    return next(
      new mongoose.Error.ValidationError(
        new Error('Invalid refundedAt')
      )
    );
  }

  next();
});

/*
|--------------------------------------------------------------------------
| Query Indexes
|--------------------------------------------------------------------------
|
| Support:
| - user's purchase history
| - reward-specific purchase history
| - status / fulfillment management
| - admin operational queries
|--------------------------------------------------------------------------
*/

rewardPurchaseSchema.index({
  userId: 1,
  createdAt: -1,
});

rewardPurchaseSchema.index({
  userId: 1,
  status: 1,
  createdAt: -1,
});

rewardPurchaseSchema.index({
  rewardId: 1,
  createdAt: -1,
});

rewardPurchaseSchema.index({
  rewardId: 1,
  userId: 1,
  createdAt: -1,
});

rewardPurchaseSchema.index({
  fulfillmentStatus: 1,
  createdAt: 1,
});

const RewardPurchase = mongoose.model(
  'RewardPurchase',
  rewardPurchaseSchema
);

export default RewardPurchase;