import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';

const ALLOWED_TASK_TYPES = [
  'PROFILE_NAME',
  'PROFILE_BIO',
  'PROFILE_PHOTO',
  'CREATE_POST',
  'CREATE_REEL',
  'LIKE_CONTENT',
  'COMMENT_CONTENT',
  'SHARE_CONTENT',
  'SAVE_CONTENT',
  'FOLLOW_USERS',
  'GAIN_FOLLOWERS',
  'QUIZ_COMPLETE',
  'QUIZ_SCORE',
  'LEARNING_COMPLETE',
  'DAILY_CHECKIN',
  'STREAK',
  'BATTLE_PARTICIPATION',
  'BATTLE_WIN',
  'TEAM_JOIN',
  'TEAM_CONTRIBUTION',
];

const ALLOWED_DIFFICULTIES = [
  'easy',
  'medium',
  'hard',
  'expert',
];

const ALLOWED_DURATION_UNITS = [
  'hours',
  'days',
  'weeks',
  'monthly',
];

const ALLOWED_CATEGORIES = [
  'tech_coding',
  'reels_video',
  'quiz_knowledge',
  'social',
  'battle',
  'team',
  'learn',
  'daily',
];

const normalizeString = (value) =>
  typeof value === 'string' ? value.trim() : value;

const validateObjectId = (id) =>
  mongoose.Types.ObjectId.isValid(id);

const validateTask = (task, index) => {
  if (!task || typeof task !== 'object') {
    throw new Error(`Task ${index + 1} is invalid`);
  }

  const type = normalizeString(task.type);

  if (!ALLOWED_TASK_TYPES.includes(type)) {
    throw new Error(
      `Task ${index + 1}: unsupported task type "${type}"`
    );
  }

  const title = normalizeString(task.title);

  if (!title) {
    throw new Error(
      `Task ${index + 1}: title is required`
    );
  }

  const target = Number(task.target);

  if (!Number.isFinite(target) || target <= 0) {
    throw new Error(
      `Task ${index + 1}: target must be greater than 0`
    );
  }

  const roxReward = Number(task.roxReward ?? 0);
  const xpReward = Number(task.xpReward ?? 0);

  if (
    !Number.isFinite(roxReward) ||
    roxReward < 0
  ) {
    throw new Error(
      `Task ${index + 1}: invalid ROX reward`
    );
  }

  if (
    !Number.isFinite(xpReward) ||
    xpReward < 0
  ) {
    throw new Error(
      `Task ${index + 1}: invalid XP reward`
    );
  }

  return {
    type,
    title,
    description:
      normalizeString(task.description) || '',
    target,
    unit:
      normalizeString(task.unit) || 'count',
    verificationRule:
      normalizeString(task.verificationRule) || '',
    roxReward,
    xpReward,
    isRequired:
      task.isRequired !== false,
    order: Number(task.order),
  };
};

const validateMissionPayload = (payload) => {
  const title = normalizeString(payload.title);
  const category = normalizeString(payload.category);

  if (!title || title.length < 3) {
    throw new Error(
      'Mission title must contain at least 3 characters'
    );
  }

  if (title.length > 150) {
    throw new Error(
      'Mission title cannot exceed 150 characters'
    );
  }

  if (!ALLOWED_CATEGORIES.includes(category)) {
    throw new Error(
      `Invalid challenge category "${category}"`
    );
  }

  const difficulty =
    normalizeString(payload.difficulty) || 'easy';

  if (!ALLOWED_DIFFICULTIES.includes(difficulty)) {
    throw new Error('Invalid difficulty');
  }

  const duration = Number(payload.duration);

  if (!Number.isFinite(duration) || duration <= 0) {
    throw new Error(
      'Duration must be greater than 0'
    );
  }

  const durationUnit =
    normalizeString(payload.durationUnit) || 'days';

  if (!ALLOWED_DURATION_UNITS.includes(durationUnit)) {
    throw new Error('Invalid duration unit');
  }

  if (
    !Array.isArray(payload.tasks) ||
    payload.tasks.length === 0
  ) {
    throw new Error(
      'At least one mission task is required'
    );
  }

  if (payload.tasks.length > 50) {
    throw new Error(
      'A mission cannot contain more than 50 tasks'
    );
  }

  const tasks = payload.tasks.map(validateTask);

  const orders = tasks.map((task) => task.order);

  if (
    orders.some(
      (order) =>
        !Number.isInteger(order) || order <= 0
    )
  ) {
    throw new Error(
      'Every task must have a positive integer order'
    );
  }

  if (new Set(orders).size !== orders.length) {
    throw new Error(
      'Task order values must be unique'
    );
  }

  if (!tasks.some((task) => task.isRequired)) {
    throw new Error(
      'At least one task must be required'
    );
  }

  return {
    title,
    category,
    description:
      normalizeString(payload.description) || '',
    difficulty,
    duration,
    durationUnit,
    startAt: payload.startAt
      ? new Date(payload.startAt)
      : null,
    endAt: payload.endAt
      ? new Date(payload.endAt)
      : null,
    image:
      normalizeString(payload.image) || '',
    isFeatured:
      payload.isFeatured === true,
    tasks,
  };
};

