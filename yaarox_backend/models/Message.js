import mongoose from 'mongoose';
import crypto from 'crypto';

const GroupMemberSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    role: {
      type: String,
      enum: ['main_admin', 'acting_admin', 'member'],
      default: 'member',
    },
    joinedAt: { type: Date, default: Date.now },
    lastReadAt: { type: Date, default: Date.now },
    mutedUntil: { type: Date, default: null },
  },
  { _id: false },
);

const GroupInvitationSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    invitedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    status: { type: String, enum: ['pending', 'accepted', 'declined'], default: 'pending' },
    createdAt: { type: Date, default: Date.now },
  },
  { _id: false },
);

const GroupJoinRequestSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    createdAt: { type: Date, default: Date.now },
  },
  { _id: false },
);

const DirectMuteSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    mutedUntil: { type: Date, default: null },
  },
  { _id: false },
);

const HiddenMediaSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    messageIds: [
      { type: mongoose.Schema.Types.ObjectId, ref: 'ChatMessage' },
    ],
  },
  { _id: false },
);

const MessageSchema = new mongoose.Schema(
  {
    conversationId: {
      type: String,
      required: [true, 'Conversation ID is required'],
      unique: true,
      index: true,
    },
    participants: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
      },
    ],
    isGroup: { type: Boolean, default: false, index: true },
    groupName: { type: String, trim: true, maxlength: 80 },
    groupDescription: { type: String, trim: true, maxlength: 500, default: '' },
    groupImage: { type: String, default: null, maxlength: 2048 },
    groupCreator: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    groupMembers: { type: [GroupMemberSchema], default: undefined },
    groupInvitations: { type: [GroupInvitationSchema], default: undefined },
    groupJoinRequests: { type: [GroupJoinRequestSchema], default: undefined },
    groupSettings: {
      whoCanAddMembers: { type: String, enum: ['admins', 'members'], default: 'admins' },
      whoCanEditInfo: { type: String, enum: ['admins', 'members'], default: 'admins' },
      whoCanSendMessages: { type: String, enum: ['everyone', 'admins'], default: 'everyone' },
      whoCanShareMedia: { type: String, enum: ['everyone', 'admins'], default: 'everyone' },
      whoCanApproveJoinRequests: { type: String, enum: ['admins', 'members'], default: 'admins' },
      isPrivate: { type: Boolean, default: true },
    },
    groupInviteTokenHash: { type: String, select: false, default: null },
    groupPinnedMessageIds: [{ type: mongoose.Schema.Types.ObjectId, ref: 'ChatMessage' }],
    directMuteSettings: { type: [DirectMuteSchema], default: [] },
    hiddenMediaBy: { type: [HiddenMediaSchema], default: [] },
    hiddenBy: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
      },
    ],
    sharedHideRequestedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    sharedHideRequestStatus: {
      type: String,
      enum: ['none', 'pending', 'approved', 'rejected'],
      default: 'none',
    },
    sharedHideRespondedAt: {
      type: Date,
      default: null,
    },
    lastMessage: {
      type: String,
    },
    lastMessageType: {
      type: String,
      default: 'text',
    },
    lastMessageTime: {
      type: Date,
      default: Date.now,
    },
    updatedAt: {
      type: Date,
      default: Date.now,
    },
  },
  { timestamps: true }
);

MessageSchema.index({ participants: 1, updatedAt: -1 });
MessageSchema.index({ isGroup: 1, participants: 1, updatedAt: -1 });

MessageSchema.methods.setGroupInviteToken = function setGroupInviteToken(token) {
  this.groupInviteTokenHash = crypto.createHash('sha256').update(token).digest('hex');
};

const Message = mongoose.model('Message', MessageSchema);
export default Message;
