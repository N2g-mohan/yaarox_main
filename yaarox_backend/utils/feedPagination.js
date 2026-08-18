import mongoose from 'mongoose';
import { feedConfig } from '../config/feed.js';

const PUBLIC_VISIBILITY_EXCLUSIONS = /private|follower|follow|friend|close/i;

export class InvalidFeedCursorError extends Error {
  constructor() {
    super('Invalid feed cursor');
    this.name = 'InvalidFeedCursorError';
  }
}

export const parseFeedLimit = (rawLimit) => {
  if (rawLimit === undefined) return feedConfig.defaultPageSize;

  const value = Number(rawLimit);
  if (!Number.isInteger(value) || value <= 0) {
    const error = new Error('Limit must be a positive integer');
    error.statusCode = 400;
    throw error;
  }

  return Math.min(value, feedConfig.maxPageSize);
};

const toObjectId = (value) => {
  if (!value || !mongoose.Types.ObjectId.isValid(value)) return null;
  return new mongoose.Types.ObjectId(value);
};

export const buildFeedVisibilityFilter = ({ viewerId, followingIds = [] }) => {
  const viewerObjectId = toObjectId(viewerId);
  const followingObjectIds = followingIds.map(toObjectId).filter(Boolean);
  const publicContent = {
    $nor: [{ visibility: { $regex: PUBLIC_VISIBILITY_EXCLUSIONS } }],
  };
  const visibilityFilter = [publicContent];

  if (viewerObjectId) {
    visibilityFilter.push({ userId: viewerObjectId });
  }

  if (viewerObjectId && followingObjectIds.length > 0) {
    visibilityFilter.push({
      userId: { $in: followingObjectIds },
      visibility: { $regex: /follower|follow|friend|close/i },
    });
  }

  return { $or: visibilityFilter };
};

export const buildFeedCursorFilter = (cursor) => ({
  $or: [
    { createdAt: { $lt: cursor.createdAt } },
    { createdAt: cursor.createdAt, _id: { $lt: cursor.id } },
  ],
});

export const encodeFeedCursor = (record) => {
  const createdAt = record.createdAt instanceof Date
    ? record.createdAt
    : new Date(record.createdAt);
  const id = record._id?.toString();

  if (!id || !mongoose.Types.ObjectId.isValid(id) || Number.isNaN(createdAt.getTime())) {
    throw new Error('Unable to create feed cursor');
  }

  const value = JSON.stringify({
    v: 1,
    createdAt: createdAt.toISOString(),
    id,
  });
  return Buffer.from(value).toString('base64url');
};

export const decodeFeedCursor = (value) => {
  try {
    if (typeof value !== 'string' || value.length === 0 || value.length > 512) {
      throw new Error();
    }

    const decoded = JSON.parse(Buffer.from(value, 'base64url').toString('utf8'));
    const createdAt = new Date(decoded.createdAt);
    const id = toObjectId(decoded.id);

    if (
      decoded.v !== 1 ||
      !id ||
      Number.isNaN(createdAt.getTime()) ||
      decoded.createdAt !== createdAt.toISOString()
    ) {
      throw new Error();
    }

    return { createdAt, id };
  } catch {
    throw new InvalidFeedCursorError();
  }
};

export const buildFeedPage = (records, limit) => {
  const hasMore = records.length > limit;
  const items = records.slice(0, limit);
  const nextCursor = hasMore && items.length > 0
    ? encodeFeedCursor(items[items.length - 1])
    : null;

  return { items, nextCursor, hasMore };
};

export const isFeedQueryTimeout = (error) => (
  error?.code === 50 ||
  error?.message?.toLowerCase?.().includes('maxtimems')
);

export const feedSort = { createdAt: -1, _id: -1 };
