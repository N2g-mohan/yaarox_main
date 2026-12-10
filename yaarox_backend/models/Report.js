import mongoose from 'mongoose';

const ReportSchema = new mongoose.Schema(
  {
    contentType: {
      type: String,
      enum: ['post', 'reel', 'group', 'user'],
      required: true,
      lowercase: true,
      trim: true,
    },
    contentId: {
      type: String,
      required: true,
      trim: true,
    },
    reporterUserId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    reason: {
      type: String,
      required: true,
      trim: true,
      default: 'Other',
    },
    details: {
      type: String,
      default: '',
      trim: true,
    },
    status: {
      type: String,
      enum: ['pending', 'reviewed', 'dismissed'],
      default: 'pending',
    },
  },
  { timestamps: true }
);

const Report = mongoose.model('Report', ReportSchema);
export default Report;
