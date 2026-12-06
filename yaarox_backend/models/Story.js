import mongoose from 'mongoose';

const StorySchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    isAuthorDeactivated: {
      type: Boolean,
      default: false,
      index: true,
    },
    mediaUrl: {
      type: String,
      required: true,
    },
    mediaType: {
      type: String,
      enum: ['image', 'video'],
      required: true,
    },
    storageProvider: {
      type: String,
      enum: ['cloudinary'],
      default: 'cloudinary',
    },
    storageKey: {
      type: String,
      default: null,
    },
    publicId: {
      type: String,
      default: '',
    },
    thumbnailUrl: {
      type: String,
      default: null,
    },
    expiresInHours: {
      type: Number,
      min: 1,
      max: 168,
      default: 24,
    },
    replies: [
      {
        userId: {
          type: mongoose.Schema.Types.ObjectId,
          ref: 'User',
          required: true,
        },
        isAuthorDeactivated: {
          type: Boolean,
          default: false,
        },
        text: {
          type: String,
          required: true,
          maxlength: 500,
          trim: true,
        },
        createdAt: {
          type: Date,
          default: Date.now,
        },
      },
    ],
    likes: { type: Number, default: 0 },
    dislikes: { type: Number, default: 0 },
    likedBy: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    dislikedBy: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    deactivatedLikes: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    deactivatedDislikes: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    shares: { type: Number, default: 0 },
    expiresAt: {
      type: Date,
      required: true,
      index: { expireAfterSeconds: 0 },
    },
  },
  { timestamps: true },
);

StorySchema.index({ userId: 1, expiresAt: 1 });

export default mongoose.model('Story', StorySchema);
