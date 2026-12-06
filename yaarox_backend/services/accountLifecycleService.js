import mongoose from 'mongoose';
import Post from '../models/Post.js';
import Reel from '../models/Reel.js';
import Story from '../models/Story.js';

const transactionUnavailable = (error) =>
  error?.code === 20 ||
  (error?.codeName === 'IllegalOperation' &&
    /transaction|replica set/i.test(error?.message || ''));

export const runAccountLifecycleUnitOfWork = async (work) => {
  const session = await mongoose.startSession();
  try {
    let result;
    await session.withTransaction(async () => {
      result = await work(session);
    });
    return result;
  } catch (error) {
    if (!transactionUnavailable(error)) throw error;
    return work(undefined);
  } finally {
    await session.endSession();
  }
};

const runSequentially = async (operations) => {
  for (const operation of operations) {
    await operation();
  }
};

const moveLikesToHidden = async (Model, userId, session) => {
  await runSequentially([
    () => Model.updateMany(
      { likedBy: userId, likes: { $gt: 0 } },
      {
        $pull: { likedBy: userId },
        $addToSet: { deactivatedLikes: userId },
        $inc: { likes: -1 },
      },
      session ? { session } : {},
    ),
    () => Model.updateMany(
      {
        likedBy: userId,
        $or: [{ likes: { $lte: 0 } }, { likes: { $exists: false } }],
      },
      {
        $pull: { likedBy: userId },
        $addToSet: { deactivatedLikes: userId },
      },
      session ? { session } : {},
    ),
  ]);
};

const restoreLikes = async (Model, userId, session) => {
  await Model.updateMany(
    { deactivatedLikes: userId },
    {
      $pull: { deactivatedLikes: userId },
      $addToSet: { likedBy: userId },
      $inc: { likes: 1 },
    },
    session ? { session } : {},
  );
};

const moveDislikesToHidden = async (userId, session) => {
  await runSequentially([
    () => Story.updateMany(
      { dislikedBy: userId, dislikes: { $gt: 0 } },
      {
        $pull: { dislikedBy: userId },
        $addToSet: { deactivatedDislikes: userId },
        $inc: { dislikes: -1 },
      },
      session ? { session } : {},
    ),
    () => Story.updateMany(
      {
        dislikedBy: userId,
        $or: [{ dislikes: { $lte: 0 } }, { dislikes: { $exists: false } }],
      },
      {
        $pull: { dislikedBy: userId },
        $addToSet: { deactivatedDislikes: userId },
      },
      session ? { session } : {},
    ),
  ]);
};

export const hideAccountContent = async (rawUserId, session) => {
  const userId = new mongoose.Types.ObjectId(rawUserId);
  const options = session ? { session } : {};
  await runSequentially([
    () => Post.updateMany({ userId }, { $set: { isAuthorDeactivated: true } }, options),
    () => Reel.updateMany({ userId }, { $set: { isAuthorDeactivated: true } }, options),
    () => Story.updateMany({ userId }, { $set: { isAuthorDeactivated: true } }, options),
    () => Post.updateMany(
      { 'comments.userId': userId },
      { $set: { 'comments.$[comment].isAuthorDeactivated': true } },
      { arrayFilters: [{ 'comment.userId': userId }], ...options },
    ),
    () => Reel.updateMany(
      { 'comments.userId': userId },
      { $set: { 'comments.$[comment].isAuthorDeactivated': true } },
      { arrayFilters: [{ 'comment.userId': userId }], ...options },
    ),
    () => Story.updateMany(
      { 'replies.userId': userId },
      { $set: { 'replies.$[reply].isAuthorDeactivated': true } },
      { arrayFilters: [{ 'reply.userId': userId }], ...options },
    ),
    () => moveLikesToHidden(Post, userId, session),
    () => moveLikesToHidden(Reel, userId, session),
    () => moveLikesToHidden(Story, userId, session),
    () => moveDislikesToHidden(userId, session),
  ]);
};

export const restoreAccountContent = async (rawUserId, session) => {
  const userId = new mongoose.Types.ObjectId(rawUserId);
  const options = session ? { session } : {};
  await runSequentially([
    () => Post.updateMany({ userId }, { $set: { isAuthorDeactivated: false } }, options),
    () => Reel.updateMany({ userId }, { $set: { isAuthorDeactivated: false } }, options),
    () => Story.updateMany({ userId }, { $set: { isAuthorDeactivated: false } }, options),
    () => Post.updateMany(
      { 'comments.userId': userId },
      { $set: { 'comments.$[comment].isAuthorDeactivated': false } },
      { arrayFilters: [{ 'comment.userId': userId }], ...options },
    ),
    () => Reel.updateMany(
      { 'comments.userId': userId },
      { $set: { 'comments.$[comment].isAuthorDeactivated': false } },
      { arrayFilters: [{ 'comment.userId': userId }], ...options },
    ),
    () => Story.updateMany(
      { 'replies.userId': userId },
      { $set: { 'replies.$[reply].isAuthorDeactivated': false } },
      { arrayFilters: [{ 'reply.userId': userId }], ...options },
    ),
    () => restoreLikes(Post, userId, session),
    () => restoreLikes(Reel, userId, session),
    () => restoreLikes(Story, userId, session),
    () => Story.updateMany(
      { deactivatedDislikes: userId },
      {
        $pull: { deactivatedDislikes: userId },
        $addToSet: { dislikedBy: userId },
        $inc: { dislikes: 1 },
      },
      options,
    ),
  ]);
};
