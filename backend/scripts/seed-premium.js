require('dotenv').config();
const mongoose = require('mongoose');
const User = require('../src/models/User');
const Subscription = require('../src/models/Subscription');
const PremiumListing = require('../src/models/PremiumListing');

const MONGODB_URI = process.env.MONGODB_URI || 'mongodb://localhost:27017/realtek';

async function seedPremiumData() {
  try {
    await mongoose.connect(MONGODB_URI);
    console.log('Connected to MongoDB');

    // Create a premium user
    const existingUser = await User.findOne({ email: 'premium@test.com' });
    let premiumUser;

    if (existingUser) {
      console.log('Premium user already exists');
      premiumUser = existingUser;
    } else {
      premiumUser = new User({
        email: 'premium@test.com',
        password: 'Premium@123',
        fullName: 'Premium Test User',
        phone: '+919876543210',
        rera: 'RERA123456',
        isProfileComplete: true,
        role: 'user',
      });
      await premiumUser.save();
      console.log('Created premium user: premium@test.com / Premium@123');
    }

    // Create or update subscription
    const existingSubscription = await Subscription.findOne({
      userId: premiumUser._id,
    });

    if (existingSubscription) {
      existingSubscription.plan = 'premium_999';
      existingSubscription.status = 'active';
      existingSubscription.startDate = new Date();
      existingSubscription.nextBillingDate = new Date(
        Date.now() + 30 * 24 * 60 * 60 * 1000
      );
      await existingSubscription.save();
      console.log('Updated subscription to Premium Basic (₹999/month)');
    } else {
      const subscription = new Subscription({
        userId: premiumUser._id,
        plan: 'premium_999',
        status: 'active',
        amount: 999,
        startDate: new Date(),
        nextBillingDate: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
      });
      await subscription.save();
      console.log('Created Premium Basic subscription (₹999/month)');
    }

    // Create sample premium listings
    const sampleListings = [
      {
        title: 'Luxury Apartments in Bandra',
        subtitle: '2 & 3 BHK | Starting ₹2.5 Cr',
        imageUrl: 'https://images.unsplash.com/photo-1545324418-cc1a3fa10c00?w=400',
        category: 'residential',
        sponsorType: 'featured',
        ctaText: 'Book Site Visit →',
        ctaAction: 'phone',
        ctaValue: '+919876543210',
        targetPlans: ['premium_999', 'premium_1999'],
        displayOrder: 1,
        isActive: true,
      },
      {
        title: 'Commercial Space in Andheri',
        subtitle: 'Office Space | 1000-5000 sq.ft',
        imageUrl: 'https://images.unsplash.com/photo-1497366216548-37526070297c?w=400',
        category: 'commercial',
        sponsorType: 'premium',
        ctaText: 'Enquire Now →',
        ctaAction: 'enquiry',
        ctaValue: '',
        targetPlans: ['premium_999', 'premium_1999'],
        displayOrder: 2,
        isActive: true,
      },
      {
        title: 'Premium Villas in Lonavala',
        subtitle: '3 & 4 BHK | Gated Community',
        imageUrl: 'https://images.unsplash.com/photo-1564013799919-ab600027ffc6?w=400',
        category: 'residential',
        sponsorType: 'sponsored',
        ctaText: 'View Details →',
        ctaAction: 'url',
        ctaValue: 'https://example.com/villas',
        targetPlans: ['premium_999', 'premium_1999'],
        displayOrder: 3,
        isActive: true,
      },
      {
        title: 'Industrial Warehouse - Bhiwandi',
        subtitle: '10,000 sq.ft | Ready to Move',
        imageUrl: 'https://images.unsplash.com/photo-1586528116311-ad8dd3c8310d?w=400',
        category: 'industrial',
        sponsorType: 'premium',
        ctaText: 'Check Availability →',
        ctaAction: 'whatsapp',
        ctaValue: '+919876543210',
        targetPlans: ['premium_999', 'premium_1999'],
        displayOrder: 4,
        isActive: true,
      },
      {
        title: 'Penthouse in Worli',
        subtitle: '5 BHK | Sea View | ₹15 Cr',
        imageUrl: 'https://images.unsplash.com/photo-1512917774080-9991f1c4c750?w=400',
        category: 'residential',
        sponsorType: 'featured',
        ctaText: 'Schedule Tour →',
        ctaAction: 'phone',
        ctaValue: '+919876543210',
        targetPlans: ['premium_1999'],
        displayOrder: 5,
        isActive: true,
      },
    ];

    // Clear existing premium listings
    await PremiumListing.deleteMany({});
    console.log('Cleared existing premium listings');

    // Insert new listings
    await PremiumListing.insertMany(sampleListings);
    console.log(`Created ${sampleListings.length} premium listings`);

    console.log('\n✅ Premium data seeded successfully!');
    console.log('\nTest Credentials:');
    console.log('Email: premium@test.com');
    console.log('Password: Premium@123');
    console.log('Plan: Premium Basic (₹999/month)');
    console.log(`Premium Listings: ${sampleListings.length} active listings`);

    await mongoose.connection.close();
    console.log('\nDatabase connection closed');
  } catch (error) {
    console.error('Error seeding premium data:', error);
    process.exit(1);
  }
}

seedPremiumData();
