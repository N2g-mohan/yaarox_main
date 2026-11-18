import mongoose from 'mongoose';

import ChallengeTemplate from '../models/ChallengeTemplate.js';
import UserChallenge from '../models/UserChallenge.js';
import UserChallengeDailyProgress from '../models/UserChallengeDailyProgress.js';
import User from '../models/User.js';
import RoxTransaction from '../models/RoxTransaction.js';

const TOTAL_DAYS = 7;

/*
|--------------------------------------------------------------------------
| Validate Challenge
|--------------------------------------------------------------------------
*/

const getValidSevenDayChallenge = async (
  userId,
  challengeId
) => {
  if (
    !mongoose.Types.ObjectId.isValid(
      challengeId
    )
  ) {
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
      'Challenge not found'
    );
  }

  if (
    challenge.duration !== TOTAL_DAYS ||
    challenge.durationUnit !== 'days'
  ) {
    throw new Error(
      'This is not a 7-day challenge'
    );
  }

  const userChallenge =
    await UserChallenge.findOne({
      userId,
      challengeId,
    });

  if (!userChallenge) {
    throw new Error(
      'You have not joined this challenge'
    );
  }

  return {
    challenge,
    userChallenge,
  };
};

/*
|--------------------------------------------------------------------------
| FINALIZE 7-DAY CHALLENGE
|--------------------------------------------------------------------------
*/

export const finalizeSevenDayChallenge = async (
  userId,
  challengeId
) => {
  /*
  |--------------------------------------------------------------------------
  | Validate IDs
  |--------------------------------------------------------------------------
  */

  if (
    !mongoose.Types.ObjectId.isValid(
      challengeId
    )
  ) {
    throw new Error(
      'Invalid challenge ID'
    );
  }

  if (
    !mongoose.Types.ObjectId.isValid(
      userId
    )
  ) {
    throw new Error(
      'Invalid user ID'
    );
  }

  /*
  |--------------------------------------------------------------------------
  | Start transaction
  |--------------------------------------------------------------------------
  */

  const session =
    await mongoose.startSession();

  try {
    let result;

    await session.withTransaction(
      async () => {
        /*
        |--------------------------------------------------------------------------
        | 1. Load challenge
        |--------------------------------------------------------------------------
        */

        const challenge =
          await ChallengeTemplate.findById(
            challengeId
          ).session(session);

        if (!challenge) {
          throw new Error(
            'Challenge not found'
          );
        }

        if (
          challenge.duration !== 7 ||
          challenge.durationUnit !==
            'days'
        ) {
          throw new Error(
            'This is not a 7-day challenge'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 2. Load user challenge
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
        | 3. Idempotency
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

            challenge,

            userChallenge,

            reward: {
              roxReward: 0,
              xpReward: 0,
              issued: false,
              alreadyIssued: true,
              message:
                '7-day challenge reward already claimed',
            },
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 4. Validate challenge state
        |--------------------------------------------------------------------------
        */

        if (
          userChallenge.status ===
          'abandoned'
        ) {
          throw new Error(
            'This challenge has been abandoned'
          );
        }

        if (
          userChallenge.status ===
          'expired'
        ) {
          throw new Error(
            'This challenge has expired'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 5. Check expiration
        |--------------------------------------------------------------------------
        */

        if (
          userChallenge.expiresAt &&
          new Date() >
            new Date(
              userChallenge.expiresAt
            )
        ) {
          userChallenge.status =
            'expired';

          await userChallenge.save({
            session,
          });

          throw new Error(
            'The challenge completion window has expired'
          );
        }

        /*
        |--------------------------------------------------------------------------
        | 6. Load all daily progress
        |--------------------------------------------------------------------------
        */

        const dailyProgress =
          await UserChallengeDailyProgress
            .find({
              userChallengeId:
                userChallenge._id,
            })
            .session(session)
            .lean();

        /*
        |--------------------------------------------------------------------------
        | 7. Verify every day
        |--------------------------------------------------------------------------
        */

        const completedDayNumbers =
          new Set(
            dailyProgress
              .filter(
                (day) =>
                  day.status ===
                  'completed'
              )
              .map(
                (day) =>
                  day.dayNumber
              )
          );

        const allSevenDaysCompleted =
          completedDayNumbers.size === 7;

        if (
          !allSevenDaysCompleted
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
              completedDayNumbers.size,

            totalDays: 7,

            reward: {
              roxReward: 0,
              xpReward: 0,
              issued: false,
              alreadyIssued: false,
              message: null,
            },

            message:
              'Challenge cannot be completed until all 7 days are completed',
          };

          return;
        }

        /*
        |--------------------------------------------------------------------------
        | 8. Load user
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
        | 9. Read final reward ONLY from challenge
        |--------------------------------------------------------------------------
        */

        const roxReward = Math.max(
          0,
          Number(
            challenge.totalRoxReward
          ) || 0
        );

        const xpReward = Math.max(
          0,
          Number(
            challenge.totalXpReward
          ) || 0
        );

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
        | 10. Update user balance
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
            session,
          });
        }

        /*
        |--------------------------------------------------------------------------
        | 11. Create final reward ledger
        |--------------------------------------------------------------------------
        */

        if (roxReward > 0) {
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
                  `7-day challenge reward: ${challenge.title}`,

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
        | 12. Update challenge reward totals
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
        | 13. Complete challenge
        |--------------------------------------------------------------------------
        */

        userChallenge.status =
          'completed';

        userChallenge.completedAt =
          new Date();

        userChallenge.completedTaskCount =
          userChallenge.totalTaskCount;

        /*
        |--------------------------------------------------------------------------
        | 14. Claim reward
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
        | 15. Return result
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

          completedDays: 7,

          totalDays: 7,

          reward: {
            issued: true,

            alreadyIssued: false,

            roxReward,

            xpReward,

            newRoxBalance,

            newXp,

            message:
              '7-day challenge reward issued successfully',
          },

          message:
            '7-day challenge completed and reward processed successfully',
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
      'finalizeSevenDayChallenge transaction failed:',
      error
    );

    throw error;
  } finally {
    await session.endSession();
  }
};