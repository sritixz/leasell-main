const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const Match = require('../../src/models/Match');

let mongod;

beforeAll(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri());
});

afterAll(async () => {
  await mongoose.disconnect();
  await mongod.stop();
});

describe('Match Model - Viewed Field', () => {
  it('should create a match with viewed defaulting to false', async () => {
    const matchData = {
      userId: new mongoose.Types.ObjectId(),
      sourceId: new mongoose.Types.ObjectId(),
      sourceModel: 'Listing',
      matchedId: new mongoose.Types.ObjectId(),
      matchedModel: 'Listing',
      matchPercent: '85%',
      barPercent: 85,
      matchText: 'Good match',
    };

    const match = await Match.create(matchData);

    expect(match.viewed).toBe(false);
    expect(match).toHaveProperty('viewed');
  });

  it('should allow setting viewed to true', async () => {
    const matchData = {
      userId: new mongoose.Types.ObjectId(),
      sourceId: new mongoose.Types.ObjectId(),
      sourceModel: 'Listing',
      matchedId: new mongoose.Types.ObjectId(),
      matchedModel: 'Listing',
      viewed: true,
    };

    const match = await Match.create(matchData);

    expect(match.viewed).toBe(true);
  });

  it('should allow updating viewed status', async () => {
    const matchData = {
      userId: new mongoose.Types.ObjectId(),
      sourceId: new mongoose.Types.ObjectId(),
      sourceModel: 'Listing',
      matchedId: new mongoose.Types.ObjectId(),
      matchedModel: 'Listing',
    };

    const match = await Match.create(matchData);
    expect(match.viewed).toBe(false);

    match.viewed = true;
    await match.save();

    const updated = await Match.findById(match._id);
    expect(updated.viewed).toBe(true);
  });

  it('should have an index on the viewed field', async () => {
    const indexes = await Match.collection.getIndexes();
    const viewedIndexExists = Object.keys(indexes).some(key => key.includes('viewed'));
    
    expect(viewedIndexExists).toBe(true);
  });

  it('should query matches by viewed status', async () => {
    const userId = new mongoose.Types.ObjectId();

    // Create viewed and unviewed matches
    await Match.create({
      userId,
      sourceId: new mongoose.Types.ObjectId(),
      sourceModel: 'Listing',
      matchedId: new mongoose.Types.ObjectId(),
      matchedModel: 'Listing',
      viewed: false,
    });

    await Match.create({
      userId,
      sourceId: new mongoose.Types.ObjectId(),
      sourceModel: 'Listing',
      matchedId: new mongoose.Types.ObjectId(),
      matchedModel: 'Listing',
      viewed: true,
    });

    const unviewedMatches = await Match.find({ userId, viewed: false });
    const viewedMatches = await Match.find({ userId, viewed: true });

    expect(unviewedMatches.length).toBe(1);
    expect(viewedMatches.length).toBe(1);
  });
});
