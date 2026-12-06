import mongoose from 'mongoose';

const ChatMessageSchema = new mongoose.Schema(
  {
    conversationId: {
      type: String,
      required: true,
      index: true,
    },
    clientMessageId: {
      type: String,
      index: true,
      sparse: true,
    },
    senderId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    receiverId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: false,
      index: true,
    },
    readBy: [{
      userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
      readAt: { type: Date, default: Date.now },
    }],
    reactions: [{
      userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
      emoji: { type: String, required: true, maxlength: 16 },
    }],
    replyTo: { type: mongoose.Schema.Types.ObjectId, ref: 'ChatMessage', default: null },
    content: {
      type: String,
      default: '',
      maxlength: 10000,
    },
    messageType: {
      type: String,
      default: 'text',
    },
    attachment: {
      type: Object,
      default: null,
    },
    postId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Post',
      default: null,
    },
    reelId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Reel',
      default: null,
    },
    isRead: {
      type: Boolean,
      default: false,
      index: true,
    },
    readAt: {
      type: Date,
    },
  },
  { timestamps: true }
);

// Indexes to support common queries
ChatMessageSchema.index({ conversationId: 1, createdAt: -1 });
ChatMessageSchema.index({ conversationId: 1, senderId: 1 });
ChatMessageSchema.index({ conversationId: 1, receiverId: 1, isRead: 1 });
ChatMessageSchema.index({ receiverId: 1, isRead: 1, createdAt: 1 });
ChatMessageSchema.index({ conversationId: 1, 'readBy.userId': 1 });
ChatMessageSchema.index({ conversationId: 1, clientMessageId: 1 }, { unique: true, sparse: true });

ChatMessageSchema.pre('validate', function validateChatMessage(next) {
  const messageType = String(this.messageType || 'text').toLowerCase();
  const content = typeof this.content === 'string' ? this.content.trim() : '';
  const hasAttachment = !!(this.attachment && Object.keys(this.attachment).length > 0);
  const hasReference = !!(this.postId || this.reelId);

  if (messageType === 'text' && content.length === 0 && !hasAttachment && !hasReference) {
    this.invalidate('content', 'Text message content is required');
  }

  if (['image', 'video', 'audio', 'file', 'sticker'].includes(messageType) && (!hasAttachment || !this.attachment?.url || !this.attachment?.mediaId || !this.attachment?.type)) {
    this.invalidate('attachment', 'Valid attachment with URL and mediaId is required for media messages');
  }

  next();
});

const ChatMessage = mongoose.model('ChatMessage', ChatMessageSchema);
export default ChatMessage;
