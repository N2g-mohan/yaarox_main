import mongoose from 'mongoose';
import RewardStore from '../models/RewardStore.js';

/*
|--------------------------------------------------------------------------
| Constants
|--------------------------------------------------------------------------
*/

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

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const parseBooleanQuery = (
  value
) => {
  if (
    value === undefined ||
    value === null ||
    value === ''
  ) {
    return null;
  }

  if (value === 'true' || value === true) {
    return true;
  }

  if (value === 'false' || value === false) {
    return false;
  }

  return null;
};

const buildUserRewardQuery = ({
  type,
  category,
  featured,
  limited,
  search,
}) => {
  const now = new Date();

  const query = {
    /*
    |--------------------------------------------------------------------------
    | Only active rewards
    |--------------------------------------------------------------------------
    */

    isActive: true,

    /*
    |--------------------------------------------------------------------------
    | Currently available time window
    |--------------------------------------------------------------------------
    |
    | startsAt null OR startsAt <= now
    | endsAt null OR endsAt >= now
    |--------------------------------------------------------------------------
    */

    $and: [
      {
        $or: [
          {
            startsAt: null,
          },
          {
            startsAt: {
              $lte: now,
            },
          },
        ],
      },
      {
        $or: [
          {
            endsAt: null,
          },
          {
            endsAt: {
              $gte: now,
            },
          },
        ],
      },
    ],
  };

  /*
  |--------------------------------------------------------------------------
  | Type
  |--------------------------------------------------------------------------
  */

  if (
    type !== undefined &&
    type !== ''
  ) {
    if (
      !REWARD_TYPES.includes(type)
    ) {
      const error = new Error(
        'Invalid reward type'
      );

      error.code =
        'INVALID_REWARD_TYPE';

      throw error;
    }

    query.type = type;
  }

  /*
  |--------------------------------------------------------------------------
  | Category
  |--------------------------------------------------------------------------
  */

  if (
    category !== undefined &&
    category !== ''
  ) {
    if (
      !REWARD_CATEGORIES.includes(
        category
      )
    ) {
      const error = new Error(
        'Invalid reward category'
      );

      error.code =
        'INVALID_REWARD_CATEGORY';

      throw error;
    }

    query.category = category;
  }

  /*
  |--------------------------------------------------------------------------
  | Featured
  |--------------------------------------------------------------------------
  */

  const featuredValue =
    parseBooleanQuery(
      featured
    );

  if (
    featured !== undefined &&
    featuredValue === null
  ) {
    const error = new Error(
      'featured must be true or false'
    );

    error.code =
      'INVALID_FEATURED_FILTER';

    throw error;
  }

  if (
    featuredValue !== null
  ) {
    query.isFeatured =
      featuredValue;
  }

  /*
  |--------------------------------------------------------------------------
  | Limited
  |--------------------------------------------------------------------------
  */

  const limitedValue =
    parseBooleanQuery(
      limited
    );

  if (
    limited !== undefined &&
    limitedValue === null
  ) {
    const error = new Error(
      'limited must be true or false'
    );

    error.code =
      'INVALID_LIMITED_FILTER';

    throw error;
  }

  if (
    limitedValue !== null
  ) {
    query.isLimited =
      limitedValue;
  }

  /*
  |--------------------------------------------------------------------------
  | Search
  |--------------------------------------------------------------------------
  */

  if (
    typeof search === 'string' &&
    search.trim()
  ) {
    const searchTerm =
      search.trim();

    query.$or = [
      {
        title: {
          $regex: searchTerm,
          $options: 'i',
        },
      },
      {
        slug: {
          $regex: searchTerm,
          $options: 'i',
        },
      },
    ];
  }

  return query;
};

/*
|--------------------------------------------------------------------------
| GET USER REWARD CATALOG
|--------------------------------------------------------------------------
*/

