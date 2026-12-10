import assert from 'node:assert/strict';
import test from 'node:test';
import {
  approveFollowRequest,
  blockUser,
  followUser,
  hideAccountFromUser,
  removeFollowConnection,
  unhideAccountFromUser,
  unfollowUser,
  updateFollowerPermissions,
  updateProfileVisibility,
} from '../controllers/authController.js';
import Notification from '../models/Notification.js';
import User from '../models/User.js';
import {
  canViewProfileCategory,
  getProfileCategoryAccess,
} from '../utils/profileAccess.js';

const ownerId = '64b64c9946f7a9c10a000021';
const viewerId = '64b64c9946f7a9c10a000022';

const createResponse = () => ({
  statusCode: null,
  body: null,
  status(statusCode) {
    this.statusCode = statusCode;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

const mockFollowRequestDependencies = (t, users, pendingNotifications = []) => {
  const originalUserFindById = User.findById;
  const originalUserExists = User.exists;
  const originalNotificationCreate = Notification.create;
  const originalNotificationCountDocuments = Notification.countDocuments;
  const originalNotificationFind = Notification.find;
  const originalNotificationFindOneAndUpdate = Notification.findOneAndUpdate;
  const originalNotificationDeleteMany = Notification.deleteMany;
  const createdNotifications = [];
  const storedNotifications = [...pendingNotifications];

  t.after(() => {
    User.findById = originalUserFindById;
    User.exists = originalUserExists;
    Notification.create = originalNotificationCreate;
    Notification.countDocuments = originalNotificationCountDocuments;
    Notification.find = originalNotificationFind;
    Notification.findOneAndUpdate = originalNotificationFindOneAndUpdate;
    Notification.deleteMany = originalNotificationDeleteMany;
  });

  User.findById = (id) => {
    const user = users[String(id)];
    return {
      select: async () => user,
      then: (resolve, reject) => Promise.resolve(user).then(resolve, reject),
    };
  };
  User.exists = async () => true;
  Notification.create = async (document) => {
    const notification = {
      ...document,
      _id: `notification-${createdNotifications.length + 1}`,
      toObject() {
        return { ...this };
      },
    };
    createdNotifications.push(notification);
    storedNotifications.push(notification);
    return notification;
  };
  Notification.countDocuments = async () => storedNotifications.length;
  Notification.find = (filter) => ({
    select: async () => storedNotifications
      .filter((notification) =>
        notification.type === filter.type &&
        String(notification.userId) === String(filter.userId) &&
        String(notification.fromUserId) === String(filter.fromUserId),
      )
      .map(({ _id }) => ({ _id })),
  });
  Notification.findOneAndUpdate = async () => null;
  Notification.deleteMany = async ({ _id }) => {
    const deletedIds = new Set(_id.$in.map(String));
    const before = storedNotifications.length;
    for (let index = storedNotifications.length - 1; index >= 0; index -= 1) {
      if (deletedIds.has(String(storedNotifications[index]._id))) {
        storedNotifications.splice(index, 1);
      }
    }
    return { deletedCount: before - storedNotifications.length };
  };

  return { createdNotifications, storedNotifications };
};

test('private profiles reveal only explicitly permitted categories to followers', () => {
  const owner = {
    _id: ownerId,
    isPrivate: true,
    followersList: [viewerId],
    followerPermissions: [
      { userId: viewerId, permissions: ['posts', 'tagged'] },
    ],
  };
  const access = getProfileCategoryAccess(owner, viewerId);

  assert.equal(access.canViewPosts, true);
  assert.equal(access.canViewTagged, true);
  assert.equal(access.canViewReels, false);
  assert.equal(access.canViewFollowers, false);
  assert.equal(canViewProfileCategory(owner, ownerId, 'savedPosts'), true);

  owner.followersList = [];
  assert.equal(canViewProfileCategory(owner, viewerId, 'posts'), false);
  assert.equal(canViewProfileCategory(owner, viewerId, 'savedPosts'), false);
});

test('public profiles remain visible and saved content stays opt-in', () => {
  const owner = { _id: ownerId, isPrivate: false, followersList: [] };
  assert.equal(canViewProfileCategory(owner, viewerId, 'posts'), true);
  assert.equal(canViewProfileCategory(owner, viewerId, 'followers'), true);
  assert.equal(canViewProfileCategory(owner, viewerId, 'savedPosts'), false);
});

test('private follow requests notify the owner and can be cancelled', async (t) => {
  const account = {
    _id: ownerId,
    username: 'private-user',
    status: 'active',
    isPrivate: true,
    followersList: [],
    followRequests: [],
    async save() {},
  };
  const requester = {
    _id: viewerId,
    status: 'active',
    followingList: [],
    async save() {},
  };
  const { createdNotifications, storedNotifications } =
    mockFollowRequestDependencies(t, {
      [ownerId]: account,
      [viewerId]: requester,
    });

  const response = createResponse();
  await followUser(
    { user: { id: viewerId }, params: { userId: ownerId } },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.followRequestPending, true);
  assert.deepEqual(account.followRequests, [viewerId]);
  assert.deepEqual(account.followersList, []);
  assert.deepEqual(requester.followingList, []);
  assert.equal(createdNotifications.length, 1);
  assert.equal(createdNotifications[0].type, 'FOLLOW_REQUEST');
  assert.equal(String(createdNotifications[0].userId), ownerId);
  assert.equal(String(createdNotifications[0].fromUserId), viewerId);

  const repeatedResponse = createResponse();
  await followUser(
    { user: { id: viewerId }, params: { userId: ownerId } },
    repeatedResponse,
  );
  assert.equal(createdNotifications.length, 1);

  const cancelResponse = createResponse();
  await unfollowUser(
    { user: { id: viewerId }, params: { userId: ownerId } },
    cancelResponse,
  );
  assert.equal(cancelResponse.statusCode, 200);
  assert.equal(cancelResponse.body.followRequestPending, false);
  assert.deepEqual(account.followRequests, []);
  assert.deepEqual(storedNotifications, []);
});

test('a follow request is approved with only the selected permissions', async (t) => {
  const owner = {
    _id: ownerId,
    status: 'active',
    followRequests: [viewerId],
    followersList: [],
    followerPermissions: [],
    async save() {},
  };
  const requester = {
    _id: viewerId,
    status: 'active',
    followingList: [],
    async save() {},
  };
  const pendingNotification = {
    _id: 'request-notification',
    userId: ownerId,
    fromUserId: viewerId,
    type: 'FOLLOW_REQUEST',
  };
  const { createdNotifications, storedNotifications } =
    mockFollowRequestDependencies(
      t,
      { [ownerId]: owner, [viewerId]: requester },
      [pendingNotification],
    );

  const response = createResponse();
  await approveFollowRequest(
    {
      user: { id: ownerId },
      params: { requesterId: viewerId },
      body: { permissions: ['posts', 'tagged'] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.followersList, [viewerId]);
  assert.deepEqual(requester.followingList, [ownerId]);
  assert.deepEqual(owner.followRequests, []);
  assert.deepEqual(owner.followerPermissions[0].permissions, ['posts', 'tagged']);
  assert.deepEqual(
    createdNotifications.map((notification) => notification.type),
    ['FOLLOW_ACCEPTED'],
  );
  assert.deepEqual(
    storedNotifications.map((notification) => notification.type),
    ['FOLLOW_ACCEPTED'],
  );
});

test('removing a follow connection removes it from both users', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  const owner = {
    _id: ownerId,
    followersList: [viewerId],
    followingList: [viewerId],
    followRequests: [],
    followerPermissions: [
      { userId: viewerId, permissions: ['posts', 'reels'] },
    ],
    followers: 1,
    following: 1,
    async save() {},
  };
  const otherUser = {
    _id: viewerId,
    followersList: [ownerId],
    followingList: [ownerId],
    followRequests: [],
    followerPermissions: [
      { userId: ownerId, permissions: ['posts'] },
    ],
    followers: 1,
    following: 1,
    async save() {},
  };
  User.findById = async (id) =>
    String(id) === ownerId ? owner : otherUser;

  const response = createResponse();
  await removeFollowConnection(
    {
      user: { id: ownerId },
      params: { userId: viewerId },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.followersList, []);
  assert.deepEqual(owner.followingList, []);
  assert.deepEqual(owner.followerPermissions, []);
  assert.deepEqual(otherUser.followersList, []);
  assert.deepEqual(otherUser.followingList, []);
  assert.deepEqual(otherUser.followerPermissions, []);
  assert.equal(owner.followers, 0);
  assert.equal(owner.following, 0);
  assert.equal(otherUser.followers, 0);
  assert.equal(otherUser.following, 0);
});

test('hiding an account creates a one-way profile restriction', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  const owner = {
    _id: ownerId,
    hiddenUserIds: [],
    followersList: [viewerId],
    followingList: [viewerId],
    followers: 1,
    following: 1,
    async save() {},
  };
  const target = {
    _id: viewerId,
    hiddenUserIds: [],
    followersList: [ownerId],
    followingList: [ownerId],
    followers: 1,
    following: 1,
    async save() {},
  };
  User.findById = async (id) =>
    String(id) === ownerId ? owner : target;

  const response = createResponse();
  await hideAccountFromUser(
    {
      user: { id: ownerId },
      params: { userId: viewerId },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.hiddenUserIds, [viewerId]);
  assert.deepEqual(target.hiddenUserIds, []);
  assert.deepEqual(owner.followersList, [viewerId]);
  assert.deepEqual(owner.followingList, [viewerId]);
  assert.deepEqual(target.followersList, [ownerId]);
  assert.deepEqual(target.followingList, [ownerId]);
});

test('blocking a user persists the one-way block', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  const owner = {
    _id: ownerId,
    blockedUserIds: [],
    async save() {},
  };
  const target = { _id: viewerId };
  User.findById = (id) => {
    const user = String(id) === ownerId ? owner : target;
    return {
      select: async () => user,
      then: (resolve, reject) => Promise.resolve(user).then(resolve, reject),
    };
  };

  const response = createResponse();
  await blockUser(
    {
      user: { id: ownerId },
      params: { userId: viewerId },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.blockedUserIds, [viewerId]);
  assert.equal(target.blockedUserIds, undefined);
});

test('unhiding an account removes the one-way profile restriction', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  const owner = {
    _id: ownerId,
    hiddenUserIds: [viewerId],
    async save() {},
  };
  User.findById = async () => owner;

  const response = createResponse();
  await unhideAccountFromUser(
    {
      user: { id: ownerId },
      params: { userId: viewerId },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.hiddenUserIds, []);
});

test('profile visibility updates require a boolean value', async (t) => {
  const originalFindByIdAndUpdate = User.findByIdAndUpdate;
  t.after(() => {
    User.findByIdAndUpdate = originalFindByIdAndUpdate;
  });
  let savedVisibility;
  User.findByIdAndUpdate = (_id, update) => ({
    select: async () => {
      savedVisibility = update.$set.isPrivate;
      return { isPrivate: savedVisibility };
    },
  });

  const invalidResponse = createResponse();
  await updateProfileVisibility(
    { user: { id: ownerId }, body: { isPrivate: 'true' } },
    invalidResponse,
  );
  assert.equal(invalidResponse.statusCode, 400);

  const response = createResponse();
  await updateProfileVisibility(
    { user: { id: ownerId }, body: { isPrivate: true } },
    response,
  );
  assert.equal(response.statusCode, 200);
  assert.equal(savedVisibility, true);
});

test('permission updates can only target an existing follower', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });
  const owner = {
    _id: ownerId,
    followersList: [viewerId],
    followerPermissions: [],
    async save() {},
  };
  User.findById = async () => owner;

  const response = createResponse();
  await updateFollowerPermissions(
    {
      user: { id: ownerId },
      params: { followerId: viewerId },
      body: { permissions: ['reels', 'followers'] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(owner.followerPermissions[0].permissions, ['reels', 'followers']);
});
