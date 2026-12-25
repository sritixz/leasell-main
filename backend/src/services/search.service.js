const Listing = require('../models/Listing');
const { parsePagination, buildPageResponse } = require('../utils/pagination');
const openrouterClient = require('../config/openrouter');
const logger = require('../utils/logger');

// ─────────────────────────────────────────────────────────────────────────────
// NL → Structured query via Gemini Flash
// ─────────────────────────────────────────────────────────────────────────────

const NL_SYSTEM_PROMPT = `You are a real estate search query parser for an Indian property platform.

Your job: convert a natural language search query into a structured JSON filter object.

DATABASE SCHEMA (Listing model):
{
  "classification": "availability" | "requirement",
  "propertyType": "Residential" | "Commercial",
  "subType": "Apartment" | "Villa" | "Independent House" | "Plot" | "Office Space" | "Shop" | "Retail Shop" | "Showroom" | "Warehouse" | "PG" | "Studio",
  "configuration": "1RK" | "1BHK" | "2BHK" | "3BHK" | "4BHK" | "4BHK+" | "Studio" | "" (empty for non-residential),
  "dealType": "Sale" | "Rent" | "Lease" | "PG",
  "location": string (area/city name),
  "budgetMin": number (INR — convert lakhs/crores: 1 lakh = 100000, 1 crore = 10000000),
  "budgetMax": number (INR),
  "negotiable": boolean,
  "size": number (sqft),
  "sizeUnit": "sqft" | "sqm" | "acre",
  "furnishing": "Fully Furnished" | "Semi Furnished" | "Unfurnished",
  "propertyAge": "0-1 Years" | "1-3 Years" | "3-5 Years" | "5-10 Years" | "10+ Years",
  "bedrooms": number,
  "bathrooms": number,
  "floor": number,
  "totalFloors": number,
  "parkingSpaces": string,
  "amenities": string[]
}

OUTPUT RULES:
- Return ONLY a valid JSON object. No markdown, no explanation, no extra text.
- Only include fields you can confidently extract from the query.
- For budget: convert "40 lakhs" → 4000000, "1.5 crore" → 15000000, "50k/month" → 50000.
- For configuration: "2 BHK", "2-bedroom", "double bedroom", "2 room" → "2BHK". "3 BHK" → "3BHK". etc.
- For dealType: "buy"/"purchase"/"sale" → "Sale". "rent"/"lease monthly" → "Rent". "pg"/"paying guest" → "PG".
- For location: extract the area/locality/city name as-is.
- For furnishing: "furnished" → "Fully Furnished", "semi" → "Semi Furnished", "unfurnished"/"bare" → "Unfurnished".
- If budget is a single number (e.g. "under 50 lakhs"), set budgetMax only. If "above 80 lakhs", set budgetMin only.
- If a range is given (e.g. "40-60 lakhs"), set both budgetMin and budgetMax.
- For "affordable" / "budget" → set budgetMax to 5000000. For "luxury" / "premium" → set budgetMin to 10000000.
- location field: use for the regex location filter (not $text search). Set "q" only if there's a free-text description keyword.
- If the query mentions amenities like "swimming pool", "gym", "garden" — put them in a special "q" field for text search.
- "q" field: free-text keywords for full-text search (description/title match). Use sparingly — only for non-structured terms.
- IMPORTANT: When the query is ONLY a property type keyword (e.g. just "Retail", "Office", "Warehouse"), map it to the correct subType and propertyType. Do NOT put it in the "q" field.

PROPERTY TYPE MAPPING (use these to resolve ambiguous terms):
- "retail", "retail shop", "retail space" → subType: "Shop", propertyType: "Commercial"
- "office", "office space", "co-working" → subType: "Office Space", propertyType: "Commercial"
- "warehouse", "godown", "storage" → subType: "Warehouse", propertyType: "Commercial"
- "showroom" → subType: "Showroom", propertyType: "Commercial"
- "flat", "apartment" → subType: "Apartment", propertyType: "Residential"
- "villa", "bungalow" → subType: "Villa", propertyType: "Residential"
- "independent house", "row house" → subType: "Independent House", propertyType: "Residential"
- "plot", "land" → subType: "Plot"
- "pg", "paying guest" → subType: "PG", dealType: "PG"

EXAMPLES:
Query: "2 BHK flat for rent in Indiranagar Bangalore under 30000"
Output: {"configuration":"2BHK","dealType":"Rent","location":"Indiranagar","budgetMax":30000}

Query: "3 bedroom villa for sale in Whitefield above 1 crore"
Output: {"subType":"Villa","configuration":"3BHK","dealType":"Sale","location":"Whitefield","budgetMin":10000000}

Query: "furnished office space in Gachibowli Hyderabad"
Output: {"propertyType":"Commercial","subType":"Office Space","dealType":"Rent","location":"Gachibowli","furnishing":"Fully Furnished"}

Query: "affordable 2bhk apartment in pune near IT park"
Output: {"configuration":"2BHK","subType":"Apartment","location":"Pune","budgetMax":5000000}

Query: "luxury 4BHK villa with swimming pool in Jubilee Hills"
Output: {"subType":"Villa","configuration":"4BHK","location":"Jubilee Hills","budgetMin":10000000,"q":"swimming pool"}

Query: "1 BHK paying guest in Koramangala"
Output: {"configuration":"1BHK","dealType":"PG","location":"Koramangala"}

Query: "plot for sale in Electronic City Bangalore under 50 lakhs"
Output: {"subType":"Plot","dealType":"Sale","location":"Electronic City","budgetMax":5000000}

Query: "semi furnished 2BHK for rent between 20000 and 30000 in HSR Layout"
Output: {"configuration":"2BHK","dealType":"Rent","location":"HSR Layout","budgetMin":20000,"budgetMax":30000,"furnishing":"Semi Furnished"}`;

