import crypto from 'crypto';
import mongoose from 'mongoose';

import User from '../models/User.js';
import RewardStore from '../models/RewardStore.js';
import RewardPurchase from '../models/RewardPurchase.js';
import RoxTransaction from '../models/RoxTransaction.js';

const MAX_QUANTITY_PER_REQUEST = 100;

const ACTIVE_PURCHASE_STATUSES = [
  'PENDING',
  'PROCESSING',
  'FULFILLED',
  'COMPLETED',
];

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const createBusinessError = (
  code,
  message
) => {
  const error = new Error(message);

  error.code = code;

  return error;
};

const parseQuantity = (
  quantity
) => {
  if (
    quantity === undefined ||
    quantity === null ||
    quantity === ''
  ) {
    return 1;
  }

  const parsed =
    Number(quantity);

  if (
    !Number.isSafeInteger(parsed) ||
    parsed < 1 ||
    parsed > MAX_QUANTITY_PER_REQUEST
  ) {
    throw createBusinessError(
      'INVALID_QUANTITY',
      `Quantity must be a positive safe integer between 1 and ${MAX_QUANTITY_PER_REQUEST}`
    );
  }

  return parsed;
};

const normalizeIdempotencyKey = (
  value
) => {
  if (
    typeof value !== 'string' ||
    !value.trim()
  ) {
    throw createBusinessError(
      'IDEMPOTENCY_KEY_REQUIRED',
      'Idempotency-Key header is required'
    );
  }

  const key =
    value.trim();

  if (key.length > 200) {
    throw createBusinessError(
      'INVALID_IDEMPOTENCY_KEY',
      'Idempotency-Key cannot exceed 200 characters'
    );
  }

  return key;
};

const normalizePurchaseIdempotencyKey = ({
  userId,
  requestKey,
}) => {
  return `reward_purchase:${userId.toString()}:${requestKey}`;
};

/*
|--------------------------------------------------------------------------
| Existing purchase total for one user/reward
|--------------------------------------------------------------------------
*/

const getUserPurchasedQuantity = async ({
  userId,
  rewardId,
  session,
}) => {
  const result =
    await RewardPurchase.aggregate([
      {
        $match: {
          userId:
            new mongoose.Types.ObjectId(
              userId
            ),

          rewardId:
            new mongoose.Types.ObjectId(
              rewardId
            ),

          status: {
            $in:
              ACTIVE_PURCHASE_STATUSES,
          },
        },
      },

      {
        $group: {
          _id: null,

          totalQuantity: {
            $sum: '$quantity',
          },
        },
      },
    ])
      .session(session);

  return (
    result[0]?.totalQuantity || 0
  );
};

/*
|--------------------------------------------------------------------------
| PROCESS REWARD PURCHASE
|--------------------------------------------------------------------------
*/

