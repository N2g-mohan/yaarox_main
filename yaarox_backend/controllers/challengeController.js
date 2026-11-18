import mongoose from 'mongoose';
import { verifyChallengeTask } from '../services/challengeVerificationService.js';
import ChallengeTemplate from '../models/ChallengeTemplate.js';
import ChallengeTask from '../models/ChallengeTask.js';
import ChallengeCategoryMeta from '../models/ChallengeCategoryMeta.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import User from '../models/User.js';
import { issueTaskReward } from '../services/rewardEngineService.js';

import { sendSuccess, sendError } from '../utils/response.js';

import {
  getApplicablePersonalizedMissions,
} from '../services/personalizedMissionService.js';

import {
  syncSevenDayDailyProgress,
} from '../services/challengeDailyProgressService.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import {
  calculateMonthlyWindow,
  getMonthlyCurrentDay,
  ensureMonthlyDailyTasks,
  syncMonthlyDailyProgress,
} from '../services/monthlyChallengeDailyProgressService.js';

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const getUserId = (req) => {
  return req.user?._id || req.user?.id;
};

const isValidObjectId = (id) => {
  return /^[0-9a-fA-F]{24}$/.test(String(id));
};

const filterPersonalizedTasks = async ({
  userId,
  challenge,
  tasks,
}) => {
  if (challenge.type !== 'personalized') {
    return tasks;
  }

  const missions =
    await getApplicablePersonalizedMissions(userId);

  const applicableTypes = new Set(
    missions.map((mission) => mission.type)
  );

  return tasks.filter((task) =>
    applicableTypes.has(task.type)
  );
};

/*
|--------------------------------------------------------------------------
| 1. GET CHALLENGE OVERVIEW
|--------------------------------------------------------------------------
*/

