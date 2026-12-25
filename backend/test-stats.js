// Quick test script to verify stats endpoints
const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testStatsEndpoints() {
  try {
    // First login to get a token
    console.log('1. Logging in...');
    const loginRes = await axios.post(`${BASE_URL}/api/auth/login`, {
      email: 'test@example.com',
      password: 'password123'
    });
    
    const token = loginRes.data.token;
    console.log('✓ Login successful');
    
    const headers = { Authorization: `Bearer ${token}` };
    
    // Test listings stats
    console.log('\n2. Testing /api/listings/stats...');
    const listingsStatsRes = await axios.get(`${BASE_URL}/api/listings/stats`, { headers });
    console.log('✓ Listings stats:', listingsStatsRes.data);
    
    // Test matches stats
    console.log('\n3. Testing /api/matches/stats...');
    const matchesStatsRes = await axios.get(`${BASE_URL}/api/matches/stats`, { headers });
    console.log('✓ Matches stats:', matchesStatsRes.data);
    
    console.log('\n✅ All stats endpoints working correctly!');
  } catch (error) {
    console.error('❌ Error:', error.response?.data || error.message);
    process.exit(1);
  }
}

testStatsEndpoints();