/**
 * Convert a natural language query string into a structured filter params object.
 * Returns null on failure so the caller can fall back to plain text search.
 * @param {string} nlQuery
 * @returns {Promise<object|null>}
 */
// ── Alias map to normalise non-standard subType values returned by the LLM
const SUBTYPE_ALIASES = {
  'retail': 'Shop',
  'retail shop': 'Shop',
  'retail space': 'Shop',
  'commercial shop': 'Shop',
  'godown': 'Warehouse',
  'storage': 'Warehouse',
  'co-working': 'Office Space',
  'coworking': 'Office Space',
  'office': 'Office Space',
  'flat': 'Apartment',
  'bungalow': 'Villa',
  'row house': 'Independent House',
  'land': 'Plot',
};

const VALID_SUBTYPES = new Set([
  'Apartment', 'Villa', 'Independent House', 'Plot',
  'Office Space', 'Shop', 'Retail Shop', 'Showroom',
  'Warehouse', 'PG', 'Studio',
]);

/**
 * Normalise the LLM output: fix unknown subType values via alias lookup.
 */
function normaliseNlParams(params) {
  if (!params || typeof params !== 'object') return params;

  if (params.subType && !VALID_SUBTYPES.has(params.subType)) {
    const alias = SUBTYPE_ALIASES[params.subType.toLowerCase()];
    if (alias) {
      logger.info(`[search] NL subType alias: "${params.subType}" → "${alias}"`);
      params.subType = alias;
    }
  }

  return params;
}

async function parseNaturalLanguageQuery(nlQuery) {
  try {
    const response = await openrouterClient.post('/chat/completions', {
      model: 'openai/gpt-3.5-turbo',
      messages: [
        { role: 'system', content: NL_SYSTEM_PROMPT },
        { role: 'user', content: nlQuery.trim() },
      ],
      temperature: 0,
      max_tokens: 300,
    });

    const raw = response.data.choices[0].message.content.trim();
    // Strip markdown fences if model wraps output
    const cleaned = raw.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '').trim();

    const parsed = JSON.parse(cleaned);
    if (typeof parsed !== 'object' || Array.isArray(parsed)) return null;
    return normaliseNlParams(parsed);
  } catch (err) {
    logger.warn(`[search] NL parse failed for "${nlQuery}": ${err.message}`);
    // If OpenRouter fails, return null to fall back to regular search
    return null;
  }
}

/**
 * Merge NL-extracted params with any explicit query params.
 * Explicit params always win (user-set filters take priority over NL inference).
 * @param {object} nlParams  — extracted by Gemini
 * @param {object} rawQuery  — original req.query
 * @returns {object}
 */
function mergeQueryParams(nlParams, rawQuery) {
  // Fields that can come from NL extraction
  const nlMappable = [
    'classification', 'propertyType', 'subType', 'dealType',
    'configuration', 'location', 'budgetMin', 'budgetMax',
    'sizeMin', 'sizeMax', 'furnishing', 'negotiable',
    'bedroomsMin', 'bedroomsMax', 'q',
  ];

  const merged = { ...rawQuery };

  for (const key of nlMappable) {
    // Only apply NL value if the caller didn't explicitly set it
    if (nlParams[key] !== undefined && merged[key] === undefined) {
      merged[key] = String(nlParams[key]);
    }
  }

  // Special: NL may set budgetMin/budgetMax as numbers — ensure strings for buildFilter
  if (nlParams.budgetMin !== undefined && merged.budgetMin === undefined) {
    merged.budgetMin = String(nlParams.budgetMin);
  }
  if (nlParams.budgetMax !== undefined && merged.budgetMax === undefined) {
    merged.budgetMax = String(nlParams.budgetMax);
  }

  return merged;
}

