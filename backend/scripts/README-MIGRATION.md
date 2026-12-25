# Migration: Add Viewed Field to Match Model

## Overview
This migration adds a `viewed` boolean field to the Match model to support lead tracking functionality in the enhanced leads screen.

## Changes Made

### 1. Match Model Schema Update
- **File**: `backend/src/models/Match.js`
- **Change**: Added `viewed: { type: Boolean, default: false, index: true }` field
- **Purpose**: Track whether a user has viewed a specific match/lead

### 2. Migration Script
- **File**: `backend/scripts/migrate-add-viewed-field.js`
- **Purpose**: Add `viewed: false` to all existing Match documents that don't have this field

## Running the Migration

### Prerequisites
- Ensure MongoDB connection is configured in `.env` file
- Backup your database before running the migration (recommended)

### Steps

1. **Backup your database** (recommended):
   ```bash
   # For MongoDB Atlas, use the backup feature in the web console
   # For local MongoDB:
   mongodump --uri="your_mongodb_uri" --out=./backup
   ```

2. **Run the migration script**:
   ```bash
   cd backend
   node scripts/migrate-add-viewed-field.js
   ```

3. **Expected output**:
   ```
   Connected to MongoDB
   Migration completed successfully!
   - Matched documents: X
   - Modified documents: X
   ✓ Index on "viewed" field exists
   Disconnected from MongoDB
   ```

### Verification

After running the migration, verify the changes:

```javascript
// Connect to MongoDB and run:
db.matches.findOne()
// Should show the "viewed" field with value false

// Check the index:
db.matches.getIndexes()
// Should show an index on the "viewed" field
```

## Rollback

If you need to rollback this migration:

```javascript
// Remove the viewed field from all documents:
db.matches.updateMany({}, { $unset: { viewed: "" } })

// Drop the index:
db.matches.dropIndex("viewed_1")
```

## Notes

- The migration is idempotent - it only updates documents that don't have the `viewed` field
- The index will be automatically created when the server starts if it doesn't exist
- New Match documents will automatically have `viewed: false` due to the schema default
- This migration is safe to run on production databases during off-peak hours
