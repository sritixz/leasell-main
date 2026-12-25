const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');

let mongod, token1, token2, listingId, matchId;

const availabilityListing = {
  classification: 'availability',
  propertyType: 'Residential',
  subType: 'Villa',
  configuration: '3BHK',
  dealType: 'Sale',
  location: 'HSR Layout, Blr',
  budgetMin: 8000000,
  budgetMax: 10000000,
  negotiable: true,
  size: 1800,
  sizeUnit: 'sqft',
  sizeType: 'Carpet Area',
  furnishing: 'Semi Furnished',
  propertyAge: '3-5 Years',
  bedrooms: 3,
  bathrooms: 3,
  balconies: 2,
  floor: 0,
  totalFloors: 2,
  parkingSpaces: '2 Spaces',
  amenities: ['Gym'],
  description: 'Test villa',
  contactName: 'Test',
  contactPhone: '+91-9000000001',
  contactEmail: 'test@example.com',
  confidence: 85,
  displayTitle: '3BHK Villa',
};

// Requirement listing — same property type/location/budget as availability above
const requirementListing = {
  classification: 'requirement',
  propertyType: 'Residential',
  subType: 'Villa',
  configuration: '3BHK',
  dealType: 'Sale',
  location: 'HSR Layout, Blr',
  budgetMin: 8500000,
  budgetMax: 10000000,
  negotiable: true,
  size: 1800,
  sizeUnit: 'sqft',
  sizeType: 'Carpet Area',
  furnishing: 'Semi Furnished',
  propertyAge: '3-5 Years',
  bedrooms: 3,
  bathrooms: 3,
  balconies: 2,
  floor: 0,
  totalFloors: 2,
  parkingSpaces: '2 Spaces',
  amenities: ['Gym'],
  description: 'Looking for villa',
  contactName: 'Buyer',
  contactPhone: '+91-9000000002',
  contactEmail: 'buyer@example.com',
  confidence: 90,
  displayTitle: '3BHK Villa Requirement',
};

beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());

  // Create two different users for cross-user matching
  const res1 = await request(app).post('/api/auth/register').send({ email: 'seller@test.com', password: 'pass1234' });
  token1 = res1.body.token;

  const res2 = await request(app).post('/api/auth/register').send({ email: 'buyer@test.com', password: 'pass1234' });
  token2 = res2.body.token;

  // User 1 creates an availability listing
  const lRes = await request(app).post('/api/listings').set('Authorization', `Bearer ${token1}`).send(availabilityListing);
  listingId = lRes.body.data._id || lRes.body.data.id;

  // User 2 creates a requirement listing (triggers real-time matching)
  await request(app).post('/api/listings').set('Authorization', `Bearer ${token2}`).send(requirementListing);

  // Wait for real-time matching to complete
  await new Promise(resolve => setTimeout(resolve, 500));
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

