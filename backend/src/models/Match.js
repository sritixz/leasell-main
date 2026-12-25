const mongoose = require('mongoose');

const scoreDetailSchema = new mongoose.Schema(
  { text: String, type: { type: String, enum: ['tick', 'sub'] } },
  { _id: false }
);

const scoreBreakdownSchema = new mongoose.Schema(
  {
    category: String,
    score: String,
    barValue: Number,
    colorHex: { type: String, default: '0xFF4CAF50' },
    details: [scoreDetailSchema],
  },
  { _id: false }
);

const matchSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    sourceId: { type: mongoose.Schema.Types.ObjectId, required: true },
    sourceModel: { type: String, enum: ['Listing'], required: true },
    matchedId: { type: mongoose.Schema.Types.ObjectId, required: true },
    matchedModel: { type: String, enum: ['Listing'], required: true },
    matchPercent: { type: String, default: '' },
    barPercent: { type: Number, default: 0 },
    matchText: { type: String, default: '' },
    tag: { type: String, default: '' },
    tagColorHex: { type: String, default: '0xFF9E9E9E' },
    showInterestedButton: { type: Boolean, default: true },
    interestedSelected: { type: Boolean, default: false },
    scoreBreakdown: [scoreBreakdownSchema],
    // Snapshot of matched property for quick display
    snapshot: { type: mongoose.Schema.Types.Mixed, default: {} },
    // Viewed status tracking for lead management
    viewed: { type: Boolean, default: false, index: true },
  },
  { timestamps: true }
);

// Unique index to prevent duplicate matches (same user, source, and matched record)
matchSchema.index({ userId: 1, sourceId: 1, matchedId: 1 }, { unique: true });

module.exports = mongoose.model('Match', matchSchema);
