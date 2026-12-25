/**
 * Seed default plans into the database.
 * Run: node backend/scripts/seed-plans.js
 */
require('dotenv').config({ path: require('path').join(__dirname, '../.env') });
const mongoose = require('mongoose');
const Plan = require('../src/models/Plan');

const DEFAULT_PLANS = [
  {
    planId: 'free',
    name: 'Free',
    displayName: 'Free forever',
    price: 0,
    currency: 'INR',
    billingPeriod: 'monthly',
    color: '#64748b',
    features: ['5 listings', '10 leads', 'Basic search'],
    limits: {
      maxListings: 5,
      maxLeads: 10,
      aiMatching: false,
      analytics: false,
      prioritySupport: false,
      dedicatedSupport: false,
    },
    isActive: true,
    sortOrder: 0,
  },
  {
    planId: 'premium_999',
    name: 'Premium Basic',
    displayName: 'Premium Basic',
    price: 999,
    currency: 'INR',
    billingPeriod: 'monthly',
    color: '#6366f1',
    features: ['50 listings', '100 leads', 'AI matching', 'Priority support'],
    limits: {
      maxListings: 50,
      maxLeads: 100,
      aiMatching: true,
      analytics: false,
      prioritySupport: true,
      dedicatedSupport: false,
    },
    isActive: true,
    sortOrder: 1,
  },
  {
    planId: 'premium_1999',
    name: 'Premium Pro',
    displayName: 'Premium Pro',
    price: 1999,
    currency: 'INR',
    billingPeriod: 'monthly',
    color: '#f59e0b',
    features: [
      'Unlimited listings',
      'Unlimited leads',
      'AI matching',
      'Analytics',
      'Dedicated support',
    ],
    limits: {
      maxListings: -1,
      maxLeads: -1,
      aiMatching: true,
      analytics: true,
      prioritySupport: true,
      dedicatedSupport: true,
    },
    isActive: true,
    sortOrder: 2,
  },
];

async function seed() {
  await mongoose.connect(process.env.MONGODB_URI);
  console.log('Connected to MongoDB');

  for (const planData of DEFAULT_PLANS) {
    const existing = await Plan.findOne({ planId: planData.planId });
    if (existing) {
      console.log(`Plan "${planData.planId}" already exists — skipping`);
    } else {
      await Plan.create(planData);
      console.log(`Created plan: ${planData.name}`);
    }
  }

  console.log('Done seeding plans.');
  await mongoose.disconnect();
}

seed().catch((err) => {
  console.error(err);
  process.exit(1);
});
