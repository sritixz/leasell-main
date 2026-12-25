/**
 * Quick test script to verify premium listings endpoints
 * Run: node test-premium-listings.js
 */

require('dotenv').config();
const axios = require('axios');

const BASE_URL = 'http://localhost:3000/api';

// Test credentials
const ADMIN_CREDENTIALS = {
  email: 'admin@leasell.com',
  password: 'admin123',
};

const PREMIUM_USER_CREDENTIALS = {
  email: 'premium@test.com',
  password: 'Premium@123',
};

let adminToken = '';
let premiumUserToken = '';

async function login(credentials) {
  try {
    const response = await axios.post(`${BASE_URL}/auth/login`, credentials);
    return response.data.token;
  } catch (error) {
    console.error('Login failed:', error.response?.data || error.message);
    throw error;
  }
}

async function testAdminEndpoints() {
  console.log('\n📋 Testing Admin Endpoints...\n');

  try {
    // Get all premium listings
    console.log('1. GET /api/premium-listings (Get all listings)');
    const response = await axios.get(`${BASE_URL}/premium-listings`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    console.log(`✅ Success: Found ${response.data.count} listings`);
    
    if (response.data.data.length > 0) {
      const firstListing = response.data.data[0];
      console.log(`   First listing: "${firstListing.title}"`);
      
      // Get single listing
      console.log(`\n2. GET /api/premium-listings/${firstListing._id} (Get single listing)`);
      const singleResponse = await axios.get(
        `${BASE_URL}/premium-listings/${firstListing._id}`,
        { headers: { Authorization: `Bearer ${adminToken}` } }
      );
      console.log(`✅ Success: Retrieved "${singleResponse.data.data.title}"`);
    }

    // Create a new listing
    console.log('\n3. POST /api/premium-listings (Create new listing)');
    const newListing = {
      title: 'Test Premium Listing',
      subtitle: 'Test Subtitle',
      imageUrl: 'https://images.unsplash.com/photo-1560518883-ce09059eeffa?w=400',
      category: 'residential',
      sponsorType: 'premium',
      ctaText: 'Test CTA →',
      ctaAction: 'enquiry',
      ctaValue: '',
      targetPlans: ['premium_999', 'premium_1999'],
      displayOrder: 999,
      isActive: true,
    };
    const createResponse = await axios.post(
      `${BASE_URL}/premium-listings`,
      newListing,
      { headers: { Authorization: `Bearer ${adminToken}` } }
    );
    console.log(`✅ Success: Created listing with ID ${createResponse.data.data._id}`);
    
    const createdId = createResponse.data.data._id;

    // Update the listing
    console.log(`\n4. PUT /api/premium-listings/${createdId} (Update listing)`);
    const updateResponse = await axios.put(
      `${BASE_URL}/premium-listings/${createdId}`,
      { title: 'Updated Test Listing' },
      { headers: { Authorization: `Bearer ${adminToken}` } }
    );
    console.log(`✅ Success: Updated to "${updateResponse.data.data.title}"`);

    // Delete the listing
    console.log(`\n5. DELETE /api/premium-listings/${createdId} (Delete listing)`);
    await axios.delete(`${BASE_URL}/premium-listings/${createdId}`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    console.log('✅ Success: Listing deleted');

  } catch (error) {
    console.error('❌ Error:', error.response?.data || error.message);
  }
}

async function testUserEndpoints() {
  console.log('\n📱 Testing User Endpoints...\n');

  try {
    // Get user's premium listings
    console.log('1. GET /api/premium-listings/my-listings (Get user listings)');
    const response = await axios.get(`${BASE_URL}/premium-listings/my-listings`, {
      headers: { Authorization: `Bearer ${premiumUserToken}` },
    });
    console.log(`✅ Success: User sees ${response.data.count} premium listings`);
    
    if (response.data.data.length > 0) {
      const firstListing = response.data.data[0];
      console.log(`   First listing: "${firstListing.title}"`);
      
      const listingId = firstListing._id;

      // Track impression
      console.log(`\n2. POST /api/premium-listings/${listingId}/impression`);
      await axios.post(
        `${BASE_URL}/premium-listings/${listingId}/impression`,
        {},
        { headers: { Authorization: `Bearer ${premiumUserToken}` } }
      );
      console.log('✅ Success: Impression tracked');

      // Track click
      console.log(`\n3. POST /api/premium-listings/${listingId}/click`);
      await axios.post(
        `${BASE_URL}/premium-listings/${listingId}/click`,
        {},
        { headers: { Authorization: `Bearer ${premiumUserToken}` } }
      );
      console.log('✅ Success: Click tracked');
    }

  } catch (error) {
    console.error('❌ Error:', error.response?.data || error.message);
  }
}

async function runTests() {
  console.log('🚀 Premium Listings API Test\n');
  console.log('Make sure the backend server is running on http://localhost:3000\n');

  try {
    // Login as admin
    console.log('🔐 Logging in as admin...');
    adminToken = await login(ADMIN_CREDENTIALS);
    console.log('✅ Admin logged in successfully\n');

    // Login as premium user
    console.log('🔐 Logging in as premium user...');
    premiumUserToken = await login(PREMIUM_USER_CREDENTIALS);
    console.log('✅ Premium user logged in successfully\n');

    // Run tests
    await testAdminEndpoints();
    await testUserEndpoints();

    console.log('\n✅ All tests completed!\n');
  } catch (error) {
    console.error('\n❌ Test failed:', error.message);
    process.exit(1);
  }
}

runTests();