export const purchaseReward = async ({
  userId,
  rewardId,
  quantity,
  idempotencyKey,
}) => {
  /*
  |--------------------------------------------------------------------------
  | Basic ID validation
  |--------------------------------------------------------------------------
  */

  if (
    !mongoose.Types.ObjectId.isValid(
      userId
    )
  ) {
    throw createBusinessError(
      'INVALID_USER',
      'Invalid user ID'
    );
  }

  if (
    !mongoose.Types.ObjectId.isValid(
      rewardId
    )
  ) {
    throw createBusinessError(
      'INVALID_REWARD',
      'Invalid reward ID'
    );
  }

  const parsedQuantity =
    parseQuantity(quantity);

  const requestIdempotencyKey =
    normalizeIdempotencyKey(
      idempotencyKey
    );

  const finalIdempotencyKey =
    normalizePurchaseIdempotencyKey({
      userId,
      requestKey:
        requestIdempotencyKey,
    });

  const session =
    await mongoose.startSession();

  try {
    let result;

    await session.withTransaction(
      async () => {
        /*
        |--------------------------------------------------------------------------
        | 1. Idempotency — return previous successful/in-flight purchase
        |--------------------------------------------------------------------------
        */

        const existingPurchase =
          await RewardPurchase.findOne({
            idempotencyKey:
              finalIdempotencyKey,
            userId,
          })
            .session(session);

        if (existingPurchase) {
          result = {
            alreadyProcessed: true,

            purchase:
              existingPurchase,

            newRoxBalance: null,

            message:
              'Purchase request already processed',
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 2. Load authoritative reward
        |--------------------------------------------------------------------------
        */

        const reward =
          await RewardStore.findById(
            rewardId
          )
            .session(session);

        if (!reward) {
          throw createBusinessError(
            'REWARD_NOT_FOUND',
            'Reward not found'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 3. Active check
        |--------------------------------------------------------------------------
        */

        if (
          reward.isActive !== true
        ) {
          throw createBusinessError(
            'REWARD_INACTIVE',
            'Reward is not active'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 4. Availability window
        |--------------------------------------------------------------------------
        */

        const now =
          new Date();

        if (
          reward.startsAt &&
          now < reward.startsAt
        ) {
          throw createBusinessError(
            'REWARD_UNAVAILABLE',
            'Reward is not available yet'
          );
        }

        if (
          reward.endsAt &&
          now > reward.endsAt
        ) {
          throw createBusinessError(
            'REWARD_UNAVAILABLE',
            'Reward is no longer available'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 5. Current supported fulfillment boundary
        |--------------------------------------------------------------------------
        |
        | IN_APP rewards are not charged until their real existing
        | application integration/entitlement is available.
        |
        |--------------------------------------------------------------------------
        */

        if (
          reward.type === 'IN_APP'
        ) {
          throw createBusinessError(
            'REWARD_FULFILLMENT_NOT_CONFIGURED',
            'This in-app reward is not ready for purchase yet'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 6. One-time / repeatable validation
        |--------------------------------------------------------------------------
        */

        if (
          reward.purchaseMode ===
          'ONE_TIME' &&
          parsedQuantity !== 1
        ) {
          throw createBusinessError(
            'INVALID_QUANTITY',
            'ONE_TIME rewards can only be purchased with quantity 1'
          );
        }

        const alreadyPurchasedQuantity =
          await getUserPurchasedQuantity({
            userId,
            rewardId,
            session,
          });

        /*
        |--------------------------------------------------------------------------
        | 7. One-time ownership protection
        |--------------------------------------------------------------------------
        |
        | For ONE_TIME rewards, an existing purchase takes precedence over
        | the generic per-user limit error.
        |
        |--------------------------------------------------------------------------
        */

        if (
        reward.purchaseMode === 'ONE_TIME' &&
        alreadyPurchasedQuantity > 0
        ) {
        throw createBusinessError(
            'ALREADY_OWNED',
            'This reward has already been purchased'
        );
        }

        /*
        |--------------------------------------------------------------------------
        | 8. Per-user limit
        |--------------------------------------------------------------------------
        */

        if (
        reward.maxPerUser !== null &&
        reward.maxPerUser !== undefined
        ) {
        const requestedTotal =
            alreadyPurchasedQuantity +
            parsedQuantity;

        if (
            requestedTotal >
            reward.maxPerUser
        ) {
            throw createBusinessError(
            'PURCHASE_LIMIT_REACHED',
            'Purchase limit reached for this reward'
            );
        }
        }

        /*
        |--------------------------------------------------------------------------
        | 9. Calculate authoritative price
        |--------------------------------------------------------------------------
        |
        | Client-supplied price is never read.
        |--------------------------------------------------------------------------
        */

        const roxUnitCost =
          Number(
            reward.roxCost
          );

        if (
          !Number.isSafeInteger(
            roxUnitCost
          ) ||
          roxUnitCost < 0
        ) {
          throw createBusinessError(
            'INVALID_REWARD',
            'Reward has an invalid ROX price'
          );
        }

        const totalRox =
          roxUnitCost *
          parsedQuantity;

        if (
          !Number.isSafeInteger(
            totalRox
          )
        ) {
          throw createBusinessError(
            'INVALID_REWARD',
            'Purchase amount exceeds supported limits'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 10. Atomically reserve stock
        |--------------------------------------------------------------------------
        |
        | For finite stock:
        |
        | stock >= quantity
        |        ↓
        | stock -= quantity
        |
        | For unlimited stock:
        | no stock update is required.
        |--------------------------------------------------------------------------
        */

        if (
          reward.unlimitedStock !== true
        ) {
          const stockUpdate =
            await RewardStore.updateOne(
              {
                _id:
                  reward._id,

                isActive: true,

                unlimitedStock:
                  false,

                stock: {
                  $gte:
                    parsedQuantity,
                },
              },
              {
                $inc: {
                  stock:
                    -parsedQuantity,
                },
              },
              {
                session,
              }
            );

          if (
            stockUpdate.modifiedCount !==
            1
          ) {
            throw createBusinessError(
              'REWARD_SOLD_OUT',
              'Reward is sold out or does not have enough stock'
            );
          }
        }

        /*
        |--------------------------------------------------------------------------
        | 11. Atomic ROX deduction
        |--------------------------------------------------------------------------
        |
        | User can only be updated when:
        |
        | roxBalance >= totalRox
        |
        | This prevents concurrent requests from driving the balance negative.
        |--------------------------------------------------------------------------
        */

        const updatedUser =
          await User.findOneAndUpdate(
            {
              _id: userId,

              roxBalance: {
                $gte:
                  totalRox,
              },
            },
            {
              $inc: {
                roxBalance:
                  -totalRox,
              },
            },
            {
              new: true,
              session,
            }
          );

        if (!updatedUser) {
          throw createBusinessError(
            'INSUFFICIENT_ROX',
            'Insufficient ROX balance'
          );
        }

        const newRoxBalance =
          Number(
            updatedUser.roxBalance
          );

        /*
        |--------------------------------------------------------------------------
        | 12. Create ROX ledger transaction
        |--------------------------------------------------------------------------
        */

        const ledgerIdempotencyKey =
          `reward_redemption:${finalIdempotencyKey}`;

        let roxTransaction;

        try {
          const createdTransactions =
            await RoxTransaction.create(
              [
                {
                  userId,

                  type:
                    'reward_redemption',

                  amount:
                    -totalRox,

                  sourceId:
                    reward._id,

                  sourceType:
                    'RewardStore',

                  balanceAfter:
                    newRoxBalance,

                  description:
                    `Reward Store purchase: ${reward.title}`,

                  idempotencyKey:
                    ledgerIdempotencyKey,
                },
              ],
              {
                session,
              }
            );

          roxTransaction =
            createdTransactions[0];
        } catch (error) {
          if (
            error?.code === 11000
          ) {
            throw createBusinessError(
              'DUPLICATE_PURCHASE',
              'Duplicate purchase detected'
            );
          }

          throw error;
        }

        /*
        |--------------------------------------------------------------------------
        | 13. Create permanent purchase record
        |--------------------------------------------------------------------------
        */

        const purchaseReference =
          `RWD-${crypto
            .randomBytes(10)
            .toString('hex')
            .toUpperCase()}`;

        const purchaseStatus =
          'PENDING';

        const fulfillmentStatus =
          'PENDING';

        const purchase =
          new RewardPurchase({
            userId,

            rewardId:
              reward._id,

            rewardTitle:
              reward.title,

            rewardSlug:
              reward.slug,

            rewardType:
              reward.type,

            rewardCategory:
              reward.category,

            quantity:
              parsedQuantity,

            roxUnitCost,

            roxPaid:
              totalRox,

            status:
              purchaseStatus,

            fulfillmentStatus,

            purchaseReference,

            idempotencyKey:
              finalIdempotencyKey,

            roxTransactionId:
              roxTransaction._id,

            /*
            |------------------------------------------------------------------
            | Future UserReward integration
            |------------------------------------------------------------------
            |
            | userRewardId intentionally unused for now.
            |
            | userRewardId: null,
            |
            */

            fulfillmentReference:
              null,

            failureReason:
              '',

            cancellationReason:
              '',

            refundReason:
              '',

            fulfilledAt:
              null,

            completedAt:
              null,

            failedAt:
              null,

            cancelledAt:
              null,

            refundedAt:
              null,
          });

        await purchase.save({
          session,
        });

        /*
        |--------------------------------------------------------------------------
        | 14. Link ledger to permanent purchase
        |--------------------------------------------------------------------------
        */

        roxTransaction.sourceId =
          purchase._id;

        roxTransaction.sourceType =
          'RewardPurchase';

        await roxTransaction.save({
          session,
        });

        /*
        |--------------------------------------------------------------------------
        | 15. Final result
        |--------------------------------------------------------------------------
        */

        result = {
          alreadyProcessed:
            false,

          purchase,

          newRoxBalance,

          message:
            'Reward purchase created successfully',
        };
      },
      {
        readConcern: {
          level: 'snapshot',
        },

        writeConcern: {
          w: 'majority',
        },

        maxCommitTimeMS:
          10000,
      }
    );

    return result;
  } finally {
    await session.endSession();
  }
};

/*
|--------------------------------------------------------------------------
| GET MY PURCHASES
|--------------------------------------------------------------------------
*/

export const getMyPurchases = async ({
  userId,
  page = 1,
  limit = 20,
  status,
}) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      userId
    )
  ) {
    throw createBusinessError(
      'INVALID_USER',
      'Invalid user ID'
    );
  }

  const parsedPage = Math.max(
    1,
    Number.parseInt(page, 10) || 1
  );

  const parsedLimit = Math.min(
    100,
    Math.max(
      1,
      Number.parseInt(limit, 10) || 20
    )
  );

  const skip =
    (parsedPage - 1) *
    parsedLimit;

  const query = {
    userId,
  };

  if (
    status !== undefined &&
    status !== ''
  ) {
    const allowedStatuses = [
      'PENDING',
      'PROCESSING',
      'FULFILLED',
      'COMPLETED',
      'FAILED',
      'CANCELLED',
      'REFUNDED',
    ];

    if (
      !allowedStatuses.includes(
        status
      )
    ) {
      throw createBusinessError(
        'INVALID_PURCHASE_STATUS',
        'Invalid purchase status'
      );
    }

    query.status = status;
  }

  const [
    purchases,
    total,
  ] = await Promise.all([
    RewardPurchase.find(query)
      .select(
        [
          'rewardId',
          'rewardTitle',
          'rewardSlug',
          'rewardType',
          'rewardCategory',
          'quantity',
          'roxUnitCost',
          'roxPaid',
          'status',
          'fulfillmentStatus',
          'purchaseReference',
          'fulfillmentReference',
          'createdAt',
          'updatedAt',
          'fulfilledAt',
          'completedAt',
          'failedAt',
          'cancelledAt',
          'refundedAt',
        ].join(' ')
      )
      .sort({
        createdAt: -1,
        _id: -1,
      })
      .skip(skip)
      .limit(parsedLimit)
      .lean(),

    RewardPurchase.countDocuments(
      query
    ),
  ]);

  const totalPages =
    Math.ceil(
      total / parsedLimit
    );

  return {
    purchases,
    pagination: {
      page: parsedPage,
      limit: parsedLimit,
      total,
      totalPages,
      hasNextPage:
        parsedPage < totalPages,
      hasPreviousPage:
        parsedPage > 1,
    },
  };
};

/*
|--------------------------------------------------------------------------
| GET MY REWARDS
|--------------------------------------------------------------------------
|
| Current implementation derives owned/acquired rewards from
| permanent RewardPurchase history.
|
| Failed / cancelled / refunded purchases are excluded.
|--------------------------------------------------------------------------
*/

export const getMyRewards = async ({
  userId,
  page = 1,
  limit = 20,
}) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      userId
    )
  ) {
    throw createBusinessError(
      'INVALID_USER',
      'Invalid user ID'
    );
  }

  const parsedPage = Math.max(
    1,
    Number.parseInt(page, 10) || 1
  );

  const parsedLimit = Math.min(
    100,
    Math.max(
      1,
      Number.parseInt(limit, 10) || 20
    )
  );

  const skip =
    (parsedPage - 1) *
    parsedLimit;

  /*
  |--------------------------------------------------------------------------
  | Only purchases that still represent ownership/acquisition
  |--------------------------------------------------------------------------
  */

  const ownershipStatuses = [
    'PENDING',
    'PROCESSING',
    'FULFILLED',
    'COMPLETED',
  ];

  /*
  |--------------------------------------------------------------------------
  | Aggregate one row per reward
  |--------------------------------------------------------------------------
  |
  | quantity is combined so repeatable purchases can later show:
  |
  | Streak Freeze × 3
  |
  |--------------------------------------------------------------------------
  */

  const pipeline = [
    {
      $match: {
        userId:
          new mongoose.Types.ObjectId(
            userId
          ),

        status: {
          $in:
            ownershipStatuses,
        },
      },
    },

    {
      $group: {
        _id: '$rewardId',

        rewardTitle: {
          $first: '$rewardTitle',
        },

        rewardSlug: {
          $first: '$rewardSlug',
        },

        rewardType: {
          $first: '$rewardType',
        },

        rewardCategory: {
          $first: '$rewardCategory',
        },

        quantity: {
          $sum: '$quantity',
        },

        totalRoxPaid: {
          $sum: '$roxPaid',
        },

        lastPurchaseAt: {
          $max: '$createdAt',
        },

        purchaseCount: {
          $sum: 1,
        },
      },
    },

    {
      $sort: {
        lastPurchaseAt: -1,
        _id: -1,
      },
    },

    {
      $facet: {
        rewards: [
          {
            $skip:
              skip,
          },

          {
            $limit:
              parsedLimit,
          },

          {
            $project: {
              _id: 0,

              rewardId: '$_id',

              title:
                '$rewardTitle',

              slug:
                '$rewardSlug',

              type:
                '$rewardType',

              category:
                '$rewardCategory',

              quantity: 1,

              totalRoxPaid: 1,

              purchaseCount: 1,

              lastPurchaseAt: 1,
            },
          },
        ],

        totalCount: [
          {
            $count: 'count',
          },
        ],
      },
    },
  ];

  const result =
    await RewardPurchase.aggregate(
      pipeline
    );

  const rewards =
    result[0]?.rewards || [];

  const total =
    result[0]?.totalCount?.[0]
      ?.count || 0;

  const totalPages =
    Math.ceil(
      total / parsedLimit
    );

  return {
    rewards,

    pagination: {
      page:
        parsedPage,

      limit:
        parsedLimit,

      total,

      totalPages,

      hasNextPage:
        parsedPage < totalPages,

      hasPreviousPage:
        parsedPage > 1,
    },
  };
};