export const getChallengeOverview = async (req, res) => {
  try {
    const userId = getUserId(req);

    if (!userId) {
      return sendError(res, 'Authentication required', 401);
    }

    const user = await User.findById(userId).select(
      'username profilePicture roxBalance xp level badges'
    );

    if (!user) {
      return sendError(res, 'User not found', 404);
    }

    const challenges = await ChallengeTemplate.find({
      status: { $in: ['published', 'active'] },
    })
      .sort({ createdAt: -1 })
      .lean();

    const userChallenges = await UserChallenge.find({
      userId,
    })
      .select(
        'challengeId status joinedAt expiresAt completedAt totalRoxEarned totalXpEarned completedTaskCount totalTaskCount'
      )
      .lean();

    const joinedMap = new Map(
      userChallenges.map((item) => [
        item.challengeId.toString(),
        item,
      ])
    );

    const formattedChallenges = challenges.map((challenge) => {
      const userChallenge = joinedMap.get(
        challenge._id.toString()
      );

      return {
        challengeId: challenge._id,
        title: challenge.title,
        category: challenge.category,
        description: challenge.description,
        difficulty: challenge.difficulty,
        type: challenge.type,
        status: challenge.status,
        duration: challenge.duration,
        durationUnit: challenge.durationUnit,
        startAt: challenge.startAt,
        endAt: challenge.endAt,
        image: challenge.image,
        totalRoxReward: challenge.totalRoxReward,
        totalXpReward: challenge.totalXpReward,
        isFeatured: challenge.isFeatured,

        isJoined: !!userChallenge,

        userStatus: userChallenge?.status || null,

        completedTaskCount:
          userChallenge?.completedTaskCount || 0,

        totalTaskCount:
          userChallenge?.totalTaskCount || 0,
      };
    });

    return sendSuccess(
      res,
      'Challenge overview retrieved successfully',
      {
        user: {
          userId: user._id,
          username: user.username,
          profilePicture: user.profilePicture,
          roxBalance: user.roxBalance || 0,
          xp: user.xp || 0,
          level: user.level || 0,
          badges: user.badges || [],
        },

        challenges: formattedChallenges,
      }
    );
  } catch (error) {
    console.error(
      'getChallengeOverview error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve challenge overview',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| GET PERSONALIZED MISSION
|--------------------------------------------------------------------------
*/

export const getPersonalizedMission = async (
  req,
  res
) => {
  try {
    const userId = getUserId(req);

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const missions =
      await getApplicablePersonalizedMissions(
        userId
      );

    return sendSuccess(
      res,
      'Personalized missions retrieved successfully',
      {
        userId,
        missions,
        count: missions.length,
      }
    );
  } catch (error) {
    console.error(
      'getPersonalizedMission error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve personalized missions',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 2. GET CHALLENGE CATEGORIES
|--------------------------------------------------------------------------
| Public
|--------------------------------------------------------------------------
*/

export const getChallengeCategories = async (req, res) => {
  try {
    const categories = await ChallengeCategoryMeta.find({
      isActive: true,
    })
      .sort({ order: 1 })
      .lean();

    const counts = await ChallengeTemplate.aggregate([
      {
        $match: {
          status: {
            $in: ['published', 'active'],
          },
        },
      },

      {
        $group: {
          _id: '$category',
          count: {
            $sum: 1,
          },
        },
      },
    ]);

    const countMap = {};

    counts.forEach((item) => {
      countMap[item._id] = item.count;
    });

    const result = categories.map((category) => ({
      id: category.id,
      title: category.title,
      tagline: category.tagline,
      subtitle: category.subtitle,

      participants:
        category.participants || '0',

      challengesCount:
        countMap[category.id] || 0,

      rating:
        category.rating || null,

      primaryColorHex:
        category.primaryColorHex,

      secondaryColorHex:
        category.secondaryColorHex,

      badgeBgColorHex:
        category.badgeBgColorHex,

      categoryIconName:
        category.categoryIconName,

      heroType:
        category.heroType,
    }));

    return sendSuccess(
      res,
      'Challenge categories retrieved successfully',
      result
    );
  } catch (error) {
    console.error(
      'getChallengeCategories error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve challenge categories',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 3. GET SINGLE CATEGORY DETAIL
|--------------------------------------------------------------------------
| Public
|--------------------------------------------------------------------------
*/

export const getCategoryDetail = async (req, res) => {
  try {
    const { categoryId } = req.params;

    if (!categoryId) {
      return sendError(
        res,
        'Category ID is required',
        400
      );
    }

    const category =
      await ChallengeCategoryMeta.findOne({
        id: categoryId,
        isActive: true,
      }).lean();

    if (!category) {
      return sendError(
        res,
        'Challenge category not found',
        404
      );
    }

    const challenges =
      await ChallengeTemplate.find({
        category: categoryId,

        status: {
          $in: ['published', 'active'],
        },
      })
        .sort({
          isFeatured: -1,
          createdAt: -1,
        })
        .lean();

    const formattedChallenges =
      challenges.map((challenge) => ({
        challengeId: challenge._id,
        title: challenge.title,
        category: challenge.category,
        description: challenge.description,
        difficulty: challenge.difficulty,
        type: challenge.type,
        status: challenge.status,

        duration: challenge.duration,
        durationUnit:
          challenge.durationUnit,

        startAt: challenge.startAt,
        endAt: challenge.endAt,

        image: challenge.image,

        totalRoxReward:
          challenge.totalRoxReward,

        totalXpReward:
          challenge.totalXpReward,

        isFeatured:
          challenge.isFeatured,
      }));

    return sendSuccess(
      res,
      'Challenge category retrieved successfully',
      {
        category: {
          id: category.id,
          title: category.title,
          tagline: category.tagline,
          subtitle: category.subtitle,
          participants:
            category.participants || '0',
          challengesCount:
            formattedChallenges.length,
          rating:
            category.rating || null,
          primaryColorHex:
            category.primaryColorHex,
          secondaryColorHex:
            category.secondaryColorHex,
          badgeBgColorHex:
            category.badgeBgColorHex,
          categoryIconName:
            category.categoryIconName,
          heroType:
            category.heroType,
        },

        challenges:
          formattedChallenges,
      }
    );
  } catch (error) {
    console.error(
      'getCategoryDetail error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve category details',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 4. GET SINGLE CHALLENGE DETAILS
|--------------------------------------------------------------------------
*/

export const getChallengeDetails = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;
    const userId = getUserId(req);

    if (!isValidObjectId(challengeId)) {
      return sendError(
        res,
        'Invalid challenge ID',
        400
      );
    }

    const challenge =
      await ChallengeTemplate.findOne({
        _id: challengeId,

        status: {
          $in: ['published', 'active'],
        },
      }).lean();

    if (!challenge) {
      return sendError(
        res,
        'Challenge not found',
        404
      );
    }

    let userChallenge = null;

    if (userId) {
      userChallenge =
        await UserChallenge.findOne({
          userId,
          challengeId,
        }).lean();
    }

    const taskCount =
      await ChallengeTask.countDocuments({
        challengeId,
        isActive: true,
      });

    return sendSuccess(
      res,
      'Challenge details retrieved successfully',
      {
        challenge: {
          challengeId: challenge._id,
          title: challenge.title,
          category: challenge.category,
          description: challenge.description,
          difficulty: challenge.difficulty,
          type: challenge.type,
          status: challenge.status,

          duration:
            challenge.duration,

          durationUnit:
            challenge.durationUnit,

          startAt:
            challenge.startAt,

          endAt:
            challenge.endAt,

          image:
            challenge.image,

          totalRoxReward:
            challenge.totalRoxReward,

          totalXpReward:
            challenge.totalXpReward,

          isFeatured:
            challenge.isFeatured,

          taskCount,
        },

        participation: userChallenge
          ? {
              isJoined: true,
              status:
                userChallenge.status,

              joinedAt:
                userChallenge.joinedAt,

              expiresAt:
                userChallenge.expiresAt,

              completedAt:
                userChallenge.completedAt,

              completedTaskCount:
                userChallenge.completedTaskCount,

              totalTaskCount:
                userChallenge.totalTaskCount,
            }
          : {
              isJoined: false,
              status: null,
              joinedAt: null,
              expiresAt: null,
              completedAt: null,
              completedTaskCount: 0,
              totalTaskCount: taskCount,
            },
      }
    );
  } catch (error) {
    console.error(
      'getChallengeDetails error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve challenge details',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 5. GET CHALLENGE TASKS
|--------------------------------------------------------------------------
*/

export const getChallengeTasks = async (
  req,
  res
) => {
  try {
    const { challengeId } = req.params;
    const userId = getUserId(req);

    if (!isValidObjectId(challengeId)) {
      return sendError(
        res,
        'Invalid challenge ID',
        400
      );
    }

    const challenge =
      await ChallengeTemplate.findOne({
        _id: challengeId,

        status: {
          $in: ['published', 'active'],
        },
      })
        .select(
          'title category type status totalRoxReward totalXpReward'
        )
        .lean();

    if (!challenge) {
      return sendError(
        res,
        'Challenge not found',
        404
      );
    }

    let tasks =
      await ChallengeTask.find({
        challengeId,
        isActive: true,
      })
        .sort({
          order: 1,
          createdAt: 1,
        })
        .lean();

    if (challenge.type === 'personalized') {
      if (!userId) {
        return sendError(
          res,
          'Authentication required for personalized challenges',
          401
        );
      }

      tasks = await filterPersonalizedTasks({
        userId,
        challenge,
        tasks,
      });
    }

    let userTaskMap = new Map();

    if (userId) {
      const userChallenge =
        await UserChallenge.findOne({
          userId,
          challengeId,
        })
          .select('_id')
          .lean();

      if (userChallenge) {
        const userTasks =
          await UserChallengeTask.find({
            userId,
            userChallengeId:
              userChallenge._id,
          }).lean();

        userTaskMap = new Map(
          userTasks.map((item) => [
            item.taskId.toString(),
            item,
          ])
        );
      }
    }

    const formattedTasks =
      tasks.map((task) => {
        const userTask =
          userTaskMap.get(
            task._id.toString()
          );

        return {
          taskId: task._id,

          type: task.type,

          title: task.title,

          description:
            task.description,

          target:
            task.target,

          unit:
            task.unit,

          roxReward:
            task.roxReward,

          xpReward:
            task.xpReward,

          isRequired:
            task.isRequired,

          order:
            task.order,

          userProgress: {
            current:
              userTask?.currentProgress || 0,

            target:
              userTask?.targetProgress ||
              task.target,

            status:
              userTask?.status ||
              'available',

            completedAt:
              userTask?.completedAt ||
              null,
          },
        };
      });

    return sendSuccess(
      res,
      'Challenge tasks retrieved successfully',
      {
        challenge: {
          challengeId:
            challenge._id,

          title:
            challenge.title,

          category:
            challenge.category,

          type:
            challenge.type,

          status:
            challenge.status,
        },

        tasks:
          formattedTasks,
      }
    );
  } catch (error) {
    console.error(
      'getChallengeTasks error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve challenge tasks',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 6. JOIN CHALLENGE
|--------------------------------------------------------------------------
*/

export const joinChallenge = async (
  req,
  res
) => {
  const session =
    await mongoose.startSession();

  try {
    const userId =
      getUserId(req);

    const {
      challengeId,
    } = req.params;

    /*
    |--------------------------------------------------------------------------
    | Authentication
    |--------------------------------------------------------------------------
    */

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Validate Challenge ID
    |--------------------------------------------------------------------------
    */

    if (
      !isValidObjectId(
        challengeId
      )
    ) {
      return sendError(
        res,
        'Invalid challenge ID',
        400
      );
    }

    let responseData = null;

    await session.withTransaction(
      async () => {
        /*
        |--------------------------------------------------------------------------
        | 1. Load active challenge
        |--------------------------------------------------------------------------
        */

        const challenge =
          await ChallengeTemplate.findOne({
            _id: challengeId,

            status: {
              $in: [
                'published',
                'active',
              ],
            },
          }).session(session);

        if (!challenge) {
          throw new Error(
            'Challenge not found or not active'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 2. Check challenge window
        |--------------------------------------------------------------------------
        */

        const now =
          new Date();

        if (
          challenge.startAt &&
          now <
            challenge.startAt
        ) {
          throw new Error(
            'Challenge has not started yet'
          );
        }

        if (
          challenge.endAt &&
          now >
            challenge.endAt
        ) {
          throw new Error(
            'Challenge has already ended'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 3. Check existing participation
        |--------------------------------------------------------------------------
        */

        const existing =
          await UserChallenge.findOne({
            userId,
            challengeId,
          }).session(session);

        if (existing) {
          responseData = {
            alreadyJoined: true,

            challenge: existing,
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 4. Load active tasks
        |--------------------------------------------------------------------------
        */

        let tasks =
          await ChallengeTask.find({
            challengeId,

            isActive: true,
          })
            .sort({
              order: 1,
            })
            .session(session)
            .lean();

        if (challenge.type === 'personalized') {
          tasks = await filterPersonalizedTasks({
            userId,
            challenge,
            tasks,
          });
        }

        if (tasks.length === 0) {
          throw new Error(
            challenge.type === 'personalized'
              ? 'No personalized mission is currently available for you'
              : 'This challenge has no active tasks'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 5. Calculate expiry
        |--------------------------------------------------------------------------
        */

        let expiresAt =
          challenge.endAt ||
          null;

        if (!expiresAt) {
          const calculatedExpiry =
            new Date(now);

          if (
            challenge.durationUnit ===
            'hours'
          ) {
            calculatedExpiry.setHours(
              calculatedExpiry.getHours() +
                challenge.duration
            );
          } else if (
            challenge.durationUnit ===
            'days'
          ) {
            calculatedExpiry.setDate(
              calculatedExpiry.getDate() +
                challenge.duration
            );
          } else if (
            challenge.durationUnit ===
            'weeks'
          ) {
            calculatedExpiry.setDate(
              calculatedExpiry.getDate() +
                challenge.duration * 7
            );
          } else if (
            challenge.durationUnit ===
            'monthly'
          ) {
            calculatedExpiry.setMonth(
              calculatedExpiry.getMonth() +
                challenge.duration
            );
          }

          expiresAt =
            calculatedExpiry;
        }

        /*
        |--------------------------------------------------------------------------
        | 6. Create UserChallenge
        |--------------------------------------------------------------------------
        */

        const [
          userChallenge,
        ] =
          await UserChallenge.create(
            [
              {
                userId,

                challengeId,

                status:
                  'in_progress',

                joinedAt:
                  now,

                expiresAt,

                completedTaskCount:
                  0,

                totalTaskCount:
                  challenge.taskMode === 'daily'
                    ? challenge.durationUnit === 'monthly'
                      ? tasks.length * 30
                      : challenge.durationUnit === 'weeks'
                        ? tasks.length * challenge.duration * 7
                        : challenge.durationUnit === 'days'
                          ? tasks.length * challenge.duration
                          : tasks.length
                    : tasks.length,

                totalRoxEarned:
                  0,

                totalXpEarned:
                  0,

                rewardClaimed:
                  false,
              },
            ],
            {
              session,
            }
          );

        /*
        |--------------------------------------------------------------------------
        | 7. Determine number of days
        |--------------------------------------------------------------------------
        |
        | Monthly challenges use the actual calendar
        | window. For now we calculate it from start/end.
        |
        |--------------------------------------------------------------------------
        */

        let totalDays =
          1;

        if (
          challenge.durationUnit ===
          'monthly'
        ) {
          const start =
            challenge.startAt
              ? new Date(
                  challenge.startAt
                )
              : now;

          const end =
            challenge.endAt
              ? new Date(
                  challenge.endAt
                )
              : null;

          if (
            end &&
            end >= start
          ) {
            totalDays =
              Math.floor(
                (
                  end.getTime() -
                  start.getTime()
                ) /
                  (
                    24 *
                    60 *
                    60 *
                    1000
                  )
              ) + 1;
          }
        } else if (
          challenge.durationUnit ===
          'days'
        ) {
          totalDays =
            challenge.duration;
        } else if (
          challenge.durationUnit ===
          'weeks'
        ) {
          totalDays =
            challenge.duration *
            7;
        }

        /*
        |--------------------------------------------------------------------------
        | 8. Create UserChallengeTask records
        |--------------------------------------------------------------------------
        */

        const userTasks = [];

        if (challenge.taskMode === 'daily') {
          for (
            let dayNumber = 1;
            dayNumber <= totalDays;
            dayNumber += 1
          ) {
            for (const task of tasks) {
              const status =
                dayNumber === 1
                  ? 'available'
                  : 'locked';

              userTasks.push({
                userId,
                userChallengeId: userChallenge._id,
                taskId: task._id,
                dayNumber,

                currentProgress: 0,
                targetProgress: task.target,

                status,

                startedAt:
                  dayNumber === 1
                    ? now
                    : null,

                completedAt: null,
                verifiedAt: null,

                evidenceType: null,
                evidenceId: null,

                rewardIssued: false,
                rewardIssuedAt: null,
              });
            }
          }
        } else {
          // single-run challenge:
          // tasks are created only once,
          // regardless of challenge duration.

          for (const task of tasks) {
            userTasks.push({
              userId,
              userChallengeId: userChallenge._id,
              taskId: task._id,

              dayNumber: 1,

              currentProgress: 0,
              targetProgress: task.target,

              status: 'available',

              startedAt: now,

              completedAt: null,
              verifiedAt: null,

              evidenceType: null,
              evidenceId: null,

              rewardIssued: false,
              rewardIssuedAt: null,
            });
          }
        }

        /*
        |--------------------------------------------------------------------------
        | 9. Insert all task records atomically
        |--------------------------------------------------------------------------
        */

        await UserChallengeTask.insertMany(
          userTasks,
          {
            session,
          }
        );

        /*
        |--------------------------------------------------------------------------
        | 10. Return success data
        |--------------------------------------------------------------------------
        */

        responseData = {
          alreadyJoined:
            false,

          challenge: {
            id:
              userChallenge._id,

            challengeId:
              userChallenge.challengeId,

            status:
              userChallenge.status,

            joinedAt:
              userChallenge.joinedAt,

            expiresAt:
              userChallenge.expiresAt,

            completedTaskCount:
              0,

            totalTaskCount:
              userTasks.length,
          },
        };
      }
    );

    /*
    |--------------------------------------------------------------------------
    | Already Joined
    |--------------------------------------------------------------------------
    */

    if (
      responseData?.alreadyJoined
    ) {
      return sendSuccess(
        res,
        'Challenge already joined',
        responseData
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Success
    |--------------------------------------------------------------------------
    */

    return sendSuccess(
      res,
      'Challenge joined successfully',
      responseData
    );
  } catch (error) {
    console.error(
      'joinChallenge error:',
      error
    );

    /*
    |--------------------------------------------------------------------------
    | Duplicate protection
    |--------------------------------------------------------------------------
    */

    if (
      error?.code === 11000
    ) {
      const existing =
        await UserChallenge.findOne({
          userId:
            getUserId(req),

          challengeId:
            req.params.challengeId,
        });

      if (existing) {
        return sendSuccess(
          res,
          'Challenge already joined',
          {
            alreadyJoined:
              true,

            challenge:
              existing,
          }
        );
      }
    }

    return sendError(
      res,
      error.message ||
        'Failed to join challenge',
      400
    );
  } finally {
    await session.endSession();
  }
};

/*
|--------------------------------------------------------------------------
| 7. GET MY CHALLENGES
|--------------------------------------------------------------------------
*/

export const getMyChallenges = async (
  req,
  res
) => {
  try {
    const userId = getUserId(req);

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const userChallenges =
      await UserChallenge.find({
        userId,
      })
        .populate({
          path: 'challengeId',
          select:
            'title category description difficulty type status duration durationUnit image totalRoxReward totalXpReward startAt endAt',
        })
        .sort({
          joinedAt: -1,
        })
        .lean();

    const result =
      userChallenges.map(
        (item) => ({
          userChallengeId:
            item._id,

          challenge:
            item.challengeId,

          status:
            item.status,

          joinedAt:
            item.joinedAt,

          expiresAt:
            item.expiresAt,

          completedAt:
            item.completedAt,

          completedTaskCount:
            item.completedTaskCount,

          totalTaskCount:
            item.totalTaskCount,

          totalRoxEarned:
            item.totalRoxEarned,

          totalXpEarned:
            item.totalXpEarned,
        })
      );

    return sendSuccess(
      res,
      'User challenges retrieved successfully',
      result
    );
  } catch (error) {
    console.error(
      'getMyChallenges error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve user challenges',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| 8. GET CHALLENGE PROGRESS
|--------------------------------------------------------------------------
*/

export const getChallengeProgress = async (
  req,
  res
) => {
  try {
    const userId = getUserId(req);

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const userChallenges =
      await UserChallenge.find({
        userId,
      })
        .populate({
          path: 'challengeId',
          select:
            'title category type status',
        })
        .sort({
          updatedAt: -1,
        })
        .lean();

    const result = [];

    for (
      const challenge of userChallenges
    ) {
      const tasks =
        await UserChallengeTask.find({
          userChallengeId:
            challenge._id,
        })
          .populate({
            path: 'taskId',
            select:
              'type title description target unit roxReward xpReward isRequired order',
          })
          .sort({
            'taskId.order': 1,
          })
          .lean();

      result.push({
        userChallengeId:
          challenge._id,

        challenge:
          challenge.challengeId,

        status:
          challenge.status,

        joinedAt:
          challenge.joinedAt,

        expiresAt:
          challenge.expiresAt,

        completedAt:
          challenge.completedAt,

        completedTaskCount:
          challenge.completedTaskCount,

        totalTaskCount:
          challenge.totalTaskCount,

        tasks:
          tasks.map((task) => ({
            taskId:
              task.taskId?._id,

            type:
              task.taskId?.type,

            title:
              task.taskId?.title,

            description:
              task.taskId?.description,

            target:
              task.targetProgress,

            currentProgress:
              task.currentProgress,

            status:
              task.status,

            roxReward:
              task.taskId?.roxReward || 0,

            xpReward:
              task.taskId?.xpReward || 0,

            completedAt:
              task.completedAt,

            verifiedAt:
              task.verifiedAt,
          })),
      });
    }

    return sendSuccess(
      res,
      'Challenge progress retrieved successfully',
      {
        challenges:
          result,
      }
    );
  } catch (error) {
    console.error(
      'getChallengeProgress error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve challenge progress',
      500
    );
  }
};

export const getAdminControlledMissions = async (
  req,
  res
) => {
  try {
    const userId =
      req.user?._id || req.user?.id;

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    const challenges =
      await ChallengeTemplate.find({
        type: 'fixed',
        status: {
          $in: [
            'published',
            'active',
          ],
        },
      })
        .select(
          [
            'title',
            'category',
            'description',
            'difficulty',
            'type',
            'status',
            'duration',
            'durationUnit',
            'startAt',
            'endAt',
            'image',
            'totalRoxReward',
            'totalXpReward',
            'isFeatured',
            'createdAt',
          ].join(' ')
        )
        .sort({
          isFeatured: -1,
          createdAt: -1,
        })
        .lean();

    const userChallenges =
      await UserChallenge.find({
        userId,
        challengeId: {
          $in: challenges.map(
            (item) => item._id
          ),
        },
      })
        .select(
          'challengeId status joinedAt expiresAt completedAt completedTaskCount totalTaskCount totalRoxEarned totalXpEarned'
        )
        .lean();

    const joinedMap = new Map(
      userChallenges.map((item) => [
        item.challengeId.toString(),
        item,
      ])
    );

    const result = challenges.map(
      (challenge) => {
        const userChallenge =
          joinedMap.get(
            challenge._id.toString()
          );

        return {
          challengeId:
            challenge._id,

          title:
            challenge.title,

          category:
            challenge.category,

          description:
            challenge.description,

          difficulty:
            challenge.difficulty,

          type:
            challenge.type,

          status:
            challenge.status,

          duration:
            challenge.duration,

          durationUnit:
            challenge.durationUnit,

          startAt:
            challenge.startAt,

          endAt:
            challenge.endAt,

          image:
            challenge.image,

          totalRoxReward:
            challenge.totalRoxReward,

          totalXpReward:
            challenge.totalXpReward,

          isFeatured:
            challenge.isFeatured,

          isJoined:
            Boolean(userChallenge),

          userStatus:
            userChallenge?.status || null,

          joinedAt:
            userChallenge?.joinedAt || null,

          expiresAt:
            userChallenge?.expiresAt || null,

          completedAt:
            userChallenge?.completedAt || null,

          completedTaskCount:
            userChallenge?.completedTaskCount || 0,

          totalTaskCount:
            userChallenge?.totalTaskCount || 0,

          totalRoxEarned:
            userChallenge?.totalRoxEarned || 0,

          totalXpEarned:
            userChallenge?.totalXpEarned || 0,
        };
      }
    );

    return sendSuccess(
      res,
      'Admin controlled missions retrieved successfully',
      {
        missions: result,
      }
    );
  } catch (error) {
    console.error(
      'getAdminControlledMissions error:',
      error
    );

    return sendError(
      res,
      'Failed to retrieve admin controlled missions',
      500
    );
  }
};

/*
|--------------------------------------------------------------------------
| VERIFY CHALLENGE TASK
|--------------------------------------------------------------------------
|
| Client can request verification,
| but client cannot decide progress/completion.
|
| Flow:
| JWT User
|    ↓
| UserChallengeTask ownership
|    ↓
| ChallengeTask
|    ↓
| Challenge validity
|    ↓
| Verification Service
|    ↓
| Save verified progress
|
|--------------------------------------------------------------------------
*/

export const verifyTask = async (req, res) => {
  const session =
    await mongoose.startSession();

  try {
    const userId = getUserId(req);
    const { taskId } = req.params;

    /*
    |--------------------------------------------------------------------------
    | Authentication
    |--------------------------------------------------------------------------
    */

    if (!userId) {
      return sendError(
        res,
        'Authentication required',
        401
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Validate task ID
    |--------------------------------------------------------------------------
    */

    if (
      !mongoose.Types.ObjectId.isValid(
        taskId
      )
    ) {
      return sendError(
        res,
        'Invalid task ID',
        400
      );
    }

   /*
    |--------------------------------------------------------------------------
    | Load actual ChallengeTask
    |--------------------------------------------------------------------------
    |
    | We load the task definition first because it tells us
    | which challenge this task belongs to.
    |
    */

    const task =
      await ChallengeTask.findOne({
        _id: taskId,
        isActive: true,
      }).lean();

    if (!task) {
      return sendError(
        res,
        'Challenge task definition not found',
        404
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Find user's parent challenge
    |--------------------------------------------------------------------------
    */

    const userChallenge =
      await UserChallenge.findOne({
        userId,
        challengeId:
          task.challengeId,
      });

    if (!userChallenge) {
      return sendError(
        res,
        'You have not joined this challenge',
        404
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Load ChallengeTemplate
    |--------------------------------------------------------------------------
    */

    const challenge =
      await ChallengeTemplate.findById(
        userChallenge.challengeId
      )
        .select(
          'title duration durationUnit startAt endAt'
        )
        .lean();

    if (!challenge) {
      return sendError(
        res,
        'Challenge template not found',
        404
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Current Monthly Day
    |--------------------------------------------------------------------------
    |
    | Server decides the current day.
    | Client cannot provide or override dayNumber.
    |--------------------------------------------------------------------------
    */

    let currentMonthlyDay = null;

    if (
      challenge.durationUnit ===
      'monthly'
    ) {
      const {
        startAt,
        endAt,
        totalDays,
      } =
        calculateMonthlyWindow({
          challenge,
          userChallenge,
        });

      const current =
        getMonthlyCurrentDay({
          startAt,
          endAt,
          totalDays,
          now: new Date(),
        });

      if (
        current.state ===
        'not_started'
      ) {
        return sendError(
          res,
          'Monthly challenge has not started yet',
          400
        );
      }

      if (
        current.state ===
        'expired'
      ) {
        return sendError(
          res,
          'Monthly challenge has expired',
          400
        );
      }

      currentMonthlyDay =
        current.currentDay;

      /*
      |--------------------------------------------------------------------------
      | Ensure Monthly task records
      |--------------------------------------------------------------------------
      |
      | No client-provided dayNumber is accepted.
      |--------------------------------------------------------------------------
      */

      await ensureMonthlyDailyTasks({
        userChallenge,
        challenge,
        totalDays,
      });
    }

    /*
    |--------------------------------------------------------------------------
    | Find user's task record
    |--------------------------------------------------------------------------
    */

    const userTaskQuery = {
      taskId,
      userId,
      userChallengeId:
        userChallenge._id,
    };

    if (
      currentMonthlyDay !== null
    ) {
      userTaskQuery.dayNumber =
        currentMonthlyDay;
    }

    const userTask =
      await UserChallengeTask.findOne(
        userTaskQuery
      );

    if (!userTask) {
      return sendError(
        res,
        'Challenge task not found for the current challenge day',
        404
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Already completed + reward issued
    |--------------------------------------------------------------------------
    */

    if (
      userTask.status === 'completed' &&
      userTask.rewardIssued === true
    ) {
      return sendSuccess(
        res,
        'Task already completed and reward already issued',
        {
          task: {
            taskId:
              userTask._id,

            status:
              userTask.status,

            currentProgress:
              userTask.currentProgress,

            targetProgress:
              userTask.targetProgress,

            completedAt:
              userTask.completedAt,

            verifiedAt:
              userTask.verifiedAt,

            rewardIssued:
              userTask.rewardIssued,

            rewardIssuedAt:
              userTask.rewardIssuedAt,
          },

          reward: {
            issued: false,
            alreadyIssued: true,
            roxReward: 0,
            xpReward: 0,
          },
        }
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Block expired / abandoned challenge
    |--------------------------------------------------------------------------
    */

    if (
      userChallenge.status ===
        'expired' ||
      userChallenge.status ===
        'abandoned'
    ) {
      return sendError(
        res,
        `Challenge is ${userChallenge.status}`,
        400
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Completed challenge
    |--------------------------------------------------------------------------
    |
    | If this task already has its reward,
    | it cannot be verified again.
    |
    */

    if (
      userChallenge.status ===
        'completed' &&
      userTask.rewardIssued === true
    ) {
      return sendError(
        res,
        'Challenge is already completed',
        400
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Check expiration
    |--------------------------------------------------------------------------
    */

    if (
      userChallenge.expiresAt &&
      new Date() >
        userChallenge.expiresAt
    ) {
      /*
       * Expiration itself is a state mutation.
       * Perform it safely through the transaction below.
       */

      await session.withTransaction(
        async () => {
          const challenge =
            await UserChallenge.findOne({
              _id:
                userChallenge._id,

              userId,
            }).session(session);

          if (!challenge) {
            throw new Error(
              'User challenge not found'
            );
          }

          challenge.status =
            'expired';

          await challenge.save({
            session,
          });

          if (
            userTask.status !==
            'completed'
          ) {
            const taskDocument =
              await UserChallengeTask.findById(
                userTask._id
              ).session(session);

            if (taskDocument) {
              taskDocument.status =
                'failed';

              await taskDocument.save({
                session,
              });
            }
          }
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

      return sendError(
        res,
        'Challenge has expired',
        400
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Verify actual user state
    |--------------------------------------------------------------------------
    |
    | NEVER trust:
    |
    | req.body.progress
    | req.body.reward
    | req.body.completed
    |
    */

    const verification =
      await verifyChallengeTask(
        userId,
        task,
        userChallenge.joinedAt,
        userChallenge._id
      );

    /*
    |--------------------------------------------------------------------------
    | Verification failed
    |--------------------------------------------------------------------------
    */

    if (!verification.verified) {
      /*
       * Progress update is still a state mutation,
       * so persist it atomically.
       */

      await session.withTransaction(
        async () => {
          const currentTask =
            await UserChallengeTask.findOne({
              _id:
                userTask._id,

              userId,
            }).session(session);

          if (!currentTask) {
            throw new Error(
              'User challenge task not found'
            );
          }

          currentTask.currentProgress =
            verification.currentProgress;

          currentTask.targetProgress =
            verification.targetProgress;

          currentTask.status =
            verification.status;

          await currentTask.save({
            session,
          });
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

      return sendSuccess(
        res,
        'Task verification completed',
        {
          task: {
            taskId:
              userTask._id,

            type:
              task.type,

            title:
              task.title,

            currentProgress:
              verification.currentProgress,

            targetProgress:
              verification.targetProgress,

            status:
              verification.status,

            completedAt:
              userTask.completedAt,

            verifiedAt:
              userTask.verifiedAt,

            evidenceType:
              userTask.evidenceType,

            evidenceId:
              userTask.evidenceId,

            rewardIssued:
              userTask.rewardIssued,

            rewardIssuedAt:
              userTask.rewardIssuedAt,
          },

          challenge: {
            userChallengeId:
              userChallenge._id,

            status:
              userChallenge.status,

            completedTaskCount:
              userChallenge.completedTaskCount,

            totalTaskCount:
              userChallenge.totalTaskCount,

            completedAt:
              userChallenge.completedAt,
          },

          reward: {
            issued: false,
            alreadyIssued: false,
            roxReward: 0,
            xpReward: 0,
            newRoxBalance: null,
            newXp: null,
            message: null,
          },
        }
      );
    }

    /*
    |--------------------------------------------------------------------------
    | SUCCESSFUL VERIFICATION + REWARD + COMPLETION
    |--------------------------------------------------------------------------
    |
    | EVERYTHING below happens inside ONE transaction.
    |
    */

    let result;

    await session.withTransaction(
      async () => {
        /*
        |--------------------------------------------------------------------------
        | 1. Reload task inside transaction
        |--------------------------------------------------------------------------
        |
        | Important for concurrent requests.
        |
        */

        const currentTask =
          await UserChallengeTask.findOne({
            _id:
              userTask._id,

            userId,

            userChallengeId:
              userChallenge._id,

            ...(currentMonthlyDay !== null
              ? {
                  dayNumber:
                    currentMonthlyDay,
                }
              : {}),
          }).session(session);

        if (!currentTask) {
          throw new Error(
            'User challenge task not found'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 2. Another concurrent request may have already rewarded it
        |--------------------------------------------------------------------------
        */

        if (
          currentTask.rewardIssued ===
          true
        ) {
          result = {
            alreadyProcessed: true,

            task: currentTask,

            challenge:
              await UserChallenge.findOne({
                _id:
                  currentTask.userChallengeId,

                userId,
              }).session(session),

            reward: {
              issued: false,
              alreadyIssued: true,
              roxReward: 0,
              xpReward: 0,
              newRoxBalance: null,
              newXp: null,
              message:
                'Task reward already issued',
            },
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 3. Re-check challenge state inside transaction
        |--------------------------------------------------------------------------
        */

        const currentChallenge =
          await UserChallenge.findOne({
            _id:
              currentTask.userChallengeId,

            userId,
          }).session(session);

        if (!currentChallenge) {
          throw new Error(
            'User challenge not found'
          );
        }

        if (
          currentChallenge.status ===
            'expired' ||
          currentChallenge.status ===
            'abandoned'
        ) {
          throw new Error(
            `Challenge is ${currentChallenge.status}`
          );
        }

        if (
          currentChallenge.expiresAt &&
          new Date() >
            currentChallenge.expiresAt
        ) {
          currentChallenge.status =
            'expired';

          await currentChallenge.save({
            session,
          });

          throw new Error(
            'Challenge has expired'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 4. Update task verification state
        |--------------------------------------------------------------------------
        */

        currentTask.currentProgress =
          verification.currentProgress;

        currentTask.targetProgress =
          verification.targetProgress;

        currentTask.status =
          verification.status;

        currentTask.completedAt =
          currentTask.completedAt ||
          new Date();

        currentTask.verifiedAt =
          new Date();

        currentTask.evidenceType =
          verification.evidenceType;

        currentTask.evidenceId =
          verification.evidenceId;

        await currentTask.save({
          session,
        });

        /*
        |--------------------------------------------------------------------------
        | 5. Issue task reward using SAME transaction
        |--------------------------------------------------------------------------
        */

        const reward =
          await issueTaskReward({
            userId,

            userChallengeTaskId:
              currentTask._id,

            task,

            session,
          });

        /*
        |--------------------------------------------------------------------------
        | Sync Challenge Daily Progress
        |--------------------------------------------------------------------------
        |
        | 7-Day challenge  -> syncSevenDayDailyProgress
        | Monthly challenge -> syncMonthlyDailyProgress
        |
        |--------------------------------------------------------------------------
        */

        let dailyProgress = null;

        const challengeForProgress =
          await ChallengeTemplate.findById(
            currentChallenge.challengeId
          )
            .select(
              'type duration durationUnit startAt endAt'
            )
            .session(session);

        if (!challengeForProgress) {
          throw new Error(
            'Challenge template not found'
          );
        }

        if (
          challengeForProgress.durationUnit ===
            'days' &&
          challengeForProgress.duration === 7
        ) {
          dailyProgress =
            await syncSevenDayDailyProgress({
              userId,

              userChallengeId:
                currentChallenge._id,

              challengeId:
                currentChallenge.challengeId,

              session,
            });
        } else if (
          challengeForProgress.durationUnit ===
          'monthly'
        ) {
          dailyProgress =
            await syncMonthlyDailyProgress({
              userId,

              userChallengeId:
                currentChallenge._id,

              challengeId:
                currentChallenge.challengeId,

              session,
            });
        }
        /*
        |--------------------------------------------------------------------------
        | 6. Determine challenge completion
        |--------------------------------------------------------------------------
        |
        | Normal / 7-day challenge:
        |   Required tasks determine challenge completion.
        |
        | Monthly challenge:
        |   Required tasks determine CURRENT DAY completion.
        |   The whole challenge completes only when ALL monthly days
        |   have been completed.
        |
        |--------------------------------------------------------------------------
        */

        let requiredTaskIds = [];

        if (challengeForProgress.type === 'personalized') {
          const assignedTasks =
            await UserChallengeTask.find({
              userChallengeId:
                currentChallenge._id,
              userId,
            })
              .select('taskId')
              .session(session)
              .lean();

          requiredTaskIds =
            assignedTasks.map(
              (item) => item.taskId
            );
        } else {
          const requiredTasks =
            await ChallengeTask.find({
              challengeId:
                currentChallenge.challengeId,

              isActive: true,

              isRequired: true,
            })
              .select('_id')
              .session(session)
              .lean();

          requiredTaskIds =
            requiredTasks.map(
              (requiredTask) =>
                requiredTask._id
            );
        }

        const requiredTaskCount =
          requiredTaskIds.length;

        /*
        |--------------------------------------------------------------------------
        | MONTHLY CHALLENGE
        |--------------------------------------------------------------------------
        */

        if (
          challengeForProgress.durationUnit ===
          'monthly'
        ) {
          /*
          |--------------------------------------------------------------------------
          | Count required tasks completed for CURRENT DAY
          |--------------------------------------------------------------------------
          */

          const completedRequiredTaskCount =
            requiredTaskCount > 0
              ? await UserChallengeTask.countDocuments({
                  userChallengeId:
                    currentChallenge._id,

                  taskId: {
                    $in:
                      requiredTaskIds,
                  },

                  dayNumber:
                    currentMonthlyDay,

                  status:
                    'completed',
                }).session(session)
              : 0;

          /*
          |--------------------------------------------------------------------------
          | Current day is complete
          |--------------------------------------------------------------------------
          */

          const currentDayCompleted =
            requiredTaskCount > 0 &&
            completedRequiredTaskCount >=
              requiredTaskCount;

          /*
          |--------------------------------------------------------------------------
          | Update challenge counters
          |--------------------------------------------------------------------------
          |
          | These counters represent the CURRENT DAY for monthly challenges.
          |
          |--------------------------------------------------------------------------
          */

          currentChallenge.completedTaskCount =
            completedRequiredTaskCount;

          currentChallenge.totalTaskCount =
            requiredTaskCount;

          /*
          |--------------------------------------------------------------------------
          | Check ALL monthly daily progress
          |--------------------------------------------------------------------------
          */

          const {
            totalDays,
          } = calculateMonthlyWindow({
            challenge:
              challengeForProgress,

            userChallenge:
              currentChallenge,
          });

          const completedDays =
            await UserChallengeDailyProgress.countDocuments({
              userChallengeId:
                currentChallenge._id,

              status:
                'completed',

              dayNumber: {
                $gte: 1,
                $lte: totalDays,
              },
            }).session(session);

          /*
          |--------------------------------------------------------------------------
          | Monthly challenge completes ONLY after all days
          |--------------------------------------------------------------------------
          */

          if (
            completedDays >= totalDays
          ) {
            currentChallenge.status =
              'completed';

            currentChallenge.completedAt =
              currentChallenge.completedAt ||
              new Date();
          } else {
            currentChallenge.status =
              'in_progress';

            currentChallenge.completedAt =
              null;
          }

          await currentChallenge.save({
            session,
          });

        } else {
          /*
          |--------------------------------------------------------------------------
          | NORMAL / 7-DAY CHALLENGE
          |--------------------------------------------------------------------------
          */

          const completedRequiredTaskCount =
            requiredTaskCount > 0
              ? await UserChallengeTask.countDocuments({
                  userChallengeId:
                    currentChallenge._id,

                  taskId: {
                    $in:
                      requiredTaskIds,
                  },

                  status:
                    'completed',
                }).session(session)
              : 0;

          currentChallenge.completedTaskCount =
            completedRequiredTaskCount;

          currentChallenge.totalTaskCount =
            requiredTaskCount;

          if (
            requiredTaskCount > 0 &&
            completedRequiredTaskCount >=
              requiredTaskCount
          ) {
            currentChallenge.status =
              'completed';

            currentChallenge.completedAt =
              currentChallenge.completedAt ||
              new Date();
          } else {
            currentChallenge.status =
              'in_progress';

            currentChallenge.completedAt =
              null;
          }

          await currentChallenge.save({
            session,
          });
        }

        const refreshedTask =
          await UserChallengeTask.findById(
            currentTask._id
          ).session(session);

        if (!refreshedTask) {
          throw new Error(
            'User challenge task not found after reward processing'
          );
        }

        const refreshedChallenge =
          await UserChallenge.findById(
            currentChallenge._id
          ).session(session);

        if (!refreshedChallenge) {
          throw new Error(
            'User challenge not found after completion update'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 10. Prepare response state
        |--------------------------------------------------------------------------
        */

        result = {
          alreadyProcessed: false,

          task: refreshedTask,

          challenge: refreshedChallenge,

          reward,
          dailyProgress,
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

    /*
    |--------------------------------------------------------------------------
    | Concurrent request already processed reward
    |--------------------------------------------------------------------------
    */

    if (
      result?.alreadyProcessed ===
      true
    ) {
      return sendSuccess(
        res,
        'Task already completed and reward already issued',
        {
          task: {
            taskId:
              result.task._id,

            status:
              result.task.status,

            currentProgress:
              result.task.currentProgress,

            targetProgress:
              result.task.targetProgress,

            completedAt:
              result.task.completedAt,

            verifiedAt:
              result.task.verifiedAt,

            rewardIssued:
              result.task.rewardIssued,

            rewardIssuedAt:
              result.task.rewardIssuedAt,
          },

          reward:
            result.reward,
        }
      );
    }

    /*
    |--------------------------------------------------------------------------
    | Successful response
    |--------------------------------------------------------------------------
    */

    return sendSuccess(
      res,
      'Task verified and reward processed successfully',
      {
        task: {
          taskId:
            result.task._id,

          type:
            task.type,

          title:
            task.title,

          currentProgress:
            result.task.currentProgress,

          targetProgress:
            result.task.targetProgress,

          status:
            result.task.status,

          completedAt:
            result.task.completedAt,

          verifiedAt:
            result.task.verifiedAt,

          evidenceType:
            result.task.evidenceType,

          evidenceId:
            result.task.evidenceId,

          rewardIssued:
            result.task.rewardIssued,

          rewardIssuedAt:
            result.task.rewardIssuedAt,
        },

        challenge: {
          userChallengeId:
            result.challenge._id,

          status:
            result.challenge.status,

          completedTaskCount:
            result.challenge
              .completedTaskCount,

          totalTaskCount:
            result.challenge
              .totalTaskCount,

          completedAt:
            result.challenge.completedAt,
        },

        reward: {
          issued:
            result.reward.issued,

          alreadyIssued:
            result.reward.alreadyIssued,

          roxReward:
            result.reward.roxReward,

          xpReward:
            result.reward.xpReward,

          newRoxBalance:
            result.reward
              .newRoxBalance ??
            null,

          newXp:
            result.reward.newXp ??
            null,

          message:
            result.reward.message ||
            null,
        },

        dailyProgress:
          result.dailyProgress
            ? {
                dayNumber:
                  result.dailyProgress
                    .dayNumber,

                status:
                  result.dailyProgress
                    .status,

                completedTaskCount:
                  result.dailyProgress
                    .completedTaskCount,

                totalTaskCount:
                  result.dailyProgress
                    .totalTaskCount,

                completedAt:
                  result.dailyProgress
                    .completedAt,
              }
            : null,
      }
    );
  } catch (error) {
    console.error(
      'verifyTask error:',
      error
    );

    return sendError(
      res,
      error.message ||
        'Failed to verify challenge task',
      500
    );
  } finally {
    await session.endSession();
  }
};