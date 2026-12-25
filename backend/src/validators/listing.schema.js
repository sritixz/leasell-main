const { z } = require('zod');

const listingSchema = z.object({
  classification: z.enum(['availability', 'requirement']),
  propertyType: z.string().min(1),
  subType: z.string().min(1),
  configuration: z.string().default(''),
  dealType: z.string().min(1),
  location: z.string().min(1),
  budgetMin: z.number().min(0),
  budgetMax: z.number().min(0).default(0),
  negotiable: z.boolean().default(false),
  size: z.number().min(0).default(0),
  sizeUnit: z.string().default('sqft'),
  sizeType: z.string().default('Carpet Area'),
  furnishing: z.string().default(''),
  propertyAge: z.string().default(''),
  bedrooms: z.number().int().min(0).default(0),
  bathrooms: z.number().int().min(0).default(0),
  balconies: z.number().int().min(0).default(0),
  floor: z.number().int().min(0).default(0),
  totalFloors: z.number().int().min(0).default(0),
  parkingSpaces: z.string().default(''),
  amenities: z.array(z.string()).default([]),
  description: z.string().default(''),
  contactName: z.string().default(''),
  contactPhone: z.string().default(''),
  contactEmail: z.string().default(''),
  confidence: z.number().int().min(0).max(100).default(0),
  imageKeys: z.array(z.string()).default([]),
  displayTitle: z.string().default(''),
  displayPrice: z.string().default(''),
  displaySqft: z.string().default(''),
});

const updateListingSchema = listingSchema.partial();

module.exports = { listingSchema, updateListingSchema };
