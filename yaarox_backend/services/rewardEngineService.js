import mongoose from 'mongoose';

import User from '../models/User.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeTask from '../models/UserChallengeTask.js';
import RoxTransaction from '../models/RoxTransaction.js';

/**
 * ============================================================================
 * REWARD ENGINE
 * ============================================================================
 *
 * Production guarantees:
 *
 * 1. Reward values ONLY come from ChallengeTask.
 * 2. Client can NEVER provide ROX / XP values.
 * 3. One UserChallengeTask can receive its reward only once.
 * 4. User balance + ROX ledger + challenge totals +
 *    reward state are updated atomically.
 * 5. MongoDB transaction rollback protects against partial writes.
 * 6. idempotencyKey protects the ROX ledger.
 *
 * The function supports TWO modes:
 *
 * A) Called without session:
 *    - Reward Engine creates its own transaction.
 *
 * B) Called with session:
 *    - Reward Engine participates in the caller's transaction.
 *
 * This allows verifyTask() to make task verification,
 * reward processing and challenge completion atomic.
 * ============================================================================
 */

export const issueTaskReward = async ({
  userId,
  userChallengeTaskId,
  task,
  session = null,
}) => {
  /*
  |--------------------------------------------------------------------------
  | Input validation
  |--------------------------------------------------------------------------
  */

  if (!userId) {
    throw new Error('User ID is required');
  }

  if (!userChallengeTaskId) {
    throw new Error(
      'User challenge task ID is required'
    );
  }

  if (!task?._id) {
    throw new Error(
      'Challenge task is required'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Internal reward operation
  |--------------------------------------------------------------------------
  |
  | Everything inside this function uses the provided session.
  |
  */

  const executeReward = async (
    activeSession
  ) => {
    /*
    |--------------------------------------------------------------------------
    | 1. Load UserChallengeTask
    |--------------------------------------------------------------------------
    */

    const userTask =
      await UserChallengeTask.findOne({
        _id: userChallengeTaskId,
        userId,
      }).session(activeSession);

    if (!userTask) {
      throw new Error(
        'User challenge task not found'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 2. Idempotency protection
    |--------------------------------------------------------------------------
    */

    if (userTask.rewardIssued === true) {
      return {
        issued: false,
        alreadyIssued: true,

        roxReward: 0,
        xpReward: 0,

        newRoxBalance: null,
        newXp: null,

        rewardIssuedAt:
          userTask.rewardIssuedAt,

        message:
          'Task reward already issued',
      };
    }

    /*
    |--------------------------------------------------------------------------
    | 3. Task must be completed
    |--------------------------------------------------------------------------
    */

    if (
      userTask.status !==
      'completed'
    ) {
      throw new Error(
        'Task must be completed before reward can be issued'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 4. Read reward ONLY from ChallengeTask
    |--------------------------------------------------------------------------
    */

    const roxReward = Math.max(
      0,
      Number(task.roxReward) || 0
    );

    const xpReward = Math.max(
      0,
      Number(task.xpReward) || 0
    );

    /*
    |--------------------------------------------------------------------------
    | 5. Load user
    |--------------------------------------------------------------------------
    */

    const user =
      await User.findById(userId)
        .select(
          '_id roxBalance xp'
        )
        .session(activeSession);

    if (!user) {
      throw new Error(
        'User not found'
      );
    }

    const currentRoxBalance =
      Number(
        user.roxBalance
      ) || 0;

    const currentXp =
      Number(user.xp) || 0;

    const newRoxBalance =
      currentRoxBalance +
      roxReward;

    const newXp =
      currentXp +
      xpReward;

    /*
    |--------------------------------------------------------------------------
    | 6. Update User balance
    |--------------------------------------------------------------------------
    */

    if (
      roxReward > 0 ||
      xpReward > 0
    ) {
      user.roxBalance =
        newRoxBalance;

      user.xp = newXp;

      await user.save({
        session: activeSession,
      });
    }

    /*
    |--------------------------------------------------------------------------
    | 7. Create ROX ledger transaction
    |--------------------------------------------------------------------------
    */

    if (roxReward > 0) {
      const idempotencyKey =
        `task_reward:${userTask._id.toString()}`;

      await RoxTransaction.create(
        [
          {
            userId,

            type:
              'task_reward',

            amount:
              roxReward,

            sourceId:
              userTask._id,

            sourceType:
              'UserChallengeTask',

            balanceAfter:
              newRoxBalance,

            description:
              `ROX reward for challenge task: ${task.title}`,

            idempotencyKey,
          },
        ],
        {
          session:
            activeSession,
        }
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 8. Update UserChallenge totals
    |--------------------------------------------------------------------------
    */

    const challengeUpdate =
      await UserChallenge.updateOne(
        {
          _id:
            userTask.userChallengeId,

          userId,
        },
        {
          $inc: {
            totalRoxEarned:
              roxReward,

            totalXpEarned:
              xpReward,
          },
        },
        {
          session:
            activeSession,
        }
      );

    if (
      challengeUpdate.matchedCount !== 1
    ) {
      throw new Error(
        'User challenge not found'
      );
    }

    /*
    |--------------------------------------------------------------------------
    | 9. Mark reward as issued
    |--------------------------------------------------------------------------
    */

    userTask.rewardIssued =
      true;

    userTask.rewardIssuedAt =
      new Date();

    await userTask.save({
      session:
        activeSession,
    });

    /*
    |--------------------------------------------------------------------------
    | 10. Return reward result
    |--------------------------------------------------------------------------
    */

    return {
      issued: true,
      alreadyIssued: false,

      roxReward,
      xpReward,

      newRoxBalance,
      newXp,

      rewardIssuedAt:
        userTask.rewardIssuedAt,

      message:
        'Task reward issued successfully',
    };
  };

  /*
  |--------------------------------------------------------------------------
  | Existing transaction supplied by caller
  |--------------------------------------------------------------------------
  |
  | verifyTask() will use this path.
  |
  */

  if (session) {
    return executeReward(session);
  }

  /*
  |--------------------------------------------------------------------------
  | Standalone transaction
  |--------------------------------------------------------------------------
  |
  | This keeps the Reward Engine safe if another backend service
  | calls it directly in the future.
  |
  */

  const ownSession =
    await mongoose.startSession();

  try {
    let result;

    await ownSession.withTransaction(
      async () => {
        result =
          await executeReward(
            ownSession
          );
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
  } catch (error) {
    console.error(
      'Reward Engine transaction failed:',
      error
    );

    throw error;
  } finally {
    await ownSession.endSession();
  }
};

export default {
  issueTaskReward,
};