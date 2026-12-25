const mongoose = require('mongoose');
const logger = require('../utils/logger');

/**
 * Connects to MongoDB using the MONGODB_URI environment variable.
 * Exits the process if the env var is missing or the connection fails.
 */
async function connectDB() {
  const uri = process.env.MONGODB_URI;
  if (!uri) {
    logger.error('Missing MONGODB_URI environment variable', { label: 'db' });
    process.exit(1);
  }

  try {
    await mongoose.connect(uri);
    logger.info('MongoDB connected', { label: 'db' });
  } catch (err) {
    logger.error(`MongoDB connection error: ${err.message}`, { label: 'db' });
    process.exit(1);
  }
}

module.exports = connectDB;