describe('Matches', () => {
  it('GET /api/matches — returns matches list for user 1', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
  });

  it('GET /api/matches — returns matches list for user 2', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${token2}`);
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
  });

  it('POST /api/matches/compute — computes cross-user matches', async () => {
    const res = await request(app)
      .post('/api/matches/compute')
      .set('Authorization', `Bearer ${token1}`)
      .send({ sourceId: listingId });

    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.data)).toBe(true);
    if (res.body.data.length > 0) {
      matchId = res.body.data[0]._id;
    }
  });

  it('GET /api/matches/:id — returns single match', async () => {
    if (!matchId) {
      const listRes = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
      matchId = listRes.body.data[0]?._id;
    }
    expect(matchId).toBeDefined();
    const res = await request(app).get(`/api/matches/${matchId}`).set('Authorization', `Bearer ${token1}`);
    expect(res.status).toBe(200);
    expect(res.body.data._id).toBe(matchId);
  });

  it('PUT /api/matches/:id/interested — marks interested', async () => {
    if (!matchId) {
      const listRes = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
      matchId = listRes.body.data[0]?._id;
    }
    expect(matchId).toBeDefined();
    const res = await request(app)
      .put(`/api/matches/${matchId}/interested`)
      .set('Authorization', `Bearer ${token1}`)
      .send({ interestedSelected: true });
    expect(res.status).toBe(200);
    expect(res.body.data.interestedSelected).toBe(true);
  });

  it('POST /api/matches/compute — prevents self-matching', async () => {
    // User 1 creates a requirement listing (same user as the availability listing)
    const selfReqRes = await request(app)
      .post('/api/listings')
      .set('Authorization', `Bearer ${token1}`)
      .send({ ...requirementListing, displayTitle: 'Self Requirement' });

    // Compute matches for user 1's requirement — should NOT match user 1's own availability
    const res = await request(app)
      .post('/api/matches/compute')
      .set('Authorization', `Bearer ${token1}`)
      .send({ sourceId: selfReqRes.body.data._id });

    expect(res.status).toBe(200);
    // None of the matches should point back to user 1's own listing
    const matchesOwnListing = res.body.data.some(m => m.matchedId === listingId);
    expect(matchesOwnListing).toBe(false);
  });

  it('POST /api/matches/compute — 400 missing sourceId', async () => {
    const res = await request(app)
      .post('/api/matches/compute')
      .set('Authorization', `Bearer ${token1}`)
      .send({});
    expect(res.status).toBe(400);
  });

  it('Real-time matching creates bidirectional matches', async () => {
    const user1Matches = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    const user2Matches = await request(app).get('/api/matches').set('Authorization', `Bearer ${token2}`);

    expect(user1Matches.body.data.length).toBeGreaterThan(0);
    expect(user2Matches.body.data.length).toBeGreaterThan(0);
  });

  it('All matches have sourceModel and matchedModel as Listing', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    res.body.data.forEach((m) => {
      expect(m.sourceModel).toBe('Listing');
      expect(m.matchedModel).toBe('Listing');
    });
  });

  it('PATCH /api/matches/:matchId/viewed — marks match as viewed', async () => {
    // Get a match for user 1
    const listRes = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    expect(listRes.body.data.length).toBeGreaterThan(0);
    const testMatchId = listRes.body.data[0]._id;
    
    // Initially, viewed should be false
    expect(listRes.body.data[0].viewed).toBe(false);
    
    // Mark the match as viewed
    const res = await request(app)
      .patch(`/api/matches/${testMatchId}/viewed`)
      .set('Authorization', `Bearer ${token1}`);
    
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.match.viewed).toBe(true);
    expect(res.body.match._id).toBe(testMatchId);
    
    // Verify the change persisted
    const verifyRes = await request(app)
      .get(`/api/matches/${testMatchId}`)
      .set('Authorization', `Bearer ${token1}`);
    expect(verifyRes.body.data.viewed).toBe(true);
  });

  it('PATCH /api/matches/:matchId/viewed — 404 for non-existent match', async () => {
    const fakeId = new mongoose.Types.ObjectId();
    const res = await request(app)
      .patch(`/api/matches/${fakeId}/viewed`)
      .set('Authorization', `Bearer ${token1}`);
    
    expect(res.status).toBe(404);
  });

  it('PATCH /api/matches/:matchId/viewed — 401 without authentication', async () => {
    const listRes = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    const testMatchId = listRes.body.data[0]._id;
    
    const res = await request(app).patch(`/api/matches/${testMatchId}/viewed`);
    
    expect(res.status).toBe(401);
  });

  it('PATCH /api/matches/:matchId/viewed — prevents viewing other user\'s matches', async () => {
    // Get a match for user 1
    const listRes = await request(app).get('/api/matches').set('Authorization', `Bearer ${token1}`);
    const user1MatchId = listRes.body.data[0]._id;
    
    // Try to mark user 1's match as viewed using user 2's token
    const res = await request(app)
      .patch(`/api/matches/${user1MatchId}/viewed`)
      .set('Authorization', `Bearer ${token2}`);
    
    expect(res.status).toBe(404); // Should not find the match for user 2
  });
});
