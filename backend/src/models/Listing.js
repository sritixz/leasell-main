const mongoose = require('mongoose');

const listingSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    classification: { type: String, enum: ['availability', 'requirement'], required: true },
    propertyType: { type: String, required: true },
    subType: { type: String, required: true },
    configuration: { type: String, default: '' },
    dealType: { type: String, required: true },
    location: { type: String, required: true },
    budgetMin: { type: Number, required: true },
    budgetMax: { type: Number, default: 0 },
    negotiable: { type: Boolean, default: false },
    size: { type: Number, default: 0 },
    sizeUnit: { type: String, default: 'sqft' },
    sizeType: { type: String, default: 'Carpet Area' },
    furnishing: { type: String, default: '' },
    propertyAge: { type: String, default: '' },
    bedrooms: { type: Number, default: 0 },
    bathrooms: { type: Number, default: 0 },
    balconies: { type: Number, default: 0 },
    floor: { type: Number, default: 0 },
    totalFloors: { type: Number, default: 0 },
    parkingSpaces: { type: String, default: '' },
    amenities: [{ type: String }],
    description: { type: String, default: '' },
    contactName: { type: String, default: '' },
    contactPhone: { type: String, default: '' },
    contactEmail: { type: String, default: '' },
    confidence: { type: Number, default: 0 },
    imageKeys: [{ type: String }],
    embeddingId: { type: String, default: '' },
    displayTitle: { type: String, default: '' },
    displayPrice: { type: String, default: '' },
    displaySqft: { type: String, default: '' },
  },
  { timestamps: true }
);

// Transform _id to id and ensure proper JSON serialization
listingSchema.set('toJSON', {
  transform: (doc, ret) => {
    ret.id = ret._id.toString();
    delete ret._id;
    delete ret.__v;
    return ret;
  }
});

// ── Text search index (covers the main searchable fields)
listingSchema.index(
  { location: 'text', subType: 'text', propertyType: 'text', description: 'text', displayTitle: 'text', configuration: 'text' },
  { weights: { location: 10, subType: 10, propertyType: 8, displayTitle: 8, configuration: 6, description: 2 }, name: 'listing_text_idx' }
);

// ── Compound indexes for filter-heavy queries
listingSchema.index({ classification: 1, dealType: 1, propertyType: 1, createdAt: -1 });
listingSchema.index({ classification: 1, bedrooms: 1, budgetMin: 1, budgetMax: 1 });
listingSchema.index({ classification: 1, furnishing: 1, subType: 1 });

module.exports = mongoose.model('Listing', listingSchema);
