import mongoose from "mongoose";

const PostSchema = new mongoose.Schema(
  {
    // ===========================
    // USER
    // ===========================
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    isAuthorDeactivated: {
      type: Boolean,
      default: false,
      index: true,
    },
    // ===========================
    // POST CONTENT
    // ===========================
    caption: {
      type: String,
      default: "",
      maxlength: 3000,
    },

    category: {
      type: String,
      default: "",
      trim: true,
    },

    // ===========================
    // HASHTAGS
    // ===========================
    hashtags: [{
      type: String,
      lowercase: true,
      trim: true,
    }],
    
    // ===========================
    // POST IMAGES
    // ===========================
    media: [
      {
        url: {
          type: String,
          required: true,
        },

        publicId: {
          type: String,
          default: "",
        },

        size: {
          type: Number,
          default: 0,
        },

        width: {
          type: Number,
          default: 0,
        },

        height: {
          type: Number,
          default: 0,
        },

        format: {
          type: String,
          default: "",
        },
         order: {
          type: Number,
          default: 0,
        },

        alt: {
          type: String,
          default: "",
        },
      },
    ],

    // ===========================
    // LOCATION
    // ===========================
    location: {
      name: {
        type: String,
        default: "",
      },

      latitude: {
        type: Number,
        default: null,
      },

      longitude: {
        type: Number,
        default: null,
      },
    },

    // ===========================
    // MENTIONS
    // ===========================
    mentions: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
      },
    ],

    // ===========================
    // POST SETTINGS
    // ===========================
    visibility: {
      type: String,
      enum: ["public", "followers", "private"],
      default: "public",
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

    // ===========================
    // LIKES
    // ===========================
    likes: {
      type: Number,
      default: 0,
    },

    likedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
      },
    ],
    deactivatedLikes: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
      },
    ],

    // ===========================
    // COMMENTS
    // ===========================
    commentsCount: {
      type: Number,
      default: 0,
    },

    comments: [
      {
        userId: {
          type: mongoose.Schema.Types.ObjectId,
          ref: "User",
        },
        isAuthorDeactivated: {
          type: Boolean,
          default: false,
        },

        comment: {
          type: String,
          required: true,
        },

        createdAt: {
          type: Date,
          default: Date.now,
        },
      },
    ],

    // ===========================
    // SAVES
    // ===========================
    saveCount: {
      type: Number,
      default: 0,
    },

    // ===========================
    // SHARES
    // ===========================
    shareCount: {
      type: Number,
      default: 0,
    },

    // ===========================
    // VIEWS
    // ===========================
    views: {
      type: Number,
      default: 0,
    },

    viewsBy: [
      {
        userId: {
          type: mongoose.Schema.Types.ObjectId,
          ref: "User",
        },

        createdAt: {
          type: Date,
          default: Date.now,
        },
      },
    ],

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

    reach: {
      type: Number,
      default: 0,
    },

    impressions: {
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

    // ===========================
    // CONTENT PREFERENCES
    // ===========================
    interestedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
      },
    ],

    notInterestedBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: "User",
      },
    ],

    // ===========================
    // STATUS
    // ===========================
    isEdited: {
      type: Boolean,
      default: false,
    },

    isDeleted: {
      type: Boolean,
      default: false,
    },
  },
  {
    timestamps: true,
  }
);

PostSchema.index({ createdAt: -1, _id: -1 });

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
  PostSchema.pre(hook, excludeDeactivatedAuthors);
}

PostSchema.pre('aggregate', function (next) {
  if (this.options?.includeDeactivatedAuthors !== true) {
    this.pipeline().unshift({ $match: { isAuthorDeactivated: { $ne: true } } });
  }
  next();
});

export default mongoose.model("Post", PostSchema);