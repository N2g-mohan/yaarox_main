import 'dotenv/config';
import bcrypt from 'bcryptjs';
import connectDB from '../config/db.js';
import User from '../models/User.js';

try {
  await connectDB();
  const user = await User.findOne({ username: 'superadmin' }).select('+password');
  console.log('FOUND', Boolean(user));
  if (user) {
    console.log('EMAIL', user.email);
    console.log('ROLE', user.role);
    console.log('STATUS', user.status);
    console.log('ISVERIFIED', user.isVerified);
    console.log('HASH_LEN', user.password?.length ?? 0);
    if (user.password) {
      const ok = await bcrypt.compare('Admin@Yaarox2026!', user.password);
      console.log('COMPARE', ok);
    }
  }
  process.exit(0);
} catch (e) {
  console.error(e);
  process.exit(1);
}
