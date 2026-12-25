const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('../../src/app');
const Listing = require('../../src/models/Listing');

let mongod, token;

// ── Rich seed data covering real-life scenarios
const seedListings = [
  // Bangalore - Indiranagar
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Sale',
    location: 'Indiranagar, Bangalore',
    budgetMin: 4500000,
    budgetMax: 5000000,
    negotiable: true,
    size: 1200,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 5,
    totalFloors: 12,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK Apartment in Indiranagar',
    displayPrice: '₹45-50 Lakhs',
  },
  // Bangalore - Koramangala
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '3BHK',
    dealType: 'Sale',
    location: 'Koramangala, Bangalore',
    budgetMin: 7500000,
    budgetMax: 8000000,
    negotiable: false,
    size: 1600,
    sizeUnit: 'sqft',
    furnishing: 'Semi Furnished',
    bedrooms: 3,
    bathrooms: 3,
    floor: 8,
    totalFloors: 15,
    parkingSpaces: '2 Spaces',
    displayTitle: '3BHK Luxury Apartment',
  },
  // Bangalore - Whitefield
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Villa',
    configuration: '4BHK',
    dealType: 'Sale',
    location: 'Whitefield, Bangalore',
    budgetMin: 12000000,
    budgetMax: 15000000,
    negotiable: true,
    size: 3000,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 4,
    bathrooms: 4,
    floor: 0,
    totalFloors: 2,
    parkingSpaces: '3 Spaces',
    displayTitle: '4BHK Villa in Whitefield',
    description: 'Luxury villa with private garden and swimming pool',
  },
  // Bangalore - HSR Layout (Rent)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Rent',
    location: 'HSR Layout, Bangalore',
    budgetMin: 25000,
    budgetMax: 30000,
    negotiable: true,
    size: 1100,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 3,
    totalFloors: 6,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK for Rent in HSR Layout',
  },
  // Bangalore - BTM Layout (Rent, budget)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '1BHK',
    dealType: 'Rent',
    location: 'BTM Layout, Bangalore',
    budgetMin: 12000,
    budgetMax: 15000,
    negotiable: false,
    size: 550,
    sizeUnit: 'sqft',
    furnishing: 'Unfurnished',
    bedrooms: 1,
    bathrooms: 1,
    floor: 2,
    totalFloors: 5,
    parkingSpaces: '',
    displayTitle: '1BHK for Rent in BTM Layout',
  },
  // Mumbai - Bandra
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Sale',
    location: 'Bandra, Mumbai',
    budgetMin: 18000000,
    budgetMax: 20000000,
    negotiable: false,
    size: 950,
    sizeUnit: 'sqft',
    furnishing: 'Semi Furnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 10,
    totalFloors: 20,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK in Bandra Mumbai',
  },
  // Mumbai - Andheri (Rent)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '1BHK',
    dealType: 'Rent',
    location: 'Andheri West, Mumbai',
    budgetMin: 35000,
    budgetMax: 40000,
    negotiable: true,
    size: 600,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 1,
    bathrooms: 1,
    floor: 6,
    totalFloors: 12,
    parkingSpaces: '1 Space',
    displayTitle: '1BHK Furnished Flat in Andheri',
  },
  // Hyderabad - Gachibowli (Commercial)
  {
    classification: 'availability',
    propertyType: 'Commercial',
    subType: 'Office Space',
    configuration: '',
    dealType: 'Rent',
    location: 'Gachibowli, Hyderabad',
    budgetMin: 80000,
    budgetMax: 100000,
    negotiable: true,
    size: 2000,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 0,
    bathrooms: 2,
    floor: 4,
    totalFloors: 10,
    parkingSpaces: '5 Spaces',
    displayTitle: 'Office Space in Gachibowli',
    description: 'Premium office space in Hyderabad tech corridor',
  },
  // Hyderabad - Jubilee Hills (Villa)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Villa',
    configuration: '3BHK',
    dealType: 'Sale',
    location: 'Jubilee Hills, Hyderabad',
    budgetMin: 9000000,
    budgetMax: 11000000,
    negotiable: true,
    size: 2200,
    sizeUnit: 'sqft',
    furnishing: 'Semi Furnished',
    bedrooms: 3,
    bathrooms: 3,
    floor: 0,
    totalFloors: 2,
    parkingSpaces: '2 Spaces',
    displayTitle: '3BHK Villa in Jubilee Hills',
  },
  // Pune - Hinjewadi (IT hub, Rent)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Rent',
    location: 'Hinjewadi, Pune',
    budgetMin: 18000,
    budgetMax: 22000,
    negotiable: true,
    size: 900,
    sizeUnit: 'sqft',
    furnishing: 'Semi Furnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 4,
    totalFloors: 8,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK near IT Park Hinjewadi',
    description: 'Ideal for IT professionals near Hinjewadi tech park',
  },
  // Bangalore - Koramangala (PG)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'PG',
    configuration: 'Studio',
    dealType: 'PG',
    location: 'Koramangala, Bangalore',
    budgetMin: 8000,
    budgetMax: 10000,
    negotiable: false,
    size: 200,
    sizeUnit: 'sqft',
    furnishing: 'Fully Furnished',
    bedrooms: 1,
    bathrooms: 1,
    floor: 1,
    totalFloors: 3,
    parkingSpaces: '',
    displayTitle: 'PG in Koramangala',
    description: 'Paying guest accommodation with meals included',
  },
  // Bangalore - Electronic City (Plot)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Plot',
    configuration: '',
    dealType: 'Sale',
    location: 'Electronic City, Bangalore',
    budgetMin: 3500000,
    budgetMax: 4000000,
    negotiable: true,
    size: 1200,
    sizeUnit: 'sqft',
    furnishing: '',
    bedrooms: 0,
    bathrooms: 0,
    floor: 0,
    totalFloors: 0,
    parkingSpaces: '',
    displayTitle: 'Residential Plot in Electronic City',
  },
  // Bangalore - Marathahalli (budget 2BHK)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Sale',
    location: 'Marathahalli, Bangalore',
    budgetMin: 3800000,
    budgetMax: 4200000,
    negotiable: true,
    size: 1050,
    sizeUnit: 'sqft',
    furnishing: 'Unfurnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 2,
    totalFloors: 7,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK Apartment in Marathahalli',
  },
  // Bangalore - Sarjapur (3BHK, high budget)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '3BHK',
    dealType: 'Sale',
    location: 'Sarjapur Road, Bangalore',
    budgetMin: 8500000,
    budgetMax: 9500000,
    negotiable: false,
    size: 1800,
    sizeUnit: 'sqft',
    furnishing: 'Semi Furnished',
    bedrooms: 3,
    bathrooms: 3,
    floor: 12,
    totalFloors: 20,
    parkingSpaces: '2 Spaces',
    displayTitle: '3BHK Premium Apartment Sarjapur',
  },
  // Bangalore - Yelahanka (affordable)
  {
    classification: 'availability',
    propertyType: 'Residential',
    subType: 'Apartment',
    configuration: '2BHK',
    dealType: 'Sale',
    location: 'Yelahanka, Bangalore',
    budgetMin: 2800000,
    budgetMax: 3200000,
    negotiable: true,
    size: 950,
    sizeUnit: 'sqft',
    furnishing: 'Unfurnished',
    bedrooms: 2,
    bathrooms: 2,
    floor: 1,
    totalFloors: 4,
    parkingSpaces: '1 Space',
    displayTitle: '2BHK Affordable Apartment Yelahanka',
  },
];

