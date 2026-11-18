import 'dotenv/config';

import app from './app.js';

import connectDB from './config/db.js';
import { seedChallengeTemplates } from './utils/challengeSeed.js';
import { validateProductionSecrets } from './config/security.js';

const startServer = async () => {
  try {
    validateProductionSecrets();

    await connectDB();

    await seedChallengeTemplates();
  } catch (error) {
    console.log(
      '⚠️ MongoDB not available, running in offline mode'
    );

    console.log(
      '💡 To use MongoDB: Install locally (mongod) or setup MongoDB Atlas'
    );
  }

  const PORT = process.env.PORT || 5000;

  app.listen(PORT, '0.0.0.0', () => {
    console.log(
      `\n🎉 Server is running on http://0.0.0.0:${PORT}`
    );
  });
};

startServer();