export const getUserRewards =
  async ({
    page = 1,
    limit = 20,
    type,
    category,
    featured,
    limited,
    search,
  }) => {
    /*
    |--------------------------------------------------------------------------
    | Pagination
    |--------------------------------------------------------------------------
    */

    const parsedPage =
      Math.max(
        1,
        Number.parseInt(
          page,
          10
        ) || 1
      );

    const parsedLimit =
      Math.min(
        100,
        Math.max(
          1,
          Number.parseInt(
            limit,
            10
          ) || 20
        )
      );

    const skip =
      (parsedPage - 1) *
      parsedLimit;

    /*
    |--------------------------------------------------------------------------
    | Build query
    |--------------------------------------------------------------------------
    */

    const query =
      buildUserRewardQuery({
        type,
        category,
        featured,
        limited,
        search,
      });

    /*
    |--------------------------------------------------------------------------
    | Fetch
    |--------------------------------------------------------------------------
    */

    const [
      rewards,
      total,
    ] = await Promise.all([
      RewardStore.find(query)
        .select(
          [
            'title',
            'slug',
            'description',
            'image',
            'type',
            'category',
            'roxCost',
            'isFeatured',
            'isLimited',
            'startsAt',
            'endsAt',
            'stock',
            'unlimitedStock',
            'purchaseMode',
            'maxPerUser',
          ].join(' ')
        )
        .sort({
          isFeatured: -1,
          isLimited: -1,
          createdAt: -1,
          _id: -1,
        })
        .skip(skip)
        .limit(parsedLimit)
        .lean(),

      RewardStore.countDocuments(
        query
      ),
    ]);

    /*
    |--------------------------------------------------------------------------
    | Consumer-safe response data
    |--------------------------------------------------------------------------
    */

    const formattedRewards =
      rewards.map(
        (reward) => {
          const soldOut =
            reward.unlimitedStock !==
              true &&
            reward.stock <= 0;

          const available =
            !soldOut;

          return {
            rewardId:
              reward._id,

            title:
              reward.title,

            slug:
              reward.slug,

            description:
              reward.description,

            image:
              reward.image,

            type:
              reward.type,

            category:
              reward.category,

            roxCost:
              reward.roxCost,

            isFeatured:
              reward.isFeatured,

            isLimited:
              reward.isLimited,

            startsAt:
              reward.startsAt,

            endsAt:
              reward.endsAt,

            stock:
              reward.unlimitedStock
                ? null
                : reward.stock,

            unlimitedStock:
              reward.unlimitedStock,

            purchaseMode:
              reward.purchaseMode,

            maxPerUser:
              reward.maxPerUser,

            soldOut,

            available,
          };
        }
      );

    const totalPages =
      Math.ceil(
        total / parsedLimit
      );

    return {
      rewards:
        formattedRewards,

      pagination: {
        page:
          parsedPage,

        limit:
          parsedLimit,

        total,

        totalPages,

        hasNextPage:
          parsedPage <
          totalPages,

        hasPreviousPage:
          parsedPage > 1,
      },
    };
  };

  /*
|--------------------------------------------------------------------------
| GET USER REWARD BY ID
|--------------------------------------------------------------------------
*/

export const getUserRewardById =
  async ({
    rewardId,
  }) => {
    if (
      !mongoose.Types.ObjectId.isValid(
        rewardId
      )
    ) {
      const error = new Error(
        'Invalid reward ID'
      );

      error.code =
        'INVALID_REWARD';

      throw error;
    }

    const now =
      new Date();

    const reward =
      await RewardStore.findOne({
        _id: rewardId,

        isActive: true,

        $and: [
          {
            $or: [
              {
                startsAt: null,
              },
              {
                startsAt: {
                  $lte: now,
                },
              },
            ],
          },
          {
            $or: [
              {
                endsAt: null,
              },
              {
                endsAt: {
                  $gte: now,
                },
              },
            ],
          },
        ],
      })
        .select(
          [
            'title',
            'slug',
            'description',
            'image',
            'type',
            'category',
            'roxCost',
            'isFeatured',
            'isLimited',
            'startsAt',
            'endsAt',
            'stock',
            'unlimitedStock',
            'purchaseMode',
            'maxPerUser',
          ].join(' ')
        )
        .lean();

    if (!reward) {
      const error = new Error(
        'Reward not found or unavailable'
      );

      error.code =
        'REWARD_NOT_AVAILABLE';

      throw error;
    }

    const soldOut =
      reward.unlimitedStock !==
        true &&
      reward.stock <= 0;

    return {
      rewardId:
        reward._id,

      title:
        reward.title,

      slug:
        reward.slug,

      description:
        reward.description,

      image:
        reward.image,

      type:
        reward.type,

      category:
        reward.category,

      roxCost:
        reward.roxCost,

      isFeatured:
        reward.isFeatured,

      isLimited:
        reward.isLimited,

      startsAt:
        reward.startsAt,

      endsAt:
        reward.endsAt,

      stock:
        reward.unlimitedStock
          ? null
          : reward.stock,

      unlimitedStock:
        reward.unlimitedStock,

      purchaseMode:
        reward.purchaseMode,

      maxPerUser:
        reward.maxPerUser,

      soldOut,

      available:
        !soldOut,
    };
  };