export const createAdminMission = async ({
  payload,
  adminId,
}) => {
  const data = validateMissionPayload(payload);

  if (!validateObjectId(adminId)) {
    throw new Error('Invalid admin ID');
  }

  if (
    data.startAt &&
    Number.isNaN(data.startAt.getTime())
  ) {
    throw new Error('Invalid startAt');
  }

  if (
    data.endAt &&
    Number.isNaN(data.endAt.getTime())
  ) {
    throw new Error('Invalid endAt');
  }

  if (
    data.startAt &&
    data.endAt &&
    data.startAt >= data.endAt
  ) {
    throw new Error(
      'startAt must be before endAt'
    );
  }

  const totalRoxReward = data.tasks.reduce(
    (sum, task) => sum + task.roxReward,
    0
  );

  const totalXpReward = data.tasks.reduce(
    (sum, task) => sum + task.xpReward,
    0
  );

  const session =
    await mongoose.startSession();

  try {
    let result;

    await session.withTransaction(
      async () => {
        const challenge =
          await ChallengeTemplate.create(
            [
              {
                title: data.title,
                category: data.category,
                description: data.description,
                difficulty: data.difficulty,

                // Admin Controlled Mission
                type: 'fixed',

                status: 'draft',

                duration: data.duration,
                durationUnit: data.durationUnit,

                taskMode: 'single',

                startAt: data.startAt,
                endAt: data.endAt,

                totalRoxReward,
                totalXpReward,

                image: data.image,
                isFeatured: data.isFeatured,

                createdBy: adminId,
              },
            ],
            { session }
          );

        const challengeId =
          challenge[0]._id;

        const taskDocuments =
          data.tasks.map((task) => ({
            challengeId,

            type: task.type,
            title: task.title,
            description: task.description,

            target: task.target,
            unit: task.unit,

            verificationRule:
              task.verificationRule,

            roxReward: task.roxReward,
            xpReward: task.xpReward,

            isRequired: task.isRequired,
            order: task.order,

            isActive: true,
          }));

        const tasks =
          await ChallengeTask.insertMany(
            taskDocuments,
            { session }
          );

        result = {
          challenge: challenge[0],
          tasks,
        };
      },
      {
        readConcern: {
          level: 'snapshot',
        },
        writeConcern: {
          w: 'majority',
        },
        maxCommitTimeMS: 10000,
      }
    );

    return result;
  } finally {
    await session.endSession();
  }
};

export const publishAdminMission = async ({
  challengeId,
}) => {
  if (!validateObjectId(challengeId)) {
    throw new Error(
      'Invalid challenge ID'
    );
  }

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    );

  if (!challenge) {
    throw new Error(
      'Challenge mission not found'
    );
  }

  if (challenge.type !== 'fixed') {
    throw new Error(
      'Only fixed admin-controlled missions can be published here'
    );
  }

  if (
    !['draft', 'published'].includes(
      challenge.status
    )
  ) {
    throw new Error(
      `Mission cannot be published from status "${challenge.status}"`
    );
  }

  const tasks =
    await ChallengeTask.find({
      challengeId,
      isActive: true,
    }).lean();

  if (!tasks.length) {
    throw new Error(
      'Mission must contain at least one active task'
    );
  }

  const requiredTasks =
    tasks.filter(
      (task) => task.isRequired === true
    );

  if (!requiredTasks.length) {
    throw new Error(
      'Mission must contain at least one required task'
    );
  }

  const totalRoxReward =
    tasks.reduce(
      (sum, task) =>
        sum + Number(task.roxReward || 0),
      0
    );

  const totalXpReward =
    tasks.reduce(
      (sum, task) =>
        sum + Number(task.xpReward || 0),
      0
    );

  challenge.totalRoxReward =
    totalRoxReward;

  challenge.totalXpReward =
    totalXpReward;

  challenge.status = 'published';

  await challenge.save();

  return {
    challenge,
    tasks,
  };
};

export const unpublishAdminMission = async ({
  challengeId,
}) => {
  if (!validateObjectId(challengeId)) {
    throw new Error(
      'Invalid challenge ID'
    );
  }

  const challenge =
    await ChallengeTemplate.findById(
      challengeId
    );

  if (!challenge) {
    throw new Error(
      'Challenge mission not found'
    );
  }

  if (
    !['published'].includes(
      challenge.status
    )
  ) {
    throw new Error(
      `Only published missions can be unpublished`
    );
  }

  const participants =
    await mongoose.model('UserChallenge')
      .countDocuments({
        challengeId,
      });

  if (participants > 0) {
    throw new Error(
      'Mission already has participants and cannot be unpublished'
    );
  }

  challenge.status = 'draft';

  await challenge.save();

  return challenge;
};