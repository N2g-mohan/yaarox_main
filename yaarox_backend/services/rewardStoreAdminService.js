import RewardStore from '../models/RewardStore.js';

const REWARD_TYPE_CATEGORY_MAP = {
  IN_APP: [
    'PROFILE_CUSTOMIZATION',
    'CREATOR_BOOST',
    'CHALLENGE_ENTRY',
    'STREAK_FREEZE',
    'EXCLUSIVE_CONTENT',
  ],

  REAL_WORLD: [
    'EASY_REWARD',
    'VOUCHER',
    'PREMIUM_REWARD',
    'LIMITED_EDITION',
    'MERCHANDISE',
  ],
};

const normalizeString = (value) =>
  typeof value === 'string'
    ? value.trim()
    : value;

const isValidDateValue = (value) => {
  if (value === null || value === undefined || value === '') {
    return true;
  }

  const date = new Date(value);

  return !Number.isNaN(date.getTime());
};

const normalizeDate = (value) => {
  if (value === null || value === undefined || value === '') {
    return null;
  }

  return new Date(value);
};

const validateCreateRewardPayload = (payload = {}) => {
  const title = normalizeString(payload.title);
  const slug = normalizeString(payload.slug);
  const description =
    normalizeString(payload.description) || '';
  const image =
    normalizeString(payload.image) || '';

  const type = normalizeString(payload.type);
  const category = normalizeString(payload.category);

  /*
  |--------------------------------------------------------------------------
  | Required identity
  |--------------------------------------------------------------------------
  */

  if (!title || title.length < 2) {
    throw new Error(
      'Reward title must contain at least 2 characters'
    );
  }

  if (title.length > 150) {
    throw new Error(
      'Reward title cannot exceed 150 characters'
    );
  }

  if (!slug || slug.length < 2) {
    throw new Error(
      'Reward slug must contain at least 2 characters'
    );
  }

  if (slug.length > 180) {
    throw new Error(
      'Reward slug cannot exceed 180 characters'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Type
  |--------------------------------------------------------------------------
  */

  if (!['IN_APP', 'REAL_WORLD'].includes(type)) {
    throw new Error(
      'Invalid reward type'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Category
  |--------------------------------------------------------------------------
  */

  if (
    !Object.values(REWARD_TYPE_CATEGORY_MAP)
      .flat()
      .includes(category)
  ) {
    throw new Error(
      'Invalid reward category'
    );
  }

  const allowedCategories =
    REWARD_TYPE_CATEGORY_MAP[type];

  if (!allowedCategories.includes(category)) {
    throw new Error(
      `Category "${category}" is not valid for reward type "${type}"`
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Description / image
  |--------------------------------------------------------------------------
  */

  if (description.length > 2000) {
    throw new Error(
      'Reward description cannot exceed 2000 characters'
    );
  }

  if (image.length > 1000) {
    throw new Error(
      'Reward image URL cannot exceed 1000 characters'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | ROX price
  |--------------------------------------------------------------------------
  */

  const roxCost = Number(payload.roxCost);

  if (
    !Number.isSafeInteger(roxCost) ||
    roxCost < 0
  ) {
    throw new Error(
      'ROX cost must be a non-negative safe integer'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Availability
  |--------------------------------------------------------------------------
  */

  if (!isValidDateValue(payload.startsAt)) {
    throw new Error(
      'Invalid startsAt'
    );
  }

  if (!isValidDateValue(payload.endsAt)) {
    throw new Error(
      'Invalid endsAt'
    );
  }

  const startsAt =
    normalizeDate(payload.startsAt);

  const endsAt =
    normalizeDate(payload.endsAt);

  if (
    startsAt &&
    endsAt &&
    startsAt >= endsAt
  ) {
    throw new Error(
      'startsAt must be before endsAt'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Inventory
  |--------------------------------------------------------------------------
  */

  const unlimitedStock =
    payload.unlimitedStock === true;

  const stock =
    payload.stock === undefined ||
    payload.stock === null
      ? 0
      : Number(payload.stock);

  if (
    !Number.isSafeInteger(stock) ||
    stock < 0
  ) {
    throw new Error(
      'Stock must be a non-negative safe integer'
    );
  }

  if (
    payload.isLimited === true &&
    unlimitedStock === true
  ) {
    throw new Error(
      'Limited rewards cannot use unlimited stock'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Purchase mode
  |--------------------------------------------------------------------------
  */

  const purchaseMode =
    normalizeString(payload.purchaseMode) ||
    'ONE_TIME';

  if (
    !['ONE_TIME', 'REPEATABLE'].includes(
      purchaseMode
    )
  ) {
    throw new Error(
      'Invalid purchase mode'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Max per user
  |--------------------------------------------------------------------------
  */

  let maxPerUser = null;

  if (
    payload.maxPerUser !== null &&
    payload.maxPerUser !== undefined &&
    payload.maxPerUser !== ''
  ) {
    maxPerUser = Number(
      payload.maxPerUser
    );

    if (
      !Number.isSafeInteger(maxPerUser) ||
      maxPerUser < 1
    ) {
      throw new Error(
        'maxPerUser must be a positive safe integer'
      );
    }
  }

  /*
  |--------------------------------------------------------------------------
  | One-time consistency
  |--------------------------------------------------------------------------
  |
  | One-time rewards must never allow more than one purchase
  | for the same user.
  |
  | The purchase engine will still enforce this independently.
  |--------------------------------------------------------------------------
  */

  if (
    purchaseMode === 'ONE_TIME' &&
    maxPerUser !== null &&
    maxPerUser !== 1
  ) {
    throw new Error(
      'ONE_TIME rewards can only have maxPerUser = 1 or null'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Return normalized payload
  |--------------------------------------------------------------------------
  */

  return {
    title,
    slug: slug.toLowerCase(),
    description,
    image,
    type,
    category,
    roxCost,
    isActive:
      payload.isActive === true,

    isFeatured:
      payload.isFeatured === true,

    isLimited:
      payload.isLimited === true,

    startsAt,
    endsAt,

    stock,

    unlimitedStock,

    purchaseMode,

    maxPerUser,
  };
};

/*
|--------------------------------------------------------------------------
| CREATE REWARD
|--------------------------------------------------------------------------
*/

export const createReward = async ({
  payload,
  adminId,
}) => {
  if (!adminId) {
    throw new Error(
      'Admin ID is required'
    );
  }

  const data =
    validateCreateRewardPayload(
      payload
    );

  /*
  |--------------------------------------------------------------------------
  | Duplicate slug protection
  |--------------------------------------------------------------------------
  */

  const existingReward =
    await RewardStore.findOne({
      slug: data.slug,
    })
      .select('_id')
      .lean();

  if (existingReward) {
    const error = new Error(
      'A reward with this slug already exists'
    );

    error.code =
      'REWARD_SLUG_ALREADY_EXISTS';

    throw error;
  }

  /*
  |--------------------------------------------------------------------------
  | Create
  |--------------------------------------------------------------------------
  */

  try {
    const reward =
      await RewardStore.create({
        ...data,

        createdBy: adminId,
        updatedBy: adminId,
      });

    return reward;
  } catch (error) {
    /*
    |--------------------------------------------------------------------------
    | Unique slug race-condition protection
    |--------------------------------------------------------------------------
    */

    if (
      error?.code === 11000
    ) {
      const duplicateError =
        new Error(
          'A reward with this slug already exists'
        );

      duplicateError.code =
        'REWARD_SLUG_ALREADY_EXISTS';

      throw duplicateError;
    }

    throw error;
  }
};

/*
|--------------------------------------------------------------------------
| GET ADMIN REWARDS
|--------------------------------------------------------------------------
*/

export const getAdminRewards = async ({
  page = 1,
  limit = 20,
  type,
  category,
  isActive,
  isFeatured,
  isLimited,
  purchaseMode,
  search,
}) => {
  /*
  |--------------------------------------------------------------------------
  | Normalize pagination
  |--------------------------------------------------------------------------
  */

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
    (parsedPage - 1) * parsedLimit;

  /*
  |--------------------------------------------------------------------------
  | Query
  |--------------------------------------------------------------------------
  */

  const query = {};

  /*
  |--------------------------------------------------------------------------
  | Type
  |--------------------------------------------------------------------------
  */

  if (
    type !== undefined &&
    type !== ''
  ) {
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
    query.category = category;
  }

  /*
  |--------------------------------------------------------------------------
  | Boolean filters
  |--------------------------------------------------------------------------
  */

  if (
    isActive !== undefined &&
    isActive !== ''
  ) {
    if (
      isActive === true ||
      isActive === 'true'
    ) {
      query.isActive = true;
    } else if (
      isActive === false ||
      isActive === 'false'
    ) {
      query.isActive = false;
    }
  }

  if (
    isFeatured !== undefined &&
    isFeatured !== ''
  ) {
    if (
      isFeatured === true ||
      isFeatured === 'true'
    ) {
      query.isFeatured = true;
    } else if (
      isFeatured === false ||
      isFeatured === 'false'
    ) {
      query.isFeatured = false;
    }
  }

  if (
    isLimited !== undefined &&
    isLimited !== ''
  ) {
    if (
      isLimited === true ||
      isLimited === 'true'
    ) {
      query.isLimited = true;
    } else if (
      isLimited === false ||
      isLimited === 'false'
    ) {
      query.isLimited = false;
    }
  }

  /*
  |--------------------------------------------------------------------------
  | Purchase mode
  |--------------------------------------------------------------------------
  */

  if (
    purchaseMode !== undefined &&
    purchaseMode !== ''
  ) {
    query.purchaseMode = purchaseMode;
  }

  /*
  |--------------------------------------------------------------------------
  | Search
  |--------------------------------------------------------------------------
  |
  | Search only fields that are actually user-facing catalog identifiers.
  |--------------------------------------------------------------------------
  */

  if (
    typeof search === 'string' &&
    search.trim()
  ) {
    const safeSearch =
      search.trim();

    query.$or = [
      {
        title: {
          $regex: safeSearch,
          $options: 'i',
        },
      },
      {
        slug: {
          $regex: safeSearch,
          $options: 'i',
        },
      },
    ];
  }

  /*
  |--------------------------------------------------------------------------
  | Parallel database operations
  |--------------------------------------------------------------------------
  */

  const [
    rewards,
    total,
  ] = await Promise.all([
    RewardStore.find(query)
      .sort({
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

  const totalPages =
    Math.ceil(
      total / parsedLimit
    );

  return {
    rewards,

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

export const getAdminRewardById = async ({
  rewardId,
}) => {
  if (!rewardId) {
    throw new Error(
      'Reward ID is required'
    );
  }

  const reward =
    await RewardStore.findById(
      rewardId
    ).lean();

  if (!reward) {
    const error = new Error(
      'Reward not found'
    );

    error.code =
      'REWARD_NOT_FOUND';

    throw error;
  }

  return reward;
};

export const updateReward = async ({
  rewardId,
  payload = {},
  adminId,
}) => {
  if (!rewardId) {
    throw new Error('Reward ID is required');
  }

  if (!adminId) {
    throw new Error('Admin ID is required');
  }

  const reward =
    await RewardStore.findById(rewardId);

  if (!reward) {
    const error = new Error(
      'Reward not found'
    );

    error.code = 'REWARD_NOT_FOUND';

    throw error;
  }

  /*
  |--------------------------------------------------------------------------
  | Allowed update fields
  |--------------------------------------------------------------------------
  */

  const allowedFields = [
    'title',
    'description',
    'image',
    'type',
    'category',
    'roxCost',
    'isFeatured',
    'isLimited',
    'startsAt',
    'endsAt',
    'unlimitedStock',
    'purchaseMode',
    'maxPerUser',
  ];

  const updates = {};

  for (const field of allowedFields) {
    if (
      Object.prototype.hasOwnProperty.call(
        payload,
        field
      )
    ) {
      updates[field] = payload[field];
    }
  }

  /*
  |--------------------------------------------------------------------------
  | Do not allow stock through general update API
  |--------------------------------------------------------------------------
  */

  if (
    Object.prototype.hasOwnProperty.call(
      payload,
      'stock'
    )
  ) {
    throw new Error(
      'Stock must be updated through the stock management endpoint'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Normalize string values
  |--------------------------------------------------------------------------
  */

  if (
    updates.title !== undefined &&
    typeof updates.title === 'string'
  ) {
    updates.title =
      updates.title.trim();

    if (updates.title.length < 2) {
      throw new Error(
        'Reward title must contain at least 2 characters'
      );
    }

    if (updates.title.length > 150) {
      throw new Error(
        'Reward title cannot exceed 150 characters'
      );
    }
  }

  if (
    updates.description !== undefined &&
    typeof updates.description === 'string'
  ) {
    updates.description =
      updates.description.trim();

    if (updates.description.length > 2000) {
      throw new Error(
        'Reward description cannot exceed 2000 characters'
      );
    }
  }

  if (
    updates.image !== undefined &&
    typeof updates.image === 'string'
  ) {
    updates.image =
      updates.image.trim();
  }

  /*
  |--------------------------------------------------------------------------
  | Type / category compatibility
  |--------------------------------------------------------------------------
  */

  const finalType =
    updates.type !== undefined
      ? updates.type
      : reward.type;

  const finalCategory =
    updates.category !== undefined
      ? updates.category
      : reward.category;

  const categoryMap = {
    IN_APP: [
      'PROFILE_CUSTOMIZATION',
      'CREATOR_BOOST',
      'CHALLENGE_ENTRY',
      'STREAK_FREEZE',
      'EXCLUSIVE_CONTENT',
    ],

    REAL_WORLD: [
      'EASY_REWARD',
      'VOUCHER',
      'PREMIUM_REWARD',
      'LIMITED_EDITION',
      'MERCHANDISE',
    ],
  };

  if (
    !Object.prototype.hasOwnProperty.call(
      categoryMap,
      finalType
    )
  ) {
    throw new Error(
      'Invalid reward type'
    );
  }

  if (
    !categoryMap[finalType].includes(
      finalCategory
    )
  ) {
    throw new Error(
      `Category "${finalCategory}" is not valid for reward type "${finalType}"`
    );
  }

  /*
  |--------------------------------------------------------------------------
  | ROX cost
  |--------------------------------------------------------------------------
  */

  if (
    updates.roxCost !== undefined
  ) {
    const roxCost =
      Number(updates.roxCost);

    if (
      !Number.isSafeInteger(roxCost) ||
      roxCost < 0
    ) {
      throw new Error(
        'ROX cost must be a non-negative safe integer'
      );
    }

    updates.roxCost = roxCost;
  }

  /*
  |--------------------------------------------------------------------------
  | Dates
  |--------------------------------------------------------------------------
  */

  if (
    updates.startsAt !== undefined
  ) {
    if (
      updates.startsAt === null ||
      updates.startsAt === ''
    ) {
      updates.startsAt = null;
    } else {
      const date =
        new Date(updates.startsAt);

      if (Number.isNaN(date.getTime())) {
        throw new Error(
          'Invalid startsAt'
        );
      }

      updates.startsAt = date;
    }
  }

  if (
    updates.endsAt !== undefined
  ) {
    if (
      updates.endsAt === null ||
      updates.endsAt === ''
    ) {
      updates.endsAt = null;
    } else {
      const date =
        new Date(updates.endsAt);

      if (Number.isNaN(date.getTime())) {
        throw new Error(
          'Invalid endsAt'
        );
      }

      updates.endsAt = date;
    }
  }

  const finalStartsAt =
    updates.startsAt !== undefined
      ? updates.startsAt
      : reward.startsAt;

  const finalEndsAt =
    updates.endsAt !== undefined
      ? updates.endsAt
      : reward.endsAt;

  if (
    finalStartsAt &&
    finalEndsAt &&
    finalStartsAt >= finalEndsAt
  ) {
    throw new Error(
      'startsAt must be before endsAt'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Limited / unlimited consistency
  |--------------------------------------------------------------------------
  */

  const finalIsLimited =
    updates.isLimited !== undefined
      ? updates.isLimited
      : reward.isLimited;

  const finalUnlimitedStock =
    updates.unlimitedStock !== undefined
      ? updates.unlimitedStock
      : reward.unlimitedStock;

  if (
    finalIsLimited === true &&
    finalUnlimitedStock === true
  ) {
    throw new Error(
      'Limited rewards cannot use unlimited stock'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Purchase mode
  |--------------------------------------------------------------------------
  */

  const finalPurchaseMode =
    updates.purchaseMode !== undefined
      ? updates.purchaseMode
      : reward.purchaseMode;

  if (
    ![
      'ONE_TIME',
      'REPEATABLE',
    ].includes(finalPurchaseMode)
  ) {
    throw new Error(
      'Invalid purchase mode'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | maxPerUser
  |--------------------------------------------------------------------------
  */

  if (
    updates.maxPerUser !== undefined
  ) {
    if (
      updates.maxPerUser === null ||
      updates.maxPerUser === ''
    ) {
      updates.maxPerUser = null;
    } else {
      const maxPerUser =
        Number(updates.maxPerUser);

      if (
        !Number.isSafeInteger(maxPerUser) ||
        maxPerUser < 1
      ) {
        throw new Error(
          'maxPerUser must be a positive safe integer'
        );
      }

      updates.maxPerUser =
        maxPerUser;
    }
  }

  const finalMaxPerUser =
    updates.maxPerUser !== undefined
      ? updates.maxPerUser
      : reward.maxPerUser;

  if (
    finalPurchaseMode === 'ONE_TIME' &&
    finalMaxPerUser !== null &&
    finalMaxPerUser !== 1
  ) {
    throw new Error(
      'ONE_TIME rewards can only have maxPerUser = 1 or null'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Apply update
  |--------------------------------------------------------------------------
  */

  Object.assign(
    reward,
    updates
  );

  reward.updatedBy =
    adminId;

  await reward.save();

  return reward;
};

export const activateReward = async ({
  rewardId,
  adminId,
}) => {
  if (!rewardId) {
    throw new Error('Reward ID is required');
  }

  if (!adminId) {
    throw new Error('Admin ID is required');
  }

  const reward =
    await RewardStore.findById(
      rewardId
    );

  if (!reward) {
    const error = new Error(
      'Reward not found'
    );

    error.code =
      'REWARD_NOT_FOUND';

    throw error;
  }

  if (reward.isActive === true) {
    return {
      reward,
      alreadyActive: true,
    };
  }

  reward.isActive = true;
  reward.updatedBy = adminId;

  await reward.save();

  return {
    reward,
    alreadyActive: false,
  };
};

/*
|--------------------------------------------------------------------------
| DEACTIVATE REWARD
|--------------------------------------------------------------------------
*/

export const deactivateReward = async ({
  rewardId,
  adminId,
}) => {
  if (!rewardId) {
    throw new Error('Reward ID is required');
  }

  if (!adminId) {
    throw new Error('Admin ID is required');
  }

  const reward =
    await RewardStore.findById(
      rewardId
    );

  if (!reward) {
    const error = new Error(
      'Reward not found'
    );

    error.code =
      'REWARD_NOT_FOUND';

    throw error;
  }

  if (reward.isActive === false) {
    return {
      reward,
      alreadyInactive: true,
    };
  }

  reward.isActive = false;
  reward.updatedBy = adminId;

  await reward.save();

  return {
    reward,
    alreadyInactive: false,
  };
};

export const updateRewardStock = async ({
  rewardId,
  stock,
  adminId,
}) => {
  if (!rewardId) {
    throw new Error('Reward ID is required');
  }

  if (!adminId) {
    throw new Error('Admin ID is required');
  }

  /*
  |--------------------------------------------------------------------------
  | Validate stock
  |--------------------------------------------------------------------------
  */

  const parsedStock = Number(stock);

  if (
    !Number.isSafeInteger(parsedStock) ||
    parsedStock < 0
  ) {
    throw new Error(
      'Stock must be a non-negative safe integer'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Find reward
  |--------------------------------------------------------------------------
  */

  const reward =
    await RewardStore.findById(rewardId);

  if (!reward) {
    const error = new Error(
      'Reward not found'
    );

    error.code =
      'REWARD_NOT_FOUND';

    throw error;
  }

  /*
  |--------------------------------------------------------------------------
  | Stock is meaningful only for finite-stock rewards
  |--------------------------------------------------------------------------
  */

  if (reward.unlimitedStock === true) {
    throw new Error(
      'Cannot update stock while unlimitedStock is enabled'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Update stock
  |--------------------------------------------------------------------------
  */

  reward.stock = parsedStock;
  reward.updatedBy = adminId;

  await reward.save();

  return reward;
};