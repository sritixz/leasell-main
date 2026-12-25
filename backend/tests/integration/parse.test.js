const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');

let mongod, token;

const sampleChat = `
[12/01/2024, 10:30:45 AM] John: Hi, I have a 2BHK apartment for sale in Koramangala
[12/01/2024, 10:31:12 AM] John: 1200 sqft, fully furnished
[12/01/2024, 10:31:30 AM] John: Price: 50 lakhs, negotiable
[12/01/2024, 10:32:00 AM] John: Contact: 9876543210

[12/01/2024, 11:00:00 AM] Sarah: Looking for 3BHK in Indiranagar
[12/01/2024, 11:00:30 AM] Sarah: Budget: 60-70 lakhs
[12/01/2024, 11:01:00 AM] Sarah: Rent preferred
`;

beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
  const res = await request(app).post('/api/auth/register').send({ email: 'parse@test.com', password: 'pass1234' });
  token = res.body.token;
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

describe('Parse Chat Export', () => {
  it('POST /api/listings/parse-chat — extracts listings without saving', async () => {
    const res = await request(app)
      .post('/api/listings/parse-chat')
      .set('Authorization', `Bearer ${token}`)
      .send({ chatText: sampleChat, save: false });
    
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('ok');
    expect(Array.isArray(res.body.data)).toBe(true);
    expect(res.body.saved).toBe(0);
  });

  it('POST /api/listings/parse-chat — extracts and saves listings', async () => {
    const res = await request(app)
      .post('/api/listings/parse-chat')
      .set('Authorization', `Bearer ${token}`)
      .send({ chatText: sampleChat, save: true });
    
    expect(res.status).toBe(201);
    expect(res.body.status).toBe('ok');
    expect(Array.isArray(res.body.data)).toBe(true);
    expect(res.body.saved).toBeGreaterThan(0);
    expect(res.body.total).toBeGreaterThan(0);
  });

  it('POST /api/listings/parse-chat — detects duplicates on re-parse', async () => {
    // First parse
    await request(app)
      .post('/api/listings/parse-chat')
      .set('Authorization', `Bearer ${token}`)
      .send({ chatText: sampleChat, save: true });
    
    // Second parse (should detect duplicates)
    const res = await request(app)
      .post('/api/listings/parse-chat')
      .set('Authorization', `Bearer ${token}`)
      .send({ chatText: sampleChat, save: true });
    
    expect(res.status).toBe(201);
    expect(res.body.duplicates).toBeGreaterThan(0);
  });

  it('POST /api/listings/parse-chat — 400 missing chatText', async () => {
    const res = await request(app)
      .post('/api/listings/parse-chat')
      .set('Authorization', `Bearer ${token}`)
      .send({});
    
    expect(res.status).toBe(400);
  });

  it('POST /api/listings/parse-chat — 401 unauthenticated', async () => {
    const res = await request(app)
      .post('/api/listings/parse-chat')
      .send({ chatText: sampleChat });
    
    expect(res.status).toBe(401);
  });
});
