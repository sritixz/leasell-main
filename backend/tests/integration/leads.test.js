const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');

let mongod, token, leadId;

const leadPayload = {
  classification: 'requirement',
  propertyType: 'Residential',
  subType: 'Apartment',
  configuration: '2BHK',
  dealType: 'Sale',
  location: 'BTM Layout, Blr',
  budgetMin: 5000000,
  budgetMax: 6000000,
  negotiable: true,
  size: 1000,
  sizeUnit: 'sqft',
  sizeType: 'Carpet Area',
  furnishing: 'Semi Furnished',
  propertyAge: '3-5 Years',
  bedrooms: 2,
  bathrooms: 2,
  balconies: 1,
  floor: 5,
  totalFloors: 12,
  parkingSpaces: '1 Space',
  amenities: ['Gym'],
  description: 'Test lead',
  contactName: 'Test Buyer',
  contactPhone: '+91-9000000003',
  contactEmail: 'buyer@example.com',
  confidence: 70,
};

beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
  const res = await request(app).post('/api/auth/register').send({ email: 'leads@test.com', password: 'pass1234' });
  token = res.body.token;
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

describe('Leads CRUD', () => {
  it('POST /api/leads — creates a lead', async () => {
    const res = await request(app)
      .post('/api/leads')
      .set('Authorization', `Bearer ${token}`)
      .send(leadPayload);
    expect(res.status).toBe(201);
    expect(res.body.data).toHaveProperty('_id');
    leadId = res.body.data._id;
  });

  it('GET /api/leads — returns list', async () => {
    const res = await request(app).get('/api/leads').set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    expect(res.body).toHaveProperty('pagination');
  });

  it('GET /api/leads?classification=requirement — filters by classification', async () => {
    const res = await request(app).get('/api/leads?classification=requirement').set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    res.body.data.forEach((l) => expect(l.classification).toBe('requirement'));
  });

  it('GET /api/leads/:id — returns single lead', async () => {
    const res = await request(app).get(`/api/leads/${leadId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.data._id).toBe(leadId);
  });

  it('PUT /api/leads/:id — updates lead', async () => {
    const res = await request(app)
      .put(`/api/leads/${leadId}`)
      .set('Authorization', `Bearer ${token}`)
      .send({ description: 'Updated lead description' });
    expect(res.status).toBe(200);
    expect(res.body.data.description).toBe('Updated lead description');
  });

  it('DELETE /api/leads/:id — deletes lead', async () => {
    const res = await request(app).delete(`/api/leads/${leadId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
  });

  it('GET /api/leads/:id — 404 after delete', async () => {
    const res = await request(app).get(`/api/leads/${leadId}`).set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(404);
  });
});