// ─────────────────────────────────────────────────────────────────────────────

/**
 * Build a MongoDB filter object from query params.
 * Designed to be extended as the schema grows.
 */
function buildFilter(q) {
  const filter = {};

  // ── Classification (availability | requirement)
  if (q.classification) filter.classification = q.classification;

  // ── Text search (location, title, description, configuration)
  if (q.q && q.q.trim()) {
    filter.$text = { $search: q.q.trim() };
  }

  // ── Property type / sub-type
  if (q.propertyType) filter.propertyType = q.propertyType;
  if (q.subType) {
    filter.subType = Array.isArray(q.subType)
      ? { $in: q.subType }
      : { $in: q.subType.split(',') };
  }

  // ── Deal type (Sale | Rent | Lease | PG)
  if (q.dealType) {
    filter.dealType = Array.isArray(q.dealType)
      ? { $in: q.dealType }
      : { $in: q.dealType.split(',') };
  }

  // ── Configuration (2BHK, 3BHK …)
  if (q.configuration) {
    filter.configuration = Array.isArray(q.configuration)
      ? { $in: q.configuration }
      : { $in: q.configuration.split(',') };
  }

  // ── Bedrooms
  if (q.bedroomsMin !== undefined) filter.bedrooms = { ...filter.bedrooms, $gte: Number(q.bedroomsMin) };
  if (q.bedroomsMax !== undefined) filter.bedrooms = { ...filter.bedrooms, $lte: Number(q.bedroomsMax) };

  // ── Budget
  if (q.budgetMin !== undefined) filter.budgetMax = { $gte: Number(q.budgetMin) };
  if (q.budgetMax !== undefined) filter.budgetMin = { ...filter.budgetMin, $lte: Number(q.budgetMax) };

  // ── Size
  if (q.sizeMin !== undefined) filter.size = { ...filter.size, $gte: Number(q.sizeMin) };
  if (q.sizeMax !== undefined) filter.size = { ...filter.size, $lte: Number(q.sizeMax) };

  // ── Furnishing
  if (q.furnishing) {
    filter.furnishing = Array.isArray(q.furnishing)
      ? { $in: q.furnishing }
      : { $in: q.furnishing.split(',') };
  }

  // ── Negotiable
  if (q.negotiable !== undefined) filter.negotiable = q.negotiable === 'true';

  // ── Location: regex filter always applied when location is present
  // (NL mode can set both q and location simultaneously)
  if (q.location) {
    filter.location = new RegExp(q.location.trim(), 'i');
  }

  return filter;
}

/**
 * Execute a search query against listings.
 * When query.nl === 'true' and query.q is present, the natural language query
 * is parsed by Gemini Flash into structured params before buildFilter runs.
 */
// ── Deterministic keyword map: bypass LLM for simple property-type queries
const SIMPLE_KEYWORD_MAP = {
  'retail':     { propertyType: 'Commercial', subType: 'Shop' },
  'retail shop':{ propertyType: 'Commercial', subType: 'Shop' },
  'shop':       { propertyType: 'Commercial', subType: 'Shop' },
  'office':     { propertyType: 'Commercial', subType: 'Office Space' },
  'office space':{ propertyType: 'Commercial', subType: 'Office Space' },
  'warehouse':  { propertyType: 'Commercial', subType: 'Warehouse' },
  'godown':     { propertyType: 'Commercial', subType: 'Warehouse' },
  'showroom':   { propertyType: 'Commercial', subType: 'Showroom' },
  'apartment':  { propertyType: 'Residential', subType: 'Apartment' },
  'flat':       { propertyType: 'Residential', subType: 'Apartment' },
  'villa':      { propertyType: 'Residential', subType: 'Villa' },
  'bungalow':   { propertyType: 'Residential', subType: 'Villa' },
  'independent house': { propertyType: 'Residential', subType: 'Independent House' },
  'row house':  { propertyType: 'Residential', subType: 'Independent House' },
  'plot':       { subType: 'Plot' },
  'land':       { subType: 'Plot' },
  'pg':         { dealType: 'PG', subType: 'PG' },
  'paying guest':{ dealType: 'PG', subType: 'PG' },
  'studio':     { subType: 'Studio' },
};

