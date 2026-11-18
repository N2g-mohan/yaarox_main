import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import User from '../models/User.js';
import RoxTransaction from '../models/RoxTransaction.js';

import {
  syncMonthlyDailyProgress,
} from './monthlyChallengeDailyProgressService.js';

/*
|--------------------------------------------------------------------------
| FINALIZE MONTHLY CHALLENGE
|--------------------------------------------------------------------------
|
| Final reward is issued only when:
|
| 1. Challenge exists
| 2. Challenge is monthly
| 3. User has joined
| 4. Monthly window has expired
| 5. Every day is completed
| 6. Reward has not already been claimed
|
|--------------------------------------------------------------------------
*/

export const finalizeMonthlyChallenge = async (
  userId,
  challengeId,
  now = new Date()
) => {
  const session =
    await mongoose.startSession();

  try {
    let result;

    await session.withTransaction(
      async () => {
        /*
        |--------------------------------------------------------------------------
        | 1. Validate IDs
        |--------------------------------------------------------------------------
        */

        if (
          !mongoose.Types.ObjectId.isValid(
            userId
          )
        ) {
          throw new Error(
            'Invalid user ID'
          );
        }

        if (
          !mongoose.Types.ObjectId.isValid(
            challengeId
          )
        ) {
          throw new Error(
            'Invalid challenge ID'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 2. Load challenge
        |--------------------------------------------------------------------------
        */

        const challenge =
          await ChallengeTemplate.findById(
            challengeId
          )
            .select(
              'title duration durationUnit startAt endAt totalRoxReward totalXpReward'
            )
            .session(session);

        if (!challenge) {
          throw new Error(
            'Challenge not found'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 3. Monthly-only guard
        |--------------------------------------------------------------------------
        */

        if (
          challenge.durationUnit !==
          'monthly'
        ) {
          throw new Error(
            'This is not a monthly challenge'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 4. Load UserChallenge
        |--------------------------------------------------------------------------
        */

        const userChallenge =
          await UserChallenge.findOne({
            userId,
            challengeId,
          }).session(session);

        if (!userChallenge) {
          throw new Error(
            'You have not joined this challenge'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 5. Already claimed
        |--------------------------------------------------------------------------
        */

        if (
          userChallenge.rewardClaimed ===
          true
        ) {
          result = {
            alreadyCompleted: true,

            rewardIssued: false,

            alreadyRewarded: true,

            eligibleForCompletion:
              true,

            challenge,

            userChallenge,

            completedDays:
              userChallenge.totalTaskCount,

            totalDays:
              userChallenge.totalTaskCount,

            reward: {
              issued: false,

              alreadyIssued: true,

              roxReward: 0,

              xpReward: 0,

              newRoxBalance: null,

              newXp: null,

              message:
                'Monthly challenge reward already claimed',
            },

            message:
              'Monthly challenge already completed and reward claimed',
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 6. Abandoned guard
        |--------------------------------------------------------------------------
        */

        if (
          userChallenge.status ===
          'abandoned'
        ) {
          throw new Error(
            'Challenge has been abandoned'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 7. Sync authoritative monthly progress
        |--------------------------------------------------------------------------
        |
        | This also marks missed days and recalculates
        | completed days from DB state.
        |--------------------------------------------------------------------------
        */

        const progress =
          await syncMonthlyDailyProgress({
            userId,

            userChallengeId:
              userChallenge._id,

            challengeId,

            session,

            now,
          });

        /*
        |--------------------------------------------------------------------------
        | 8. Challenge window must be finished
        |--------------------------------------------------------------------------
        */

        if (
          !progress.challengeWindowExpired
        ) {
          result = {
            alreadyCompleted: false,

            rewardIssued: false,

            alreadyRewarded: false,

            eligibleForCompletion:
              false,

            challenge,

            userChallenge,

            completedDays:
              progress.completedDays,

            totalDays:
              progress.totalDays,

            reward: {
              issued: false,

              alreadyIssued: false,

              roxReward: 0,

              xpReward: 0,

              newRoxBalance: null,

              newXp: null,

              message: null,
            },

            message:
              'Monthly challenge cannot be completed before the challenge window ends',
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 9. All days must be completed
        |--------------------------------------------------------------------------
        */

        if (
          !progress.allDaysCompleted
        ) {
          result = {
            alreadyCompleted: false,

            rewardIssued: false,

            alreadyRewarded: false,

            eligibleForCompletion:
              false,

            challenge,

            userChallenge,

            completedDays:
              progress.completedDays,

            totalDays:
              progress.totalDays,

            reward: {
              issued: false,

              alreadyIssued: false,

              roxReward: 0,

              xpReward: 0,

              newRoxBalance: null,

              newXp: null,

              message: null,
            },

            message:
              'Monthly challenge cannot be completed until all days are completed',
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 10. Load user
        |--------------------------------------------------------------------------
        */

        const user =
          await User.findById(
            userId
          )
            .select(
              '_id roxBalance xp'
            )
            .session(session);

        if (!user) {
          throw new Error(
            'User not found'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 11. Read final reward ONLY from ChallengeTemplate
        |--------------------------------------------------------------------------
        */

        const roxReward =
          Math.max(
            0,
            Number(
              challenge.totalRoxReward
            ) || 0
          );

        const xpReward =
          Math.max(
            0,
            Number(
              challenge.totalXpReward
            ) || 0
          );

        /*
        |--------------------------------------------------------------------------
        | 12. Current balances
        |--------------------------------------------------------------------------
        */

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
        | 13. Update user balance
        |--------------------------------------------------------------------------
        */

        if (
          roxReward > 0 ||
          xpReward > 0
        ) {
          user.roxBalance =
            newRoxBalance;

          user.xp =
            newXp;

          await user.save({
            session,
          });
        }

        /*
        |--------------------------------------------------------------------------
        | 14. Create final ROX ledger
        |--------------------------------------------------------------------------
        */

        if (
          roxReward > 0
        ) {
          await RoxTransaction.create(
            [
              {
                userId,

                type:
                  'challenge_reward',

                amount:
                  roxReward,

                sourceId:
                  userChallenge._id,

                sourceType:
                  'UserChallenge',

                balanceAfter:
                  newRoxBalance,

                description:
                  `Monthly challenge reward: ${challenge.title}`,

                idempotencyKey:
                  `challenge_reward:${userChallenge._id}`,
              },
            ],
            {
              session,
            }
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 15. Update challenge reward totals
        |--------------------------------------------------------------------------
        */

        userChallenge.totalRoxEarned =
          Number(
            userChallenge.totalRoxEarned
          ) + roxReward;

        userChallenge.totalXpEarned =
          Number(
            userChallenge.totalXpEarned
          ) + xpReward;

        /*
        |--------------------------------------------------------------------------
        | 16. Complete challenge
        |--------------------------------------------------------------------------
        */

        userChallenge.status =
          'completed';

        userChallenge.completedAt =
          new Date();

        userChallenge.completedTaskCount =
          progress.totalDays;

        userChallenge.totalTaskCount =
          progress.totalDays;

        /*
        |--------------------------------------------------------------------------
        | 17. Claim reward
        |--------------------------------------------------------------------------
        */

        userChallenge.rewardClaimed =
          true;

        userChallenge.rewardClaimedAt =
          new Date();

        await userChallenge.save({
          session,
        });

        /*
        |--------------------------------------------------------------------------
        | 18. Return result
        |--------------------------------------------------------------------------
        */

        result = {
          alreadyCompleted: false,

          rewardIssued: true,

          alreadyRewarded: false,

          eligibleForCompletion:
            true,

          challenge,

          userChallenge,

          completedDays:
            progress.completedDays,

          totalDays:
            progress.totalDays,

          reward: {
            issued: true,

            alreadyIssued: false,

            roxReward,

            xpReward,

            newRoxBalance,

            newXp,

            message:
              'Monthly challenge reward issued successfully',
          },

          message:
            'Monthly challenge completed and reward processed successfully',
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
  } catch (error) {
    console.error(
      'finalizeMonthlyChallenge transaction failed:',
      error
    );

    throw error;
  } finally {
    await session.endSession();
  }
};

export default {
  finalizeMonthlyChallenge,
};