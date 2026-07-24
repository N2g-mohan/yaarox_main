import mongoose from 'mongoose';

const connectDB = async () => {
  if (!process.env.MONGODB_URI) {
    console.log('⚠️ No MONGODB_URI configured, starting without MongoDB');
    return false;
  }

  let retries = 0;
  const maxRetries = 5;

  while (retries < maxRetries) {
    try {
      await mongoose.connect(process.env.MONGODB_URI, {
        useNewUrlParser: true,
        useUnifiedTopology: true,
        serverSelectionTimeoutMS: 5000,
      });
      console.log('✅ MongoDB connected successfully');
      return true;
    } catch (error) {
      retries++;
      if (retries < maxRetries) {
        console.log(`⏳ Retrying MongoDB connection... (${retries}/${maxRetries})`);
        await new Promise((resolve) => setTimeout(resolve, 2000));
      } else {
        console.error('❌ MongoDB connection failed after retries');
        console.log('💡 Make sure MongoDB is running: mongod');
        console.log('💡 Or setup MongoDB Atlas and update .env file');
        return false;
      }
    }
  }

  return false;
};

export default connectDB;

