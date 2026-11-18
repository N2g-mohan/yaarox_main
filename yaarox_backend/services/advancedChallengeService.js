import mongoose from 'mongoose';

import UserLearningProgress from '../models/UserLearningProgress.js';
import DailyCheckin from '../models/DailyCheckin.js';
import UserStreak from '../models/UserStreak.js';

import Battle from '../models/Battle.js';
import BattleParticipant from '../models/BattleParticipant.js';

import Team from '../models/Team.js';
import TeamMember from '../models/TeamMember.js';
import TeamContribution from '../models/TeamContribution.js';

/*
|--------------------------------------------------------------------------
| Helpers
|--------------------------------------------------------------------------
*/

const startOfDay = (date = new Date()) => {
  const value = new Date(date);

  value.setHours(0, 0, 0, 0);

  return value;
};

const endOfDay = (date = new Date()) => {
  const value = new Date(date);

  value.setHours(23, 59, 59, 999);

  return value;
};

const isValidObjectId = (id) =>
  mongoose.Types.ObjectId.isValid(id);

/*
|--------------------------------------------------------------------------
| LEARNING
|--------------------------------------------------------------------------
*/

export const completeLearning = async (
  userId,
  learningId
) => {
  if (!isValidObjectId(learningId)) {
    throw new Error('Invalid learning ID');
  }

  let progress =
    await UserLearningProgress.findOne({
      userId,
      learningId,
    });

  if (!progress) {
    progress =
      await UserLearningProgress.create({
        userId,
        learningId,
        status: 'completed',
        progress: 100,
        startedAt: new Date(),
        completedAt: new Date(),
      });
  } else {
    progress.status = 'completed';
    progress.progress = 100;

    if (!progress.startedAt) {
      progress.startedAt = new Date();
    }

    progress.completedAt = new Date();

    await progress.save();
  }

  return progress;
};

/*
|--------------------------------------------------------------------------
| DAILY CHECK-IN
|--------------------------------------------------------------------------
*/

export const performDailyCheckin = async (
  userId
) => {
  const today = startOfDay();

  const existing =
    await DailyCheckin.findOne({
      userId,
      checkinDate: today,
    });

  if (existing) {
    return {
      alreadyCheckedIn: true,
      checkin: existing,
    };
  }

  const checkin =
    await DailyCheckin.create({
      userId,
      checkinDate: today,
      checkedInAt: new Date(),
    });

  return {
    alreadyCheckedIn: false,
    checkin,
  };
};

/*
|--------------------------------------------------------------------------
| STREAK
|--------------------------------------------------------------------------
*/

export const updateUserStreak = async (
  userId
) => {
  const today = startOfDay();

  let streak =
    await UserStreak.findOne({
      userId,
    });

  if (!streak) {
    streak =
      await UserStreak.create({
        userId,
        currentStreak: 1,
        bestStreak: 1,
        lastCheckinDate: today,
      });

    return streak;
  }

  const lastDate = streak.lastCheckinDate
    ? startOfDay(streak.lastCheckinDate)
    : null;

  if (
    lastDate &&
    lastDate.getTime() === today.getTime()
  ) {
    return streak;
  }

  const yesterday = new Date(today);
  yesterday.setDate(
    yesterday.getDate() - 1
  );

  if (
    lastDate &&
    lastDate.getTime() ===
      yesterday.getTime()
  ) {
    streak.currentStreak += 1;
  } else {
    streak.currentStreak = 1;
  }

  streak.bestStreak = Math.max(
    streak.bestStreak,
    streak.currentStreak
  );

  streak.lastCheckinDate = today;

  await streak.save();

  return streak;
};

/*
|--------------------------------------------------------------------------
| BATTLE
|--------------------------------------------------------------------------
*/

export const createBattle = async (
  challengerId,
  opponentId
) => {
  if (
    !isValidObjectId(opponentId)
  ) {
    throw new Error(
      'Invalid opponent ID'
    );
  }

  if (
    challengerId.toString() ===
    opponentId.toString()
  ) {
    throw new Error(
      'You cannot battle yourself'
    );
  }

  const battle =
    await Battle.create({
      challengerId,
      opponentId,
      status: 'pending',
    });

  await BattleParticipant.create([
    {
      battleId: battle._id,
      userId: challengerId,
      status: 'joined',
    },
    {
      battleId: battle._id,
      userId: opponentId,
      status: 'joined',
    },
  ]);

  return battle;
};

