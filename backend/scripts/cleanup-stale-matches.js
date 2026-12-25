/**
 * Cleanup script: Remove stale/orphaned match documents
 * 
 * These matches were created by an old seed script that used a 'Lead' model
 * which no longer exists. The documents have missing fields (no createdAt,
 * invalid matchedModel, or orphaned userId references).
 * 
 * Usage: node scripts/cleanup-stale-matches.js
 */

require('dotenv').config();
const mongoose = require('mongoose');
const Match = require('../src/models/Match');
const User = require('../src/models/User');

async function cleanup() {
  const MONGO_URI = process.env.MONGO_URI || process.env.MONGODB_URI;
  if (!MONGO_URI) {
    console.error('❌ No MONGO_URI or MONGODB_URI found in .env');
    process.exit(1);
  }

  await mongoose.connect(MONGO_URI);
  console.log('✅ Connected to MongoDB');

  const totalBefore = await Match.countDocuments();
  console.log(`📊 Total matches before cleanup: ${totalBefore}`);

  // Find matches with missing createdAt or invalid matchedModel
  const staleBySchema = await Match.countDocuments({
    $or: [
      { createdAt: { $exists: false } },
      { matchedModel: { $nin: ['Listing'] } },
      { sourceModel: { $nin: ['Listing'] } },
    ],
  });
  console.log(`   - Matches with invalid schema fields: ${staleBySchema}`);

  // Find matches with orphaned userId (user no longer exists)
  const allMatches = await Match.find().select('userId').lean();
  const userIds = [...new Set(allMatches.map((m) => m.userId?.toString()).filter(Boolean))];
  const existingUsers = await User.find({ _id: { $in: userIds } }).select('_id').lean();
  const existingUserIds = new Set(existingUsers.map((u) => u._id.toString()));
  const orphanedUserIds = userIds.filter((id) => !existingUserIds.has(id));
  console.log(`   - Matches with orphaned userId references: ${orphanedUserIds.length > 0 ? 'found' : 'none'}`);

  // Delete stale matches
  const result = await Match.deleteMany({
    $or: [
      { createdAt: { $exists: false } },
      { matchedModel: { $nin: ['Listing'] } },
      { sourceModel: { $nin: ['Listing'] } },
      ...(orphanedUserIds.length > 0
        ? [{ userId: { $in: orphanedUserIds.map((id) => new mongoose.Types.ObjectId(id)) } }]
        : []),
    ],
  });

  console.log(`\n🗑️  Deleted ${result.deletedCount} stale match documents`);

  const totalAfter = await Match.countDocuments();
  console.log(`📊 Total matches after cleanup: ${totalAfter}`);

  await mongoose.disconnect();
  console.log('✅ Done');
}

cleanup().catch((err) => {
  console.error('❌ Cleanup failed:', err);
  process.exit(1);
});
