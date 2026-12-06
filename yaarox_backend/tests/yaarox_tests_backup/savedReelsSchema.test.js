import assert from 'node:assert/strict';
import test from 'node:test';
import mongoose from 'mongoose';
import User from '../models/User.js';

test('users persist saved reels as Reel references', () => {
  const reelId = new mongoose.Types.ObjectId();
  const user = new User({ savedReels: [reelId] });

  assert.equal(User.schema.path('savedReels').caster.options.ref, 'Reel');
  assert.equal(user.savedReels[0].toString(), reelId.toString());
});
