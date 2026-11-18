import mongoose from 'mongoose';

const UserFeedbackSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    type: { type: String, enum: ['bug', 'feedback', 'feature_request'], required: true, index: true },
    message: { type: String, required: true, maxlength: 5000, trim: true },
    screenshotUrl: { type: String, default: null },
    screenshotPublicId: { type: String, default: '' },
    status: { type: String, enum: ['open', 'reviewing', 'resolved'], default: 'open' },
    adminReply: { type: String, default: '', maxlength: 5000, trim: true },
  },
  { timestamps: true },
);

export default mongoose.model('UserFeedback', UserFeedbackSchema);