export const joinBattle = async (
  userId,
  battleId
) => {
  if (!isValidObjectId(battleId)) {
    throw new Error(
      'Invalid battle ID'
    );
  }

  const battle =
    await Battle.findById(battleId);

  if (!battle) {
    throw new Error(
      'Battle not found'
    );
  }

  if (
    battle.challengerId.toString() !==
      userId.toString() &&
    battle.opponentId.toString() !==
      userId.toString()
  ) {
    throw new Error(
      'You are not a participant in this battle'
    );
  }

  const participant =
    await BattleParticipant.findOne({
      battleId,
      userId,
    });

  if (participant) {
    return {
      alreadyJoined: true,
      participant,
    };
  }

  const created =
    await BattleParticipant.create({
      battleId,
      userId,
      status: 'joined',
    });

  return {
    alreadyJoined: false,
    participant: created,
  };
};

export const completeBattle = async (
  battleId,
  winnerId,
  challengerScore,
  opponentScore
) => {
  if (
    !isValidObjectId(battleId) ||
    !isValidObjectId(winnerId)
  ) {
    throw new Error(
      'Invalid battle data'
    );
  }

  const battle =
    await Battle.findById(battleId);

  if (!battle) {
    throw new Error(
      'Battle not found'
    );
  }

  if (battle.status === 'completed') {
    return battle;
  }

  const challengerWon =
    Number(challengerScore) >
    Number(opponentScore);

  const opponentWon =
    Number(opponentScore) >
    Number(challengerScore);

  const draw =
    !challengerWon &&
    !opponentWon;

  battle.status = 'completed';
  battle.completedAt = new Date();

  battle.winnerId =
    draw ? null : winnerId;

  await battle.save();

  await BattleParticipant.updateOne(
    {
      battleId,
      userId: battle.challengerId,
    },
    {
      $set: {
        status: 'completed',
        result:
          draw
            ? 'draw'
            : challengerWon
              ? 'winner'
              : 'loser',
        score: Number(
          challengerScore
        ),
        completedAt: new Date(),
      },
    }
  );

  await BattleParticipant.updateOne(
    {
      battleId,
      userId: battle.opponentId,
    },
    {
      $set: {
        status: 'completed',
        result:
          draw
            ? 'draw'
            : opponentWon
              ? 'winner'
              : 'loser',
        score: Number(
          opponentScore
        ),
        completedAt: new Date(),
      },
    }
  );

  return battle;
};

/*
|--------------------------------------------------------------------------
| TEAM
|--------------------------------------------------------------------------
*/

export const createTeam = async (
  userId,
  name,
  maxMembers = 3
) => {
  if (
    typeof name !== 'string' ||
    !name.trim()
  ) {
    throw new Error(
      'Team name is required'
    );
  }

  const team =
    await Team.create({
      name: name.trim(),
      createdBy: userId,
      maxMembers,
      status: 'forming',
    });

  await TeamMember.create({
    teamId: team._id,
    userId,
    role: 'leader',
    status: 'active',
  });

  return team;
};

export const joinTeam = async (
  userId,
  teamId
) => {
  if (!isValidObjectId(teamId)) {
    throw new Error(
      'Invalid team ID'
    );
  }

  const team =
    await Team.findById(teamId);

  if (!team) {
    throw new Error(
      'Team not found'
    );
  }

  if (
    team.status === 'completed' ||
    team.status === 'disbanded'
  ) {
    throw new Error(
      'Team is no longer accepting members'
    );
  }

  const existing =
    await TeamMember.findOne({
      teamId,
      userId,
    });

  if (existing) {
    if (existing.status === 'active') {
      return {
        alreadyJoined: true,
        member: existing,
      };
    }

    existing.status = 'active';
    existing.leftAt = null;

    await existing.save();

    return {
      alreadyJoined: false,
      member: existing,
    };
  }

  const memberCount =
    await TeamMember.countDocuments({
      teamId,
      status: 'active',
    });

  if (
    memberCount >=
    team.maxMembers
  ) {
    throw new Error(
      'Team is full'
    );
  }

  const member =
    await TeamMember.create({
      teamId,
      userId,
      role: 'member',
      status: 'active',
    });

  return {
    alreadyJoined: false,
    member,
  };
};

