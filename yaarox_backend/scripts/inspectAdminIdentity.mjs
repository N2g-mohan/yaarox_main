import 'dotenv/config';
import connectDB from '../config/db.js';
import User from '../models/User.js';

try {
  await connectDB();
  const users = await User.find({
    $or: [
      { username: { $regex: 'superadmin', $options: 'i' } },
      { email: { $regex: 'admin@yaarox.com', $options: 'i' } },
      { role: { $in: ['admin', 'moderator', 'super_admin'] } }
    ]
  }).select('+password').limit(50).lean();

  console.log('COUNT', users.length);
  for (const user of users) {
    console.log(JSON.stringify({
      id: String(user._id),
      username: user.username,
      email: user.email,
      role: user.role,
      status: user.status,
      isVerified: user.isVerified,
      createdAt: user.createdAt,
      hasPassword: Boolean(user.password),
      fullName: user.fullName,
      bio: user.bio,
    }, null, 2));
  }

  process.exit(0);
} catch (e) {
  console.error(e);
  process.exit(1);
}
