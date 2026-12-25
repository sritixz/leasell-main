/**
 * Migration script to add 'viewed' field to all existing Match documents.
 * This script adds viewed: false to all Match documents that don't have the field.
 * Run: node backend/scripts/migrate-add-viewed-field.js
 */
require('dotenv').config({ path: require('path').join(__dirname, '../.env') });
const mongoose = require('mongoose');
const Match = require('../src/models/Match');

async function migrate() {
  try {
    await mongoose.connect(process.env.MONGODB_URI);
    console.log('Connected to MongoDB');

    // Find all Match documents that don't have the 'viewed' field
    const result = await Match.updateMany(
      { viewed: { $exists: false } },
      { $set: { viewed: false } }
    );

    console.log(`Migration completed successfully!`);
    console.log(`- Matched documents: ${result.matchedCount}`);
    console.log(`- Modified documents: ${result.modifiedCount}`);

    // Verify the index exists
    const indexes = await Match.collection.getIndexes();
    const viewedIndexExists = Object.keys(indexes).some(key => key.includes('viewed'));
    
    if (viewedIndexExists) {
      console.log('✓ Index on "viewed" field exists');
    } else {
      console.log('⚠ Index on "viewed" field not found - it will be created on next server start');
    }

    await mongoose.disconnect();
    console.log('Disconnected from MongoDB');
  } catch (error) {
    console.error('Migration failed:', error);
    process.exit(1);
  }
}

migrate();
