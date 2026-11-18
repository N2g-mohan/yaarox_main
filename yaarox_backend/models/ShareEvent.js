import mongoose from 'mongoose';

const shareEventSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    contentId: {
      type: mongoose.Schema.Types.ObjectId,
      required: true,
      index: true,
    },

    contentType: {
      type: String,
      enum: ['post', 'reel'],
      required: true,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

// Same user cannot create multiple challenge share proofs
// for the same content.
shareEventSchema.index(
  {
    userId: 1,
    contentId: 1,
    contentType: 1,
  },
  {
    unique: true,
    name: 'unique_user_content_share',
  }
);

// Fast challenge verification
shareEventSchema.index({
  userId: 1,
  createdAt: -1,
});

const ShareEvent = mongoose.model(
  'ShareEvent',
  shareEventSchema
);

export default ShareEvent;