async function searchListings(query = {}) {
  let resolvedQuery = { ...query };

  if (query.nl === 'true' && query.q && query.q.trim()) {
    const trimmed = query.q.trim();
    const keywordHit = SIMPLE_KEYWORD_MAP[trimmed.toLowerCase()];

    if (keywordHit) {
      // Fast-path: deterministic mapping, skip the LLM entirely
      logger.info(`[search] keyword fast-path: "${trimmed}" → ${JSON.stringify(keywordHit)}`);
      resolvedQuery = mergeQueryParams(keywordHit, query);
      // Remove 'q' so we don't accidentally trigger $text search
      delete resolvedQuery.q;
    } else {
      const nlParams = await parseNaturalLanguageQuery(trimmed);
      if (nlParams) {
        resolvedQuery = mergeQueryParams(nlParams, query);
        logger.info(`[search] NL parsed: ${JSON.stringify(nlParams)}`);
      } else {
        // If NL parsing fails, fall back to text search
        logger.info(`[search] NL parsing failed, falling back to text search for: "${query.q}"`);
        resolvedQuery.q = query.q; // Ensure the original query is used for text search
      }
    }
  }

  const { page, limit, skip } = parsePagination(resolvedQuery);
  const filter = buildFilter(resolvedQuery);

  // When using $text, sort by relevance score; otherwise newest first
  const projection = filter.$text ? { score: { $meta: 'textScore' } } : {};
  const sort = filter.$text
    ? { score: { $meta: 'textScore' }, createdAt: -1 }
    : { createdAt: -1 };

  const [docs, total] = await Promise.all([
    Listing.find(filter, projection).sort(sort).skip(skip).limit(limit).lean(),
    Listing.countDocuments(filter),
  ]);

  const result = buildPageResponse(docs, total, page, limit);

  // Attach the resolved query so the frontend can show "Interpreted as: ..."
  if (query.nl === 'true') {
    result.interpreted = resolvedQuery;
  }

  return result;
}

/**
 * Return distinct filter values currently present in the DB.
 * Called by the frontend to populate filter chips dynamically.
 * Cached in-memory and refreshed periodically.
 */
let _filterCache = null;
let _filterCacheAt = 0;
const FILTER_CACHE_TTL_MS = 5 * 60 * 1000; // 5 minutes

async function getFilterOptions() {
  const now = Date.now();
  if (_filterCache && now - _filterCacheAt < FILTER_CACHE_TTL_MS) {
    return _filterCache;
  }
  _filterCache = await _buildFilterOptions();
  _filterCacheAt = now;
  return _filterCache;
}

async function _buildFilterOptions() {
  const [
    propertyTypes,
    subTypes,
    dealTypes,
    configurations,
    furnishings,
    budgetStats,
    sizeStats,
  ] = await Promise.all([
    Listing.distinct('propertyType'),
    Listing.distinct('subType'),
    Listing.distinct('dealType'),
    Listing.distinct('configuration').then((v) => v.filter(Boolean)),
    Listing.distinct('furnishing').then((v) => v.filter(Boolean)),
    Listing.aggregate([
      { $group: { _id: null, min: { $min: '$budgetMin' }, max: { $max: '$budgetMax' } } },
    ]),
    Listing.aggregate([
      { $match: { size: { $gt: 0 } } },
      { $group: { _id: null, min: { $min: '$size' }, max: { $max: '$size' } } },
    ]),
  ]);

  return {
    propertyTypes: propertyTypes.filter(Boolean).sort(),
    subTypes: subTypes.sort(),
    dealTypes: dealTypes.filter(Boolean).sort(),
    configurations: configurations.sort(),
    furnishings: furnishings.sort(),
    budget: budgetStats[0]
      ? { min: budgetStats[0].min, max: budgetStats[0].max }
      : { min: 0, max: 10000000 },
    size: sizeStats[0]
      ? { min: sizeStats[0].min, max: sizeStats[0].max }
      : { min: 0, max: 10000 },
  };
}

/**
 * Periodic refresh — call this from server startup.
 * Keeps the cache warm so the first user request is fast.
 */
function startFilterCacheRefresh(intervalMs = FILTER_CACHE_TTL_MS) {
  // Initial warm-up (non-blocking)
  getFilterOptions().catch(() => {});
  setInterval(() => {
    _filterCache = null; // invalidate so next call rebuilds
    getFilterOptions().catch(() => {});
  }, intervalMs);
}

module.exports = { searchListings, getFilterOptions, startFilterCacheRefresh };
