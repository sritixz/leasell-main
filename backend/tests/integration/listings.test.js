const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');

let mongod, token, listingId;

const listingPayload = {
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
  description: 'Test listing',
  contactName: 'Test User',
  contactPhone: '+91-9000000001',
  contactEmail: 'test@example.com',
  confidence: 80,
};

beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
  const res = await request(app).post('/api/auth/register').send({ email: 'listings@test.com', password: 'pass1234' });
  token = res.body.token;
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

describe('Listings CRUD', () => {
  it('POST /api/listings — creates a listing', async () => {
    const res = await request(app)
      .post('/api/listings')
      .set('Authorization', `Bearer ${token}`)
      .send(listingPayload);
    expect(res.status).toBe(201);
    expect(res.body.data).toHaveProperty('_id');
    listingId = res.body.data._id;
  });

  it('GET /api/listings — returns list', async () => {
    const res = await request(app).get('/api/listings').set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    expect(res.body).toHaveProperty('pagination');
  });

  it('GET /api/listings/:id — returns single listing', async () => {
    const res = await request(app).get(`/api/listings/${listingId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.data._id).toBe(listingId);
  });

  it('PUT /api/listings/:id — updates listing', async () => {
    const res = await request(app)
      .put(`/api/listings/${listingId}`)
      .set('Authorization', `Bearer ${token}`)
      .send({ description: 'Updated description' });
    expect(res.status).toBe(200);
    expect(res.body.data.description).toBe('Updated description');
  });

  it('DELETE /api/listings/:id — deletes listing', async () => {
    const res = await request(app).delete(`/api/listings/${listingId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
  });

  it('GET /api/listings/:id — 404 after delete', async () => {
    const res = await request(app).get(`/api/listings/${listingId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(404);
  });

  it('GET /api/listings — 401 without token', async () => {
    const res = await request(app).get('/api/listings');
    expect(res.status).toBe(401);
  });
});