export const addTeamContribution = async (
  userId,
  teamId,
  contributionType,
  referenceId = null,
  value = 1
) => {
  if (!isValidObjectId(teamId)) {
    throw new Error(
      'Invalid team ID'
    );
  }

  const membership =
    await TeamMember.findOne({
      teamId,
      userId,
      status: 'active',
    });

  if (!membership) {
    throw new Error(
      'You are not an active member of this team'
    );
  }

  if (
    typeof contributionType !==
      'string' ||
    !contributionType.trim()
  ) {
    throw new Error(
      'Contribution type is required'
    );
  }

  const contribution =
    await TeamContribution.create({
      teamId,
      userId,
      contributionType:
        contributionType.trim(),
      referenceId:
        referenceId &&
        isValidObjectId(referenceId)
          ? referenceId
          : null,
      value: Number(value) || 1,
      contributedAt: new Date(),
    });

  return contribution;
};

/*
|--------------------------------------------------------------------------
| VERIFICATION HELPERS
|--------------------------------------------------------------------------
*/

/*
|--------------------------------------------------------------------------
| Validate user challenge context
|--------------------------------------------------------------------------
*/

const validateUserChallengeContext = (
  userChallengeId
) => {
  if (!userChallengeId) {
    throw new Error(
      'User challenge ID is required'
    );
  }

  if (!isValidObjectId(userChallengeId)) {
    throw new Error(
      'Invalid user challenge ID'
    );
  }
};

/*
|--------------------------------------------------------------------------
| LEARNING COMPLETE
|--------------------------------------------------------------------------
*/

