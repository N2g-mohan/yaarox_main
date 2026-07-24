import mongoose from 'mongoose';
import Message from '../models/Message.js';
import User from '../models/User.js';

// ✅ SEND MESSAGE
export const sendMessage = async (req, res) => {
  try {
    const senderId = req.user.id;
    const { receiverId, content } = req.body;

    if (!receiverId || !content) {
      return res.status(400).json({ error: 'Receiver ID and content are required' });
    }

    // Check if receiver exists
    const receiver = await User.findById(receiverId);
    if (!receiver) {
      return res.status(404).json({ error: 'Receiver not found' });
    }

    const conversationId = [senderId, receiverId].sort().join('_');
    const messageId = new mongoose.Types.ObjectId();
    const messageEntry = {
      _id: messageId,
      senderId,
      receiverId,
      content,
      isRead: false,
      createdAt: new Date(),
    };

    const updatedConversation = await Message.findOneAndUpdate(
      { conversationId },
      {
        $setOnInsert: {
          conversationId,
          participants: [senderId, receiverId],
        },
        $push: { messages: messageEntry },
        $set: {
          lastMessage: content,
          lastMessageTime: new Date(),
        },
      },
      { new: true, upsert: true }
    );

    console.log('✅ Message added to conversation', conversationId);

    res.status(201).json({
      success: true,
      message: 'Message sent successfully',
      data: messageEntry,
    });
  } catch (error) {
    console.error('❌ Send message error:', error.message);
    res.status(500).json({ error: 'Error sending message' });
  }
};

// ✅ GET CONVERSATION (messages between two users)
export const getConversation = async (req, res) => {
  try {
    const userId = req.user.id;
    const { otherUserId } = req.params;
    const conversationId = [userId, otherUserId].sort().join('_');

    const conversation = await Message.findOne({ conversationId })
      .populate('messages.senderId', 'username email profilePicture')
      .populate('messages.receiverId', 'username email profilePicture');

    const messages = conversation?.messages || [];

    console.log('✅ Fetched', messages.length, 'messages in conversation');

    res.status(200).json({
      success: true,
      messages,
    });
  } catch (error) {
    console.error('❌ Get conversation error:', error.message);
    res.status(500).json({ error: 'Error fetching messages' });
  }
};

// ✅ GET ALL CONVERSATIONS (all users user has chatted with)
export const getAllConversations = async (req, res) => {
  try {
    const userId = req.user.id;
    const userObjectId = new mongoose.Types.ObjectId(userId);

    const conversations = await Message.find({
      participants: userObjectId,
    })
      .sort({ lastMessageTime: -1 })
      .populate('participants', 'username email profilePicture');

    const formatted = conversations.map((conversation) => {
      const other = conversation.participants.find(
        (participant) => participant._id.toString() !== userId,
      );

      return {
        conversationId: conversation.conversationId,
        userId: other?._id.toString() ?? '',
        username: other?.username ?? 'Unknown User',
        email: other?.email ?? '',
        profilePicture: other?.profilePicture ?? '',
        lastMessage: conversation.lastMessage ?? '',
        lastMessageTime: conversation.lastMessageTime,
      };
    });

    console.log('✅ Fetched', conversations.length, 'conversations');

    res.status(200).json({
      success: true,
      conversations: formatted,
    });
  } catch (error) {
    console.error('❌ Get conversations error:', error.message);
    res.status(500).json({ error: 'Error fetching conversations' });
  }
};

// ✅ DELETE CONVERSATION
export const deleteConversation = async (req, res) => {
  try {
    const userId = req.user.id;
    const { otherUserId } = req.params;

    if (!otherUserId) {
      return res.status(400).json({ error: 'Other user ID is required' });
    }

    const conversationId = [userId, otherUserId].sort().join('_');
    const deleted = await Message.deleteOne({ conversationId });

    console.log('✅ Deleted conversation between', userId, 'and', otherUserId);

    res.status(200).json({
      success: true,
      deletedCount: deleted.deletedCount,
      message: 'Conversation deleted successfully',
    });
  } catch (error) {
    console.error('❌ Delete conversation error:', error.message);
    res.status(500).json({ error: 'Error deleting conversation' });
  }
};

// ✅ DELETE MESSAGE
export const deleteMessage = async (req, res) => {
  try {
    const userId = req.user.id;
    const { messageId } = req.params;

    const conversation = await Message.findOne({
      'messages._id': messageId,
      'messages.senderId': userId,
    });

    if (!conversation) {
      return res.status(404).json({ error: 'Message not found or unauthorized' });
    }

    await Message.findOneAndUpdate(
      { 'messages._id': messageId },
      { $pull: { messages: { _id: messageId } } },
    );

    console.log('✅ Message deleted:', messageId);

    res.status(200).json({
      success: true,
      message: 'Message deleted successfully',
    });
  } catch (error) {
    console.error('❌ Delete message error:', error.message);
    res.status(500).json({ error: 'Error deleting message' });
  }
};

// ✅ MARK MESSAGE AS READ
export const markAsRead = async (req, res) => {
  try {
    const { messageId } = req.params;

    const conversation = await Message.findOneAndUpdate(
      { 'messages._id': messageId },
      { 'messages.$.isRead': true },
      { new: true }
    );

    if (!conversation) {
      return res.status(404).json({ error: 'Message not found' });
    }

    console.log('✅ Message marked as read:', messageId);

    res.status(200).json({
      success: true,
      message: 'Message marked as read',
      data: conversation,
    });
  } catch (error) {
    console.error('❌ Mark read error:', error.message);
    res.status(500).json({ error: 'Error marking message as read' });
  }
};
