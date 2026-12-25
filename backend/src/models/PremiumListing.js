const mongoose = require('mongoose');

const premiumListingSchema = new mongoose.Schema(
  {
    title: {
      type: String,
      required: true,
      trim: true,
    },
    subtitle: {
      type: String,
      required: true,
      trim: true,
    },
    imageUrl: {
      type: String,
      required: true,
    },
    category: {
      type: String,
      enum: ['residential', 'commercial', 'industrial', 'agricultural', 'other'],
      default: 'residential',
    },
    sponsorType: {
      type: String,
      enum: ['featured', 'premium', 'sponsored'],
      default: 'premium',
    },
    ctaText: {
      type: String,
      default: 'View Details →',
    },
    ctaAction: {
      type: String,
      enum: ['url', 'enquiry', 'phone', 'whatsapp'],
      default: 'enquiry',
    },
    ctaValue: {
      type: String,
      default: '',
    },
    targetPlans: {
      type: [String],
      enum: ['premium_999', 'premium_1999'],
      default: ['premium_999', 'premium_1999'],
    },
    isActive: {
      type: Boolean,
      default: true,
    },
    displayOrder: {
      type: Number,
      default: 0,
    },
    impressions: {
      type: Number,
      default: 0,
    },
    clicks: {
      type: Number,
      default: 0,
    },
    startDate: {
      type: Date,
      default: Date.now,
    },
    endDate: {
      type: Date,
      default: null,
    },
  },
  { timestamps: true }
);

// Index for efficient querying
premiumListingSchema.index({ isActive: 1, displayOrder: 1 });
premiumListingSchema.index({ targetPlans: 1 });

module.exports = mongoose.model('PremiumListing', premiumListingSchema);