export const verifyLearningComplete = async (
  userId,
  task,
  userChallengeId,
  joinedAt
) => {
  /*
  |--------------------------------------------------------------------------
  | Validate context
  |--------------------------------------------------------------------------
  */

  if (!userId) {
    throw new Error(
      'User ID is required'
    );
  }

  validateUserChallengeContext(
    userChallengeId
  );

  /*
  |--------------------------------------------------------------------------
  | Validate task
  |--------------------------------------------------------------------------
  */

  if (!task?._id) {
    throw new Error(
      'Challenge task is required'
    );
  }

  if (
    task.type !==
    'LEARNING_COMPLETE'
  ) {
    throw new Error(
      'Invalid task type for learning verification'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Target
  |--------------------------------------------------------------------------
  */

  const target =
    Number(task.target) > 0
      ? Number(task.target)
      : 1;

  /*
  |--------------------------------------------------------------------------
  | Learning identity
  |--------------------------------------------------------------------------
  |
  | There is currently no separate Learning model in the project.
  | Therefore this challenge task acts as the learning activity identity.
  |
  |--------------------------------------------------------------------------
  */

  const learningId =
    task._id;

  /*
  |--------------------------------------------------------------------------
  | Find completion for THIS challenge task
  |--------------------------------------------------------------------------
  */

  const progress =
    await UserLearningProgress.findOne({
      userId,

      learningId,

      status:
        'completed',

      ...(joinedAt
        ? {
            completedAt: {
              $gte: joinedAt,
            },
          }
        : {}),
    })
      .sort({
        completedAt: -1,
      })
      .lean();

  /*
  |--------------------------------------------------------------------------
  | Not completed
  |--------------------------------------------------------------------------
  */

  if (!progress) {
    return {
      currentProgress: 0,

      evidenceType:
        'learning_progress',

      evidenceId: null,
    };
  }

  /*
  |--------------------------------------------------------------------------
  | Completed
  |--------------------------------------------------------------------------
  */

  return {
    currentProgress:
      Math.min(
        1,
        target
      ),

    evidenceType:
      'learning_progress',

    evidenceId:
      progress._id,
  };
};

/*
|--------------------------------------------------------------------------
| DAILY CHECK-IN
|--------------------------------------------------------------------------
*/

export const verifyDailyCheckin =
  async (
    userId,
    task,
    userChallengeId,
    joinedAt
  ) => {
    validateUserChallengeContext(
      userChallengeId
    );

    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    const today =
      startOfDay();

    const checkin =
      await DailyCheckin.findOne({
        userId,

        checkinDate: {
          $gte:
            startOfDay(today),

          $lte:
            endOfDay(today),
        },

        ...(joinedAt
          ? {
              checkedInAt: {
                $gte: joinedAt,
              },
            }
          : {}),
      })
        .sort({
          checkedInAt: -1,
        })
        .lean();

    if (!checkin) {
      return {
        currentProgress: 0,

        evidenceType:
          'daily_checkin',

        evidenceId: null,
      };
    }

    return {
      currentProgress:
        Math.min(1, target),

      evidenceType:
        'daily_checkin',

      evidenceId:
        checkin._id,
    };
  };

/*
|--------------------------------------------------------------------------
| STREAK
|--------------------------------------------------------------------------
*/

export const verifyStreak =
  async (
    userId,
    task,
    userChallengeId
  ) => {
    validateUserChallengeContext(
      userChallengeId
    );

    const streak =
      await UserStreak.findOne({
        userId,
      }).lean();

    const currentStreak =
      Number(
        streak?.currentStreak
      ) || 0;

    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    return {
      currentProgress:
        Math.min(
          currentStreak,
          target
        ),

      evidenceType:
        'user_streak',

      evidenceId:
        streak?._id || null,
    };
  };

/*
|--------------------------------------------------------------------------
| BATTLE PARTICIPATION
|--------------------------------------------------------------------------
*/

export const verifyBattleParticipation =
  async (
    userId,
    task
  ) => {
    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    const participant =
      await BattleParticipant.findOne({
        userId,

        status: {
          $in: [
            'joined',
            'active',
            'completed',
          ],
        },
      })
        .sort({
          joinedAt: -1,
        })
        .lean();

    const currentProgress =
      participant ? 1 : 0;

    return {
      currentProgress:
        Math.min(
          currentProgress,
          target
        ),

      evidenceType:
        'battle_participant',

      evidenceId:
        participant?._id || null,
    };
  };

/*
|--------------------------------------------------------------------------
| BATTLE WIN
|--------------------------------------------------------------------------
*/

export const verifyBattleWin =
  async (
    userId,
    task
  ) => {
    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    const participant =
      await BattleParticipant.findOne({
        userId,

        result:
          'winner',

        status:
          'completed',
      })
        .sort({
          completedAt: -1,
        })
        .lean();

    const currentProgress =
      participant ? 1 : 0;

    return {
      currentProgress:
        Math.min(
          currentProgress,
          target
        ),

      evidenceType:
        'battle_win',

      evidenceId:
        participant?._id || null,
    };
  };

/*
|--------------------------------------------------------------------------
| TEAM JOIN
|--------------------------------------------------------------------------
*/

export const verifyTeamJoin =
  async (
    userId,
    task
  ) => {
    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    const member =
      await TeamMember.findOne({
        userId,

        status:
          'active',
      })
        .sort({
          joinedAt: -1,
        })
        .lean();

    const currentProgress =
      member ? 1 : 0;

    return {
      currentProgress:
        Math.min(
          currentProgress,
          target
        ),

      evidenceType:
        'team_member',

      evidenceId:
        member?._id || null,
    };
  };

/*
|--------------------------------------------------------------------------
| TEAM CONTRIBUTION
|--------------------------------------------------------------------------
*/

export const verifyTeamContribution =
  async (
    userId,
    task
  ) => {
    const target =
      Number(task?.target) > 0
        ? Number(task.target)
        : 1;

    const contribution =
      await TeamContribution.findOne({
        userId,
      })
        .sort({
          contributedAt: -1,
        })
        .lean();

    const value =
      Number(
        contribution?.value
      ) || 0;

    return {
      currentProgress:
        Math.min(
          value,
          target
        ),

      evidenceType:
        'team_contribution',

      evidenceId:
        contribution?._id || null,
    };
  };

/*
|--------------------------------------------------------------------------
| GET STREAK
|--------------------------------------------------------------------------
*/

export const getStreak =
  async (
    req,
    res
  ) => {
    try {
      const streak =
        await UserStreak.findOne({
          userId:
            req.user._id,
        });

      return res
        .status(200)
        .json({
          success: true,

          message:
            'Streak retrieved successfully',

          data: {
            streak,
          },
        });
    } catch (error) {
      return res
        .status(500)
        .json({
          success: false,

          message:
            'Failed to retrieve streak',

          error:
            error.message,
        });
    }
  };