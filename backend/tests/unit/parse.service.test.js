const { areListingsDuplicate, filterListingsWithoutContact } = require('../../src/services/parse.service');

describe('areListingsDuplicate unit tests', () => {
  it('should detect identical listings as duplicates', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 45000,
      configuration: '2BHK',
      contactPhone: '+919876543210',
      description: 'Beautiful 2BHK flat in Koramangala'
    };
    const l2 = { ...l1 };
    expect(areListingsDuplicate(l1, l2)).toBe(true);
  });

  it('should distinguish different deal types', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 45000
    };
    const l2 = { ...l1, dealType: 'Sale' };
    expect(areListingsDuplicate(l1, l2)).toBe(false);
  });

  it('should distinguish different property types', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 45000
    };
    const l2 = { ...l1, propertyType: 'Commercial' };
    expect(areListingsDuplicate(l1, l2)).toBe(false);
  });

  it('should match location bidirectionally (containment)', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Sector 57, Gurgaon',
      budgetMin: 45000
    };
    const l2 = { ...l1, location: 'Sector 57' };
    const l3 = { ...l1, location: 'sector 57 (huda)' };
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l2, l1)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(true);
  });

  it('should match subType synonyms', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 45000
    };
    const l2 = { ...l1, subType: 'Flat' };
    const l3 = { ...l1, subType: 'Villa' }; // not synonym
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(false);
  });

  it('should handle configuration spacing differences and missing configurations', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 45000,
      configuration: '3 BHK'
    };
    const l2 = { ...l1, configuration: '3BHK' };
    const l3 = { ...l1, configuration: '' }; // missing is allowed to match
    const l4 = { ...l1, configuration: '2BHK' }; // different is NOT allowed
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(true);
    expect(areListingsDuplicate(l1, l4)).toBe(false);
  });

  it('should check budget matching within 10% tolerance', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 50000
    };
    const l2 = { ...l1, budgetMin: 53000 }; // 6% diff, should match
    const l3 = { ...l1, budgetMin: 60000 }; // 20% diff, should not match
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(false);
  });

  it('should match descriptions highly similar', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 50000,
      description: 'Fully furnished 2BHK flat in Sector 57 Gurgaon'
    };
    const l2 = {
      ...l1,
      description: 'fully furnished 2bhk flat in sector 57, gurgaon.'
    };
    expect(areListingsDuplicate(l1, l2)).toBe(true);
  });

  it('should check phone and name details when phone numbers differ', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 50000,
      contactPhone: '+919876543210',
      contactName: 'John Doe'
    };
    const l2 = {
      ...l1,
      contactPhone: '+919111111111',
      contactName: 'John Doe' // identical name, should match
    };
    const l3 = {
      ...l1,
      contactPhone: '+919111111111',
      contactName: 'Sarah Smith' // different name, should NOT match
    };
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(false);
  });

  it('should match different classifications only if contact phone and descriptions match exactly (AI misclassification check)', () => {
    const l1 = {
      classification: 'availability',
      propertyType: 'Residential',
      subType: 'Apartment',
      dealType: 'Rent',
      location: 'Koramangala',
      budgetMin: 50000,
      contactPhone: '+919876543210',
      description: 'Beautiful 2BHK in Koramangala'
    };
    const l2 = {
      ...l1,
      classification: 'requirement',
      description: 'Beautiful 2BHK in Koramangala' // same desc/phone, should match
    };
    const l3 = {
      ...l1,
      classification: 'requirement',
      description: 'Different requirement' // diff desc, should NOT match
    };
    expect(areListingsDuplicate(l1, l2)).toBe(true);
    expect(areListingsDuplicate(l1, l3)).toBe(false);
  });
});

describe('filterListingsWithoutContact unit tests', () => {
  it('should preserve listings with non-empty contactPhone', () => {
    const listings = [
      { contactPhone: '+919876543210', description: 'Listing 1' },
      { contactPhone: '9876543211', description: 'Listing 2' }
    ];
    const filtered = filterListingsWithoutContact(listings);
    expect(filtered).toHaveLength(2);
    expect(filtered[0]).toEqual(listings[0]);
    expect(filtered[1]).toEqual(listings[1]);
  });

  it('should filter out listings with empty, missing, or whitespace-only contactPhone', () => {
    const listings = [
      { contactPhone: '+919876543210', description: 'Has phone' },
      { contactPhone: '', description: 'Empty string' },
      { contactPhone: '   ', description: 'Whitespace string' },
      { description: 'Missing field' },
      { contactPhone: null, description: 'Null field' },
      { contactPhone: undefined, description: 'Undefined field' }
    ];
    const filtered = filterListingsWithoutContact(listings);
    expect(filtered).toHaveLength(1);
    expect(filtered[0].description).toBe('Has phone');
  });

  it('should handle empty array or falsy inputs', () => {
    expect(filterListingsWithoutContact([])).toEqual([]);
    expect(filterListingsWithoutContact(null)).toEqual([]);
    expect(filterListingsWithoutContact(undefined)).toEqual([]);
  });
});

