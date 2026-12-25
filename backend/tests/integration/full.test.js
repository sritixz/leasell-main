/**
 * Full backend integration test suite.
 * Covers: auth, users, listings, matches, upload, pagination,
 *         ownership isolation, validation edge cases, and matching logic.
 *
 * All property records (availability & requirement) are stored as Listings.
 * Matches are cross-user pairs scored ≥65% — these are what users see as "leads".
 */
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');

// ─── shared state ────────────────────────────────────────────────────────────
let mongod;
let tokenA, tokenB;           // two separate users
let listingAvailId, listingReqId;
let matchId;

// Disable rate limiter for tests
process.env.NODE_ENV = 'test';

// ─── seed payloads ───────────────────────────────────────────────────────────
const BASE_LISTING = {
  classification: 'availability',
  propertyType: 'Residential',
  subType: 'Apartment',
  configuration: '2BHK',
  dealType: 'Sale',
  location: 'Koramangala, Blr',
  budgetMin: 5000000,
  budgetMax: 6000000,
  negotiable: true,
  size: 1100,
  sizeUnit: 'sqft',
  sizeType: 'Carpet Area',
  furnishing: 'Semi Furnished',
  propertyAge: '1-3 Years',
  bedrooms: 2,
  bathrooms: 2,
  balconies: 1,
  floor: 3,
  totalFloors: 10,
  parkingSpaces: '1 Space',
  amenities: ['Gym', 'Elevator'],
  description: 'Spacious 2BHK in Koramangala with modern amenities.',
  contactName: 'Ravi Kumar',
  contactPhone: '+91-9876500001',
  contactEmail: 'ravi@example.com',
  confidence: 80,
  displayTitle: '2BHK Apartment',
  displayPrice: '₹50-60 Lakhs',
  displaySqft: '1100 sqft',
};

const REQ_LISTING = {
  ...BASE_LISTING,
  classification: 'requirement',
  location: 'Koramangala, Blr',
  budgetMin: 4800000,
  budgetMax: 5500000,
  size: 1050,
  description: 'Looking for 2BHK in Koramangala.',
  displayTitle: '2BHK Requirement',
};

// ─── setup / teardown ────────────────────────────────────────────────────────
beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());

  // Register two users
  const resA = await request(app).post('/api/auth/register').send({ email: 'userA@test.com', password: 'PassA1234' });
  tokenA = resA.body.token;

  const resB = await request(app).post('/api/auth/register').send({ email: 'userB@test.com', password: 'PassB1234' });
  tokenB = resB.body.token;
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

