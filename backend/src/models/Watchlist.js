const mongoose = require('mongoose');

const watchlistSchema = new mongoose.Schema(
  {
    userId: { 
      type: mongoose.Schema.Types.ObjectId, 
      ref: 'User', 
      required: true, 
      index: true 
    },
    // Reference to the saved entry
    entryId: { 
      type: mongoose.Schema.Types.ObjectId, 
      required: true 
    },
    entryModel: { 
      type: String, 
      enum: ['Listing', 'Match'], 
      required: true 
    },
    // Source where the entry was saved from
    source: { 
      type: String, 
      enum: ['feed', 'matches', 'listings', 'advertising'], 
      required: true 
    },
    // Snapshot of the entry for quick display (denormalized for performance)
    snapshot: {
      displayTitle: { type: String, default: '' },
      displayPrice: { type: String, default: '' },
      location: { type: String, default: '' },
      propertyType: { type: String, default: '' },
      dealType: { type: String, default: '' },
      configuration: { type: String, default: '' },
      classification: { type: String, default: '' },
      budgetMin: { type: Number, default: 0 },
      budgetMax: { type: Number, default: 0 },
      size: { type: Number, default: 0 },
      sizeUnit: { type: String, default: 'sqft' },
      bedrooms: { type: Number, default: 0 },
      // Original poster info
      authorId: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
      authorName: { type: String, default: '' },
      authorPhone: { type: String, default: '' },
      authorEmail: { type: String, default: '' },
      // Match specific
      matchPercent: { type: String, default: '' },
      // Images
      imageKeys: [{ type: String }],
    },
  },
  { timestamps: true }
);

// Compound index to prevent duplicate saves
watchlistSchema.index({ userId: 1, entryId: 1, entryModel: 1 }, { unique: true });

// Index for efficient querying by source
watchlistSchema.index({ userId: 1, source: 1, createdAt: -1 });

module.exports = mongoose.model('Watchlist', watchlistSchema);
