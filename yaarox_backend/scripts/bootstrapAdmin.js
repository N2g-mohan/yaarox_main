import 'dotenv/config';
import connectDB from '../config/db.js';
import User from '../models/User.js';
import mongoose from 'mongoose';

const bootstrapAdmin = async () => {
  try {
    console.log('🚀 Starting Admin Provisioning Bootstrap...');
    await connectDB();

    const username = process.env.ADMIN_USERNAME || 'superadmin';
    const email = process.env.ADMIN_EMAIL || 'admin@yaarox.com';
    const password = process.env.ADMIN_PASSWORD;
    if (!password) {
      throw new Error('ADMIN_PASSWORD environment variable is required.');
    }

    console.log(`🔍 Checking Super Admin provision target: ${username} (${email})`);

    let admin = await User.findOne({
      $or: [{ email }, { username }],
    });

    if (admin) {
      console.log('ℹ️ Admin user found. Upgrading credentials & role to admin-backed system identity...');
      admin.role = 'admin';
      admin.status = 'active';
      admin.isVerified = true;
      admin.password = password; // Pre-save hook will hash it
      admin.fullName = admin.fullName || 'Super Admin';
      admin.bio = admin.bio || 'Yaarox System Administrator';
      await admin.save();
      console.log('✅ Existing user successfully upgraded to the backend-controlled admin identity!');
    } else {
      console.log('✨ Admin user not found. Creating new backend-controlled admin account...');
      admin = await User.create({
        username,
        email,
        password,
        role: 'admin',
        status: 'active',
        isVerified: true,
        fullName: 'Super Admin',
        bio: 'Yaarox System Administrator',
      });
      console.log('✅ New backend-controlled admin account successfully created!');
    }

    console.log('\n=============================================');
    console.log('🎉 ADMIN BOOTSTRAP COMPLETE');
    console.log(`   Username: ${admin.username}`);
    console.log(`   Email:    ${admin.email}`);
    console.log(`   Role:     ${admin.role}`);
    console.log(`   Status:   ${admin.status}`);
    console.log('=============================================\n');

    process.exit(0);
  } catch (error) {
    console.error('❌ Bootstrap Admin Failed:', error);
    process.exit(1);
  }
};

bootstrapAdmin();
