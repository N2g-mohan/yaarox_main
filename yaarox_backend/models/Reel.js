import mongoose from 'mongoose';

const ReelSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'User ID is required'],
    },
    isAuthorDeactivated: {
      type: Boolean,
      default: false,
      index: true,
    },
    videoUrl: {
      type: String,
      required: [true, 'Video URL is required'],
    },
    thumbnailUrl: {
      type: String,
      default: null,
    },
    caption: {
      type: String,
      default: '',
      maxlength: 2200,
    },
    category: {
      type: String,
      default: '',
      trim: true,
    },
    hashtags: [
      {
        type: String,
        trim: true,
      },
    ],
    mentions: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    location: {
      type: String,
      default: '',
    },
    selectedAudio: {
      type: String,
      default: '',
    },
    textLayers: {
      type: mongoose.Schema.Types.Mixed,
      default: [],
    },
    stickerLayers: {
      type: mongoose.Schema.Types.Mixed,
      default: [],
    },
    selectedFilter: {
      type: String,
      default: '',
    },
    coverFrame: {
      type: mongoose.Schema.Types.Mixed,
      default: null,
    },
    visibility: {
      type: String,
      default: 'public',
    },
    allowComments: {
      type: Boolean,
      default: true,
    },
    allowLikes: {
      type: Boolean,
      default: true,
    },
    allowShare: {
      type: Boolean,
      default: true,
    },
    allowRemix: {
      type: Boolean,
      default: true,
    },
    likes: {
      type: Number,
      default: 0,
    },
    likedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    deactivatedLikes: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    commentsCount: {
      type: Number,
      default: 0,
    },
    comments: [
      {
        userId: {
          type: mongoose.Schema.Types.ObjectId,
          ref: 'User',
        },
        isAuthorDeactivated: {
          type: Boolean,
          default: false,
        },
        comment: String,
        createdAt: {
          type: Date,
          default: Date.now,
        },
      },
    ],
    shares: {
      type: Number,
      default: 0,
    },
    saves: {
      type: Number,
      default: 0,
    },
    views: {
      type: Number,
      default: 0,
    },
    uniqueViews: {
      type: Number,
      default: 0,
    },
    repeatViews: {
      type: Number,
      default: 0,
    },
    averageWatchTime: {
      type: Number,
      default: 0,
    },
    totalWatchTime: {
      type: Number,
      default: 0,
    },
    completionRate: {
      type: Number,
      default: 0,
    },
    rewatchCount: {
      type: Number,
      default: 0,
    },
    firstViewedAt: {
      type: Date,
      default: null,
    },

    lastViewedAt: {
      type: Date,
      default: null,
    },
    viewHistory: [
      {
        userId: {
          type: mongoose.Schema.Types.ObjectId,
          ref: 'User',
        },
        duration: {
          type: Number,
          default: 0,
        },
        createdAt: {
          type: Date,
          default: Date.now,
        },
      },
    ],
    reportCount: {
      type: Number,
      default: 0,
    },
    interestedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    notInterestedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    status: {
      type: String,
      enum: ['draft', 'published'],
      default: 'published',
    },
  },
  { timestamps: true }
);

const excludeDeactivatedAuthors = function (next) {
  if (this.getOptions?.().includeDeactivatedAuthors !== true) {
    this.where({ isAuthorDeactivated: { $ne: true } });
  }
  next();
};

for (const hook of [
  'find',
  'findOne',
  'countDocuments',
  'findOneAndUpdate',
  'findOneAndDelete',
]) {
  ReelSchema.pre(hook, excludeDeactivatedAuthors);
}

ReelSchema.pre('aggregate', function (next) {
  if (this.options?.includeDeactivatedAuthors !== true) {
    this.pipeline().unshift({ $match: { isAuthorDeactivated: { $ne: true } } });
  }
  next();
});

ReelSchema.index({ createdAt: -1, _id: -1 });

const Reel = mongoose.model('Reel', ReelSchema);
export default Reel;