// ── Helpers
const get = (path) =>
  request(app).get(path).set('Authorization', `Bearer ${token}`);

// Reset the in-memory filter cache so each test run queries fresh data
const { getFilterOptions } = require('../../src/services/search.service');

// ── Setup / Teardown
beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());

  // Register a test user and get token
  const res = await request(app)
    .post('/api/auth/register')
    .send({ email: 'search@test.com', password: 'pass1234' });
  token = res.body.token;

  // Get userId directly from DB (register doesn't return it)
  const User = require('../../src/models/User');
  const user = await User.findOne({ email: 'search@test.com' });
  const userId = user._id;

  await Listing.insertMany(
    seedListings.map((l) => ({
      ...l,
      userId,
      sizeType: l.sizeType || 'Carpet Area',
      propertyAge: l.propertyAge || '',
      balconies: l.balconies || 0,
      amenities: l.amenities || [],
      description: l.description || '',
      contactName: '',
      contactPhone: '',
      contactEmail: '',
      confidence: 80,
      embeddingId: '',
      displaySqft: '',
    }))
  );

  // Ensure text index is created (MongoMemoryServer respects schema indexes)
  await Listing.ensureIndexes();
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 1 — Text search
// ─────────────────────────────────────────────────────────────────────────────
describe('Text search (q param)', () => {
  it('finds listings by location keyword "Indiranagar"', async () => {
    const res = await get('/api/search?q=Indiranagar');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.location.toLowerCase()).toContain('indiranagar')
    );
  });

  it('finds listings by location keyword "Koramangala"', async () => {
    const res = await get('/api/search?q=Koramangala');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.location.toLowerCase()).toContain('koramangala')
    );
  });

  it('finds listings by configuration keyword "3BHK"', async () => {
    const res = await get('/api/search?q=3BHK');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.configuration).toBe('3BHK')
    );
  });

  it('finds office space by description keyword "tech corridor"', async () => {
    const res = await get('/api/search?q=tech+corridor');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    expect(res.body.data[0].subType).toBe('Office Space');
  });

  it('finds villa by description keyword "swimming pool"', async () => {
    const res = await get('/api/search?q=swimming+pool');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    const hasVilla = res.body.data.some((l) => l.subType === 'Villa');
    expect(hasVilla).toBe(true);
  });

  it('returns empty for a nonsense query', async () => {
    const res = await get('/api/search?q=xyznonexistentlocation999');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBe(0);
    expect(res.body.pagination.total).toBe(0);
  });

  it('returns 401 without auth token', async () => {
    const res = await request(app).get('/api/search?q=Bangalore');
    expect(res.status).toBe(401);
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 2 — Filter: Deal Type
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: dealType', () => {
  it('returns only Sale listings', async () => {
    const res = await get('/api/search?dealType=Sale');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.dealType).toBe('Sale'));
  });

  it('returns only Rent listings', async () => {
    const res = await get('/api/search?dealType=Rent');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.dealType).toBe('Rent'));
  });

  it('returns only PG listings', async () => {
    const res = await get('/api/search?dealType=PG');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.dealType).toBe('PG'));
  });

  it('returns Sale and Rent when both specified (comma-separated)', async () => {
    const res = await get('/api/search?dealType=Sale,Rent');
    expect(res.status).toBe(200);
    const types = [...new Set(res.body.data.map((l) => l.dealType))];
    expect(types).toContain('Sale');
    expect(types).toContain('Rent');
    res.body.data.forEach((l) =>
      expect(['Sale', 'Rent']).toContain(l.dealType)
    );
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 3 — Filter: Configuration / Bedrooms
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: configuration & bedrooms', () => {
  it('returns only 2BHK listings', async () => {
    const res = await get('/api/search?configuration=2BHK');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.configuration).toBe('2BHK'));
  });

  it('returns 2BHK and 3BHK when both specified', async () => {
    const res = await get('/api/search?configuration=2BHK,3BHK');
    expect(res.status).toBe(200);
    res.body.data.forEach((l) =>
      expect(['2BHK', '3BHK']).toContain(l.configuration)
    );
  });

  it('returns listings with at least 3 bedrooms (bedroomsMin=3)', async () => {
    const res = await get('/api/search?bedroomsMin=3');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.bedrooms).toBeGreaterThanOrEqual(3));
  });

  it('returns listings with at most 1 bedroom (bedroomsMax=1)', async () => {
    const res = await get('/api/search?bedroomsMax=1');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.bedrooms).toBeLessThanOrEqual(1));
  });

  it('returns listings with exactly 2 bedrooms (min=2, max=2)', async () => {
    const res = await get('/api/search?bedroomsMin=2&bedroomsMax=2');
    expect(res.status).toBe(200);
    res.body.data.forEach((l) => expect(l.bedrooms).toBe(2));
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 4 — Filter: Budget Range
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: budget range', () => {
  it('returns listings within ₹40-50 Lakhs (4000000-5000000)', async () => {
    const res = await get('/api/search?budgetMin=4000000&budgetMax=5000000');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    // Each result must overlap with the requested range
    res.body.data.forEach((l) => {
      expect(l.budgetMin).toBeLessThanOrEqual(5000000);
      expect(l.budgetMax).toBeGreaterThanOrEqual(4000000);
    });
  });

  it('returns listings under ₹20 Lakhs (budgetMax=2000000)', async () => {
    const res = await get('/api/search?budgetMax=2000000');
    expect(res.status).toBe(200);
    res.body.data.forEach((l) =>
      expect(l.budgetMin).toBeLessThanOrEqual(2000000)
    );
  });

  it('returns listings above ₹1 Cr (budgetMin=10000000)', async () => {
    const res = await get('/api/search?budgetMin=10000000');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.budgetMax).toBeGreaterThanOrEqual(10000000)
    );
  });

  it('returns no results for an impossible budget range', async () => {
    // No listing has budgetMax >= 999 Cr
    const res = await get('/api/search?budgetMin=99900000000');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBe(0);
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 5 — Filter: Size Range
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: size range', () => {
  it('returns listings between 1000-1500 sqft', async () => {
    const res = await get('/api/search?sizeMin=1000&sizeMax=1500');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.size).toBeGreaterThanOrEqual(1000);
      expect(l.size).toBeLessThanOrEqual(1500);
    });
  });

  it('returns listings larger than 2000 sqft', async () => {
    const res = await get('/api/search?sizeMin=2000');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.size).toBeGreaterThanOrEqual(2000));
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 6 — Filter: Furnishing
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: furnishing', () => {
  it('returns only Fully Furnished listings', async () => {
    const res = await get('/api/search?furnishing=Fully+Furnished');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.furnishing).toBe('Fully Furnished'));
  });

  it('returns Fully Furnished and Semi Furnished', async () => {
    const res = await get('/api/search?furnishing=Fully+Furnished,Semi+Furnished');
    expect(res.status).toBe(200);
    res.body.data.forEach((l) =>
      expect(['Fully Furnished', 'Semi Furnished']).toContain(l.furnishing)
    );
  });

  it('returns only Unfurnished listings', async () => {
    const res = await get('/api/search?furnishing=Unfurnished');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.furnishing).toBe('Unfurnished'));
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 7 — Filter: Property Type & Sub Type
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: propertyType & subType', () => {
  it('returns only Commercial listings', async () => {
    const res = await get('/api/search?propertyType=Commercial');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.propertyType).toBe('Commercial'));
  });

  it('returns only Villa sub-type', async () => {
    const res = await get('/api/search?subType=Villa');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.subType).toBe('Villa'));
  });

  it('returns Apartment and Villa sub-types', async () => {
    const res = await get('/api/search?subType=Apartment,Villa');
    expect(res.status).toBe(200);
    res.body.data.forEach((l) =>
      expect(['Apartment', 'Villa']).toContain(l.subType)
    );
  });

  it('returns only Plot listings', async () => {
    const res = await get('/api/search?subType=Plot');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.subType).toBe('Plot'));
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 8 — Filter: Negotiable
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: negotiable', () => {
  it('returns only negotiable listings', async () => {
    const res = await get('/api/search?negotiable=true');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.negotiable).toBe(true));
  });

  it('returns only non-negotiable listings', async () => {
    const res = await get('/api/search?negotiable=false');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => expect(l.negotiable).toBe(false));
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 9 — Location fallback (no text query)
// ─────────────────────────────────────────────────────────────────────────────
describe('Filter: location regex (no q param)', () => {
  it('finds Bangalore listings via location param', async () => {
    const res = await get('/api/search?location=Bangalore');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.location.toLowerCase()).toContain('bangalore')
    );
  });

  it('finds Mumbai listings via location param', async () => {
    const res = await get('/api/search?location=Mumbai');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.location.toLowerCase()).toContain('mumbai')
    );
  });

  it('finds Hyderabad listings via location param', async () => {
    const res = await get('/api/search?location=Hyderabad');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) =>
      expect(l.location.toLowerCase()).toContain('hyderabad')
    );
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 10 — Real-life combined queries
// ─────────────────────────────────────────────────────────────────────────────
describe('Real-life combined queries', () => {
  it('2BHK for Sale in Bangalore under ₹50L', async () => {
    const res = await get(
      '/api/search?location=Bangalore&configuration=2BHK&dealType=Sale&budgetMax=5000000'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.configuration).toBe('2BHK');
      expect(l.dealType).toBe('Sale');
      expect(l.budgetMin).toBeLessThanOrEqual(5000000);
      expect(l.location.toLowerCase()).toContain('bangalore');
    });
  });

  it('Furnished 2BHK for Rent under ₹30k/month', async () => {
    const res = await get(
      '/api/search?configuration=2BHK&dealType=Rent&budgetMax=30000&furnishing=Fully+Furnished'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.configuration).toBe('2BHK');
      expect(l.dealType).toBe('Rent');
      expect(l.furnishing).toBe('Fully Furnished');
      expect(l.budgetMin).toBeLessThanOrEqual(30000);
    });
  });

  it('3BHK+ Villa for Sale above ₹80L', async () => {
    const res = await get(
      '/api/search?subType=Villa&dealType=Sale&budgetMin=8000000&bedroomsMin=3'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.subType).toBe('Villa');
      expect(l.dealType).toBe('Sale');
      expect(l.bedrooms).toBeGreaterThanOrEqual(3);
      expect(l.budgetMax).toBeGreaterThanOrEqual(8000000);
    });
  });

  it('Commercial Office Space for Rent in Hyderabad', async () => {
    const res = await get(
      '/api/search?propertyType=Commercial&dealType=Rent&location=Hyderabad'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.propertyType).toBe('Commercial');
      expect(l.dealType).toBe('Rent');
      expect(l.location.toLowerCase()).toContain('hyderabad');
    });
  });

  it('Affordable 2BHK Sale between ₹30-45L (budget overlap)', async () => {
    const res = await get(
      '/api/search?configuration=2BHK&dealType=Sale&budgetMin=3000000&budgetMax=4500000'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.configuration).toBe('2BHK');
      // budgetMin of listing <= 4500000 AND budgetMax of listing >= 3000000
      expect(l.budgetMin).toBeLessThanOrEqual(4500000);
      expect(l.budgetMax).toBeGreaterThanOrEqual(3000000);
    });
  });

  it('Large apartments (1500+ sqft) with 3+ bedrooms for Sale', async () => {
    const res = await get(
      '/api/search?dealType=Sale&sizeMin=1500&bedroomsMin=3'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.dealType).toBe('Sale');
      expect(l.size).toBeGreaterThanOrEqual(1500);
      expect(l.bedrooms).toBeGreaterThanOrEqual(3);
    });
  });

  it('Text search "Koramangala" + dealType=PG returns PG in Koramangala', async () => {
    const res = await get('/api/search?q=Koramangala&dealType=PG');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.dealType).toBe('PG');
      expect(l.location.toLowerCase()).toContain('koramangala');
    });
  });

  it('IT professional query: 2BHK Rent near Hinjewadi Pune', async () => {
    const res = await get(
      '/api/search?q=Hinjewadi&configuration=2BHK&dealType=Rent'
    );
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    res.body.data.forEach((l) => {
      expect(l.configuration).toBe('2BHK');
      expect(l.dealType).toBe('Rent');
    });
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 11 — Pagination
// ─────────────────────────────────────────────────────────────────────────────
describe('Pagination', () => {
  it('returns correct pagination metadata', async () => {
    const res = await get('/api/search?limit=5&page=1');
    expect(res.status).toBe(200);
    expect(res.body.pagination).toMatchObject({
      page: 1,
      limit: 5,
    });
    expect(res.body.data.length).toBeLessThanOrEqual(5);
    expect(res.body.pagination.total).toBeGreaterThan(0);
  });

  it('page 2 returns different results than page 1', async () => {
    const p1 = await get('/api/search?limit=3&page=1');
    const p2 = await get('/api/search?limit=3&page=2');
    expect(p1.status).toBe(200);
    expect(p2.status).toBe(200);
    // Pages must not be identical sets (some difference expected)
    const ids1 = p1.body.data.map((l) => l._id);
    const ids2 = p2.body.data.map((l) => l._id);
    // At least one result on page 2 should not be on page 1
    const uniqueToP2 = ids2.filter((id) => !ids1.includes(id));
    expect(uniqueToP2.length).toBeGreaterThan(0);
  });

  it('returns empty data for out-of-range page', async () => {
    const res = await get('/api/search?page=9999');
    expect(res.status).toBe(200);
    expect(res.body.data.length).toBe(0);
  });
});

// ─────────────────────────────────────────────────────────────────────────────
// SUITE 12 — GET /api/search/filters (dynamic filter options)
// ─────────────────────────────────────────────────────────────────────────────
describe('GET /api/search/filters', () => {
  it('returns all expected filter option keys', async () => {
    const res = await get('/api/search/filters');
    expect(res.status).toBe(200);
    const d = res.body.data;
    expect(d).toHaveProperty('propertyTypes');
    expect(d).toHaveProperty('subTypes');
    expect(d).toHaveProperty('dealTypes');
    expect(d).toHaveProperty('configurations');
    expect(d).toHaveProperty('furnishings');
    expect(d).toHaveProperty('budget');
    expect(d).toHaveProperty('size');
  });

  it('propertyTypes includes Residential and Commercial', async () => {
    const res = await get('/api/search/filters');
    expect(res.body.data.propertyTypes).toContain('Residential');
    expect(res.body.data.propertyTypes).toContain('Commercial');
  });

  it('dealTypes includes Sale, Rent, PG', async () => {
    const res = await get('/api/search/filters');
    expect(res.body.data.dealTypes).toContain('Sale');
    expect(res.body.data.dealTypes).toContain('Rent');
    expect(res.body.data.dealTypes).toContain('PG');
  });

  it('configurations includes 2BHK and 3BHK', async () => {
    const res = await get('/api/search/filters');
    expect(res.body.data.configurations).toContain('2BHK');
    expect(res.body.data.configurations).toContain('3BHK');
  });

  it('budget min/max are valid numbers', async () => {
    const res = await get('/api/search/filters');
    const { min, max } = res.body.data.budget;
    expect(typeof min).toBe('number');
    expect(typeof max).toBe('number');
    expect(max).toBeGreaterThan(min);
  });

  it('size min/max are valid numbers', async () => {
    const res = await get('/api/search/filters');
    const { min, max } = res.body.data.size;
    expect(typeof min).toBe('number');
    expect(typeof max).toBe('number');
    expect(max).toBeGreaterThan(min);
  });

  it('returns 401 without token', async () => {
    const res = await request(app).get('/api/search/filters');
    expect(res.status).toBe(401);
  });
});