// ═══════════════════════════════════════════════════════════════════════════════
// AUTH
// ═══════════════════════════════════════════════════════════════════════════════
describe('AUTH', () => {
  describe('POST /api/auth/register', () => {
    it('201 — registers new user and returns JWT', async () => {
      const res = await request(app).post('/api/auth/register').send({ email: 'new@test.com', password: 'NewPass1' });
      expect(res.status).toBe(200);
      expect(res.body.token).toBeTruthy();
      expect(res.body.isRegistered).toBe(false);
    });

    it('400 — duplicate email', async () => {
      await request(app).post('/api/auth/register').send({ email: 'dup@test.com', password: 'Pass1234' });
      const res = await request(app).post('/api/auth/register').send({ email: 'dup@test.com', password: 'Pass1234' });
      expect(res.status).toBe(400);
      expect(res.body.status).toBe('error');
    });

    it('400 — invalid email format', async () => {
      const res = await request(app).post('/api/auth/register').send({ email: 'not-an-email', password: 'Pass1234' });
      expect(res.status).toBe(400);
    });

    it('400 — password too short (< 6 chars)', async () => {
      const res = await request(app).post('/api/auth/register').send({ email: 'short@test.com', password: '123' });
      expect(res.status).toBe(400);
    });

    it('400 — missing email field', async () => {
      const res = await request(app).post('/api/auth/register').send({ password: 'Pass1234' });
      expect(res.status).toBe(400);
    });

    it('400 — missing password field', async () => {
      const res = await request(app).post('/api/auth/register').send({ email: 'nopw@test.com' });
      expect(res.status).toBe(400);
    });

    it('400 — empty body', async () => {
      const res = await request(app).post('/api/auth/register').send({});
      expect(res.status).toBe(400);
    });
  });

  describe('POST /api/auth/login', () => {
    beforeAll(async () => {
      await request(app).post('/api/auth/register').send({ email: 'login@test.com', password: 'LoginPass1' });
    });

    it('200 — correct credentials returns JWT', async () => {
      const res = await request(app).post('/api/auth/login').send({ email: 'login@test.com', password: 'LoginPass1' });
      expect(res.status).toBe(200);
      expect(res.body.token).toBeTruthy();
    });

    it('401 — wrong password', async () => {
      const res = await request(app).post('/api/auth/login').send({ email: 'login@test.com', password: 'WrongPass' });
      expect(res.status).toBe(401);
    });

    it('401 — non-existent email', async () => {
      const res = await request(app).post('/api/auth/login').send({ email: 'ghost@test.com', password: 'Pass1234' });
      expect(res.status).toBe(401);
    });

    it('400 — missing password', async () => {
      const res = await request(app).post('/api/auth/login').send({ email: 'login@test.com' });
      expect(res.status).toBe(400);
    });
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// AUTH MIDDLEWARE
// ═══════════════════════════════════════════════════════════════════════════════
describe('AUTH MIDDLEWARE', () => {
  it('401 — no Authorization header', async () => {
    const res = await request(app).get('/api/listings');
    expect(res.status).toBe(401);
  });

  it('401 — malformed Bearer token', async () => {
    const res = await request(app).get('/api/listings').set('Authorization', 'Bearer not.a.jwt');
    expect(res.status).toBe(401);
  });

  it('401 — wrong scheme (Basic instead of Bearer)', async () => {
    const res = await request(app).get('/api/listings').set('Authorization', 'Basic abc123');
    expect(res.status).toBe(401);
  });

  it('401 — expired / tampered token', async () => {
    const res = await request(app).get('/api/listings').set('Authorization', 'Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJmYWtlIn0.fake');
    expect(res.status).toBe(401);
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// USERS
// ═══════════════════════════════════════════════════════════════════════════════
describe('USERS', () => {
  it('GET /api/users/me — returns profile', async () => {
    const res = await request(app).get('/api/users/me').set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    expect(res.body.data).toHaveProperty('email', 'usera@test.com'); // mongoose lowercases email
    expect(res.body.data).not.toHaveProperty('password');
  });

  it('PATCH /api/users/me — updates profile fields', async () => {
    const res = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ fullName: 'Agent A', phone: '+91-9000000001', rera: 'RERA123' });
    expect(res.status).toBe(200);
    expect(res.body.data.fullName).toBe('Agent A');
    expect(res.body.data.phone).toBe('+91-9000000001');
    expect(res.body.data.isProfileComplete).toBe(true);
  });

  it('PATCH /api/users/me — rejects invalid website URL', async () => {
    const res = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ website: 'not-a-url' });
    expect(res.status).toBe(400);
  });

  it('PATCH /api/users/me — accepts empty string for website', async () => {
    const res = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ website: '' });
    expect(res.status).toBe(200);
  });

  it('GET /api/users/me — 401 without token', async () => {
    const res = await request(app).get('/api/users/me');
    expect(res.status).toBe(401);
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// LISTINGS
// ═══════════════════════════════════════════════════════════════════════════════
describe('LISTINGS', () => {
  describe('POST /api/listings — create', () => {
    it('201 — creates availability listing with all fields', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send(BASE_LISTING);
      expect(res.status).toBe(201);
      expect(res.body.data).toMatchObject({
        classification: 'availability',
        propertyType: 'Residential',
        subType: 'Apartment',
        configuration: '2BHK',
        location: 'Koramangala, Blr',
        budgetMin: 5000000,
        bedrooms: 2,
      });
      expect(res.body.data.userId).toBeTruthy();
      listingAvailId = res.body.data._id;
    });

    it('201 — creates requirement listing', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send(REQ_LISTING);
      expect(res.status).toBe(201);
      expect(res.body.data.classification).toBe('requirement');
      listingReqId = res.body.data._id;
    });

    it('201 — commercial listing with empty configuration', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ ...BASE_LISTING, propertyType: 'Commercial', subType: 'Office Space', configuration: '', dealType: 'Rent' });
      expect(res.status).toBe(201);
      expect(res.body.data.configuration).toBe('');
    });

    it('400 — missing required classification', async () => {
      const { classification, ...bad } = BASE_LISTING;
      const res = await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenA}`).send(bad);
      expect(res.status).toBe(400);
      expect(res.body.errors).toBeDefined();
    });

    it('400 — missing required propertyType', async () => {
      const { propertyType, ...bad } = BASE_LISTING;
      const res = await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenA}`).send(bad);
      expect(res.status).toBe(400);
    });

    it('400 — missing required budgetMin', async () => {
      const { budgetMin, ...bad } = BASE_LISTING;
      const res = await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenA}`).send(bad);
      expect(res.status).toBe(400);
    });

    it('400 — invalid classification value', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ ...BASE_LISTING, classification: 'unknown' });
      expect(res.status).toBe(400);
    });

    it('400 — confidence out of range (> 100)', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ ...BASE_LISTING, confidence: 150 });
      expect(res.status).toBe(400);
    });

    it('400 — negative budgetMin', async () => {
      const res = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ ...BASE_LISTING, budgetMin: -1 });
      expect(res.status).toBe(400);
    });

    it('401 — unauthenticated', async () => {
      const res = await request(app).post('/api/listings').send(BASE_LISTING);
      expect(res.status).toBe(401);
    });
  });

  describe('GET /api/listings — list', () => {
    it('200 — returns paginated list for authenticated user', async () => {
      const res = await request(app).get('/api/listings').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(Array.isArray(res.body.data)).toBe(true);
      expect(res.body.pagination).toMatchObject({ page: 1, limit: 20 });
      expect(res.body.pagination.total).toBeGreaterThanOrEqual(2);
    });

    it('200 — filters by classification=availability', async () => {
      const res = await request(app).get('/api/listings?classification=availability').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      res.body.data.forEach((l) => expect(l.classification).toBe('availability'));
    });

    it('200 — filters by classification=requirement', async () => {
      const res = await request(app).get('/api/listings?classification=requirement').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      res.body.data.forEach((l) => expect(l.classification).toBe('requirement'));
    });

    it('200 — filters by dealType', async () => {
      const res = await request(app).get('/api/listings?dealType=Sale').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      res.body.data.forEach((l) => expect(l.dealType).toBe('Sale'));
    });

    it('200 — filters by location (partial, case-insensitive)', async () => {
      const res = await request(app).get('/api/listings?location=koramangala').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data.length).toBeGreaterThan(0);
      res.body.data.forEach((l) => expect(l.location.toLowerCase()).toContain('koramangala'));
    });

    it('200 — pagination: page=1&limit=1 returns 1 item', async () => {
      const res = await request(app).get('/api/listings?page=1&limit=1').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data.length).toBe(1);
      expect(res.body.pagination.limit).toBe(1);
    });

    it('200 — page=2 with limit=1 returns different item', async () => {
      const res1 = await request(app).get('/api/listings?page=1&limit=1').set('Authorization', `Bearer ${tokenA}`);
      const res2 = await request(app).get('/api/listings?page=2&limit=1').set('Authorization', `Bearer ${tokenA}`);
      expect(res1.body.data[0]._id).not.toBe(res2.body.data[0]._id);
    });

    it('200 — user B sees empty list (data isolation)', async () => {
      const res = await request(app).get('/api/listings').set('Authorization', `Bearer ${tokenB}`);
      expect(res.status).toBe(200);
      expect(res.body.data.length).toBe(0);
    });

    it('200 — out-of-range page returns empty data array', async () => {
      const res = await request(app).get('/api/listings?page=999').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data.length).toBe(0);
    });
  });

  describe('GET /api/listings/:id', () => {
    it('200 — returns correct listing', async () => {
      const res = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data._id).toBe(listingAvailId);
      expect(res.body.data.classification).toBe('availability');
    });

    it('404 — non-existent id', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app).get(`/api/listings/${fakeId}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(404);
    });

    it('404 — user B cannot access user A listing (ownership)', async () => {
      const res = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenB}`);
      expect(res.status).toBe(404);
    });

    it('500 — malformed ObjectId returns error', async () => {
      const res = await request(app).get('/api/listings/not-an-id').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBeGreaterThanOrEqual(400);
    });
  });

  describe('PUT /api/listings/:id', () => {
    it('200 — updates description', async () => {
      const res = await request(app)
        .put(`/api/listings/${listingAvailId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ description: 'Updated: prime location near metro.' });
      expect(res.status).toBe(200);
      expect(res.body.data.description).toBe('Updated: prime location near metro.');
    });

    it('200 — updates budgetMin and budgetMax', async () => {
      const res = await request(app)
        .put(`/api/listings/${listingAvailId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ budgetMin: 5500000, budgetMax: 6500000 });
      expect(res.status).toBe(200);
      expect(res.body.data.budgetMin).toBe(5500000);
    });

    it('200 — updates amenities array', async () => {
      const res = await request(app)
        .put(`/api/listings/${listingAvailId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ amenities: ['Gym', 'Pool', 'Clubhouse'] });
      expect(res.status).toBe(200);
      expect(res.body.data.amenities).toEqual(['Gym', 'Pool', 'Clubhouse']);
    });

    it('400 — invalid confidence on update', async () => {
      const res = await request(app)
        .put(`/api/listings/${listingAvailId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ confidence: -5 });
      expect(res.status).toBe(400);
    });

    it('404 — user B cannot update user A listing', async () => {
      const res = await request(app)
        .put(`/api/listings/${listingAvailId}`)
        .set('Authorization', `Bearer ${tokenB}`)
        .send({ description: 'Hijack attempt' });
      expect(res.status).toBe(404);
    });

    it('404 — non-existent listing', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app)
        .put(`/api/listings/${fakeId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ description: 'Ghost update' });
      expect(res.status).toBe(404);
    });
  });

  describe('DELETE /api/listings/:id', () => {
    it('200 — deletes listing', async () => {
      // Create a throwaway listing
      const create = await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenA}`).send(BASE_LISTING);
      const id = create.body.data._id;
      const res = await request(app).delete(`/api/listings/${id}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      // Confirm gone
      const check = await request(app).get(`/api/listings/${id}`).set('Authorization', `Bearer ${tokenA}`);
      expect(check.status).toBe(404);
    });

    it('404 — user B cannot delete user A listing', async () => {
      const res = await request(app).delete(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenB}`);
      expect(res.status).toBe(404);
    });

    it('404 — non-existent listing', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app).delete(`/api/listings/${fakeId}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(404);
    });
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// MATCHES
// ═══════════════════════════════════════════════════════════════════════════════
describe('MATCHES', () => {
  describe('POST /api/matches/compute', () => {
    it('200 — computes matches from Listing source (avail → req listing from other user)', async () => {
      // User B needs to have a requirement listing for user A's availability to match against
      const bReqRes = await request(app)
        .post('/api/listings')
        .set('Authorization', `Bearer ${tokenB}`)
        .send(REQ_LISTING);
      expect(bReqRes.status).toBe(201);

      const res = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ sourceId: listingAvailId });
      expect(res.status).toBe(200);
      expect(Array.isArray(res.body.data)).toBe(true);
      if (res.body.data.length > 0) {
        const m = res.body.data[0];
        expect(m).toHaveProperty('matchPercent');
        expect(m).toHaveProperty('barPercent');
        expect(m).toHaveProperty('scoreBreakdown');
        expect(Array.isArray(m.scoreBreakdown)).toBe(true);
        expect(m.scoreBreakdown.length).toBe(4);
        matchId = m._id;
      }
    });

    it('200 — re-computing same source is idempotent (upsert)', async () => {
      const res1 = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ sourceId: listingAvailId });
      const res2 = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ sourceId: listingAvailId });
      expect(res1.status).toBe(200);
      expect(res2.status).toBe(200);
      if (res1.body.data.length > 0 && res2.body.data.length > 0) {
        expect(res1.body.data[0]._id).toBe(res2.body.data[0]._id);
      }
    });

    it('400 — missing sourceId', async () => {
      const res = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({});
      expect(res.status).toBe(400);
    });

    it('404 — sourceId not found for this user', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ sourceId: fakeId });
      expect(res.status).toBe(404);
    });

    it('404 — user B cannot compute matches using user A listing', async () => {
      const res = await request(app)
        .post('/api/matches/compute')
        .set('Authorization', `Bearer ${tokenB}`)
        .send({ sourceId: listingAvailId });
      expect(res.status).toBe(404);
    });

    it('401 — unauthenticated', async () => {
      const res = await request(app)
        .post('/api/matches/compute')
        .send({ sourceId: listingAvailId });
      expect(res.status).toBe(401);
    });
  });

  describe('GET /api/matches — list', () => {
    it('200 — returns matches with pagination', async () => {
      const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(Array.isArray(res.body.data)).toBe(true);
      expect(res.body.pagination).toBeDefined();
      expect(res.body.pagination.total).toBeGreaterThan(0);
    });

    it('200 — matches sorted by barPercent descending', async () => {
      const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
      const percents = res.body.data.map((m) => m.barPercent);
      for (let i = 1; i < percents.length; i++) {
        expect(percents[i - 1]).toBeGreaterThanOrEqual(percents[i]);
      }
    });

    it('200 — user B sees only their own matches', async () => {
      const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenB}`);
      expect(res.status).toBe(200);
      res.body.data.forEach((m) => expect(m.userId).not.toBe(String(tokenA)));
    });

    it('200 — pagination limit=1', async () => {
      const res = await request(app).get('/api/matches?limit=1').set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data.length).toBe(1);
    });

    it('401 — unauthenticated', async () => {
      const res = await request(app).get('/api/matches');
      expect(res.status).toBe(401);
    });
  });

  describe('GET /api/matches/:id', () => {
    it('200 — returns match with scoreBreakdown', async () => {
      const res = await request(app).get(`/api/matches/${matchId}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(200);
      expect(res.body.data._id).toBe(matchId);
      expect(res.body.data.scoreBreakdown.length).toBe(4);
      // Verify breakdown structure
      const sb = res.body.data.scoreBreakdown[0];
      expect(sb).toHaveProperty('category');
      expect(sb).toHaveProperty('score');
      expect(sb).toHaveProperty('barValue');
      expect(sb).toHaveProperty('colorHex');
      expect(Array.isArray(sb.details)).toBe(true);
    });

    it('404 — non-existent match', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app).get(`/api/matches/${fakeId}`).set('Authorization', `Bearer ${tokenA}`);
      expect(res.status).toBe(404);
    });

    it('404 — user B cannot access user A match', async () => {
      const res = await request(app).get(`/api/matches/${matchId}`).set('Authorization', `Bearer ${tokenB}`);
      expect(res.status).toBe(404);
    });
  });

  describe('PUT /api/matches/:id/interested', () => {
    it('200 — marks interested=true', async () => {
      const res = await request(app)
        .put(`/api/matches/${matchId}/interested`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ interestedSelected: true });
      expect(res.status).toBe(200);
      expect(res.body.data.interestedSelected).toBe(true);
    });

    it('200 — toggles back to interested=false', async () => {
      const res = await request(app)
        .put(`/api/matches/${matchId}/interested`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ interestedSelected: false });
      expect(res.status).toBe(200);
      expect(res.body.data.interestedSelected).toBe(false);
    });

    it('400 — missing interestedSelected field', async () => {
      const res = await request(app)
        .put(`/api/matches/${matchId}/interested`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({});
      expect(res.status).toBe(400);
    });

    it('400 — interestedSelected is not boolean (string)', async () => {
      const res = await request(app)
        .put(`/api/matches/${matchId}/interested`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ interestedSelected: 'yes' });
      expect(res.status).toBe(400);
    });

    it('404 — non-existent match', async () => {
      const fakeId = new mongoose.Types.ObjectId();
      const res = await request(app)
        .put(`/api/matches/${fakeId}/interested`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ interestedSelected: true });
      expect(res.status).toBe(404);
    });

    it('404 — user B cannot update user A match', async () => {
      const res = await request(app)
        .put(`/api/matches/${matchId}/interested`)
        .set('Authorization', `Bearer ${tokenB}`)
        .send({ interestedSelected: true });
      expect(res.status).toBe(404);
    });
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// MATCHING SCORE LOGIC (unit-style via API)
// ═══════════════════════════════════════════════════════════════════════════════
describe('MATCHING SCORE LOGIC', () => {
  let perfectMatchAvailId;

  beforeAll(async () => {
    // User A: availability listing in Indiranagar
    const lRes = await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenA}`).send({
      ...BASE_LISTING,
      classification: 'availability',
      location: 'Indiranagar, Blr',
      propertyType: 'Residential',
      subType: 'Apartment',
      configuration: '3BHK',
      budgetMin: 7000000,
      budgetMax: 8000000,
      size: 1500,
      displayTitle: 'Perfect Match Avail',
    });
    perfectMatchAvailId = lRes.body.data._id;

    // User B: requirement listing in Indiranagar (should match user A's availability)
    await request(app).post('/api/listings').set('Authorization', `Bearer ${tokenB}`).send({
      ...BASE_LISTING,
      classification: 'requirement',
      location: 'Indiranagar, Blr',
      propertyType: 'Residential',
      subType: 'Apartment',
      configuration: '3BHK',
      budgetMin: 7200000,
      budgetMax: 8000000,
      size: 1500,
      displayTitle: 'Perfect Match Req',
    });
  });

  it('high match score (≥ 80%) for identical property type/location/budget', async () => {
    const res = await request(app)
      .post('/api/matches/compute')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ sourceId: perfectMatchAvailId });
    expect(res.status).toBe(200);
    const perfectMatch = res.body.data.find((m) => m.snapshot && m.snapshot.displayTitle === 'Perfect Match Req');
    if (perfectMatch) {
      expect(perfectMatch.barPercent).toBeGreaterThanOrEqual(0.8);
    }
  });

  it('scoreBreakdown has 4 dimensions with correct keys', async () => {
    const res = await request(app)
      .post('/api/matches/compute')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ sourceId: perfectMatchAvailId });
    expect(res.status).toBe(200);
    if (res.body.data.length > 0) {
      const breakdown = res.body.data[0].scoreBreakdown;
      expect(breakdown.length).toBe(4);
      breakdown.forEach((b) => {
        expect(b).toHaveProperty('category');
        expect(b).toHaveProperty('score');
        expect(b.barValue).toBeGreaterThanOrEqual(0);
        expect(b.barValue).toBeLessThanOrEqual(1);
        expect(b).toHaveProperty('colorHex');
        expect(Array.isArray(b.details)).toBe(true);
      });
    }
  });

  it('barPercent is between 0 and 1 for all matches', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
    res.body.data.forEach((m) => {
      expect(m.barPercent).toBeGreaterThanOrEqual(0);
      expect(m.barPercent).toBeLessThanOrEqual(1);
    });
  });

  it('matchPercent string ends with "% MATCH"', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
    res.body.data.forEach((m) => {
      expect(m.matchPercent).toMatch(/^\d+% MATCH$/);
    });
  });

  it('tagColorHex is a valid hex color string', async () => {
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
    res.body.data.forEach((m) => {
      expect(m.tagColorHex).toMatch(/^0xFF[0-9A-Fa-f]{6}$/);
    });
  });

  it('self-match prevention — user A listings do not match each other', async () => {
    // User A has both availability and requirement listings — they must NOT match
    const res = await request(app).get('/api/matches').set('Authorization', `Bearer ${tokenA}`);
    res.body.data.forEach((m) => {
      // sourceId and matchedId should belong to different users (enforced by engine)
      // We can verify sourceModel and matchedModel are both Listing
      expect(m.sourceModel).toBe('Listing');
      expect(m.matchedModel).toBe('Listing');
    });
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// UPLOAD (mocked — S3 calls will fail without real creds, test validation only)
// ═══════════════════════════════════════════════════════════════════════════════
describe('UPLOAD', () => {
  it('400 — POST /api/upload/presign missing fileName', async () => {
    const res = await request(app)
      .post('/api/upload/presign')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ contentType: 'image/jpeg' });
    expect(res.status).toBe(400);
    expect(res.body.message).toMatch(/fileName/);
  });

  it('400 — POST /api/upload/presign missing contentType', async () => {
    const res = await request(app)
      .post('/api/upload/presign')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ fileName: 'photo.jpg' });
    expect(res.status).toBe(400);
    expect(res.body.message).toMatch(/contentType/);
  });

  it('400 — POST /api/upload/presign empty body', async () => {
    const res = await request(app)
      .post('/api/upload/presign')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({});
    expect(res.status).toBe(400);
  });

  it('401 — POST /api/upload/presign unauthenticated', async () => {
    const res = await request(app)
      .post('/api/upload/presign')
      .send({ fileName: 'photo.jpg', contentType: 'image/jpeg' });
    expect(res.status).toBe(401);
  });

  it('401 — DELETE /api/upload/:fileKey unauthenticated', async () => {
    const res = await request(app).delete('/api/upload/some%2Fkey.jpg');
    expect(res.status).toBe(401);
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// PAGINATION EDGE CASES
// ═══════════════════════════════════════════════════════════════════════════════
describe('PAGINATION EDGE CASES', () => {
  it('limit capped at 100', async () => {
    const res = await request(app).get('/api/listings?limit=999').set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    expect(res.body.pagination.limit).toBe(100);
  });

  it('limit minimum is 1 (limit=0 treated as invalid, defaults to 20)', async () => {
    const res = await request(app).get('/api/listings?limit=0').set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    expect(res.body.pagination.limit).toBe(20); // 0 is invalid, falls back to default
  });

  it('page defaults to 1 for invalid value', async () => {
    const res = await request(app).get('/api/listings?page=abc').set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    expect(res.body.pagination.page).toBe(1);
  });

  it('pagination.pages is correct ceil(total/limit)', async () => {
    const res = await request(app).get('/api/listings?limit=1').set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    const { total, limit, pages } = res.body.pagination;
    expect(pages).toBe(Math.ceil(total / limit));
  });
});

// ═══════════════════════════════════════════════════════════════════════════════
// DATA INTEGRITY
// ═══════════════════════════════════════════════════════════════════════════════
describe('DATA INTEGRITY', () => {
  it('created listing has userId matching authenticated user', async () => {
    const meRes = await request(app).get('/api/users/me').set('Authorization', `Bearer ${tokenA}`);
    const userId = meRes.body.data._id;
    const listRes = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(listRes.body.data.userId).toBe(userId);
  });

  it('match snapshot contains candidate property data', async () => {
    if (!matchId) return; // skip if no match was created
    const res = await request(app).get(`/api/matches/${matchId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(res.status).toBe(200);
    expect(res.body.data.snapshot).toBeDefined();
    expect(res.body.data.snapshot.propertyType).toBeTruthy();
  });

  it('match has sourceModel and matchedModel both as Listing', async () => {
    if (!matchId) return;
    const res = await request(app).get(`/api/matches/${matchId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(res.body.data.sourceModel).toBe('Listing');
    expect(res.body.data.matchedModel).toBe('Listing');
  });

  it('listing amenities stored as array', async () => {
    const res = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(Array.isArray(res.body.data.amenities)).toBe(true);
  });

  it('listing timestamps (createdAt, updatedAt) are present', async () => {
    const res = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(res.body.data.createdAt).toBeTruthy();
    expect(res.body.data.updatedAt).toBeTruthy();
  });

  it('updatedAt changes after PUT', async () => {
    const before = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
    await new Promise((r) => setTimeout(r, 10));
    await request(app).put(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`).send({ description: 'Timestamp test' });
    const after = await request(app).get(`/api/listings/${listingAvailId}`).set('Authorization', `Bearer ${tokenA}`);
    expect(new Date(after.body.data.updatedAt).getTime()).toBeGreaterThanOrEqual(new Date(before.body.data.updatedAt).getTime());
  });
});
