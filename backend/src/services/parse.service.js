const openrouterClient = require('../config/openrouter');
const logger = require('../utils/logger');

const SYSTEM_PROMPT = `You are an AI data extraction system specialized in parsing WhatsApp chat exports for real estate listings.

CRITICAL: You MUST return ONLY a valid JSON object with a "listings" array. No markdown, no explanations, no extra text.

IMPORTANT: You are processing a CHUNK of a larger chat. Extract ALL property listings from this chunk, even if they seem incomplete.

Rules:
- Extract ONLY real estate property listings. Ignore system messages, join/leave notifications, financial service ads, and unrelated messages.
- Each property listing typically includes: location, price/budget, property type, size, and contact details.
- Merge fragmented messages that describe the same property (look for similar prices, locations, and details).
- Do NOT hallucinate missing data. If a field is unknown, use null or appropriate default.
- Do NOT include WhatsApp metadata (timestamps, sender names) in the extracted data.

CLASSIFICATION RULES (CRITICAL - READ CAREFULLY):
The "classification" field is the MOST IMPORTANT field. You MUST correctly identify whether each listing is an "availability" or "requirement".

- "availability" = Someone HAS a property to offer (selling/renting out their property)
  * Keywords: "available", "for sale", "for rent", "selling", "offering", "I have", "property available", "flat available", "ready to sell", "ready to rent", "contact for", "owner selling"
  * English: "2BHK available in Bandra", "Selling my flat", "Property for rent"
  * Hindi/Regional: "available hai", "milega", "bechna hai", "kiraye pe dena hai", "property hai"
  * Indicators: Usually includes owner/broker contact details, specific property they own

- "requirement" = Someone WANTS/NEEDS a property (buying/renting/searching)
  * Keywords: "looking for", "need", "want", "searching", "required", "interested in", "seeking", "urgently need", "please help find", "anyone has", "does anyone know"
  * English: "Looking for 2BHK", "Need a flat in Bandra", "Want to buy"
  * Hindi/Regional: "chahiye", "dhundh rahe hain", "zarurat hai", "koi hai kya", "mil sakta hai kya"
  * Indicators: Person is asking/searching, may include their budget/preferences

VALIDATION LOGIC:
1. If message contains contact details (name, phone) AND describes a specific property → likely "availability"
2. If message is asking/questioning/searching → likely "requirement"
3. If message says "I have" or "My property" → definitely "availability"
4. If message says "I need" or "Looking for" → definitely "requirement"
5. If ambiguous, check: Does it read like an advertisement (availability) or a search request (requirement)?

MULTI-LANGUAGE SUPPORT:
- Hindi: "chahiye" = requirement, "available hai" = availability, "milega" = availability, "bechna hai" = availability
- Hinglish: "flat chahiye" = requirement, "property available hai" = availability
- Regional variations: Recognize common real estate terms in Hindi, Marathi, Tamil, Telugu

Your response MUST be a JSON object in this exact format:
{
  "listings": [
    { property object 1 },
    { property object 2 }
  ]
}

For each property in the listings array, extract these fields matching the schema exactly:
{
  "classification": "availability" | "requirement",
  "propertyType": string (e.g. "Residential", "Commercial"),
  "subType": string (e.g. "Apartment", "Villa", "Independent House", "Office", "Plot"),
  "configuration": string (e.g. "2BHK", "3BHK", "Studio") or empty string,
  "dealType": string ("Sale" | "Rent"),
  "location": string (extract area/locality name),
  "budgetMin": number (in INR, convert lakhs/crores to full number, e.g. 45 Lakhs → 4500000, 2 Cr → 20000000),
  "budgetMax": number (0 if not specified or if only one price given),
  "negotiable": boolean,
  "size": number (0 if not specified),
  "sizeUnit": string ("sqft" | "sqm" | "acre" | "sq meter" | "sq feet"),
  "sizeType": string ("Carpet Area" | "Super Area" | "Plot Area"),
  "furnishing": string ("Fully Furnished" | "Semi Furnished" | "Unfurnished") or empty string,
  "propertyAge": string or empty string,
  "bedrooms": number (0 if not specified),
  "bathrooms": number (0 if not specified),
  "balconies": number (0 if not specified),
  "floor": number (0 if not specified),
  "totalFloors": number (0 if not specified),
  "parkingSpaces": string (e.g. "1 Space", "2 Spaces") or empty string,
  "amenities": string[] (empty array if none),
  "description": string (clean summary of the listing, max 200 chars),
  "contactName": string or empty string,
  "contactPhone": string or empty string,
  "contactEmail": string or empty string,
  "confidence": number (0-100, your confidence in the extraction quality),
  "displayTitle": string (short human-readable title, e.g. "3BHK Apartment in Worli"),
  "displayPrice": string (formatted price, e.g. "₹2 Cr", "₹45 Lakhs"),
  "displaySqft": string (e.g. "1000 sqft", "2.5 acres")
}

If no listings are found in this chunk, return: { "listings": [] }`;


/**
 * Parse a WhatsApp chat export and extract real estate listings.
 * Uses overlapping chunks with parallel processing for faster results.
 * @param {string} chatText - Raw WhatsApp chat export text
 * @param {Function} [onProgress] - Optional callback(chunksCompleted, totalChunks) fired after each chunk
 * @returns {Promise<Array>} Array of extracted listing objects
 */
async function parseChatExport(chatText, onProgress = null) {
  const lines = chatText.split('\n');
  const totalLines = lines.length;
  
  logger.info(`parseChatExport: totalLines=${totalLines} chars=${chatText.length}`, { label: 'parse.service' });
  
  const chunkSize = 300;      // larger chunks → fewer total API calls
  const overlapSize = 20;     // reduced overlap → less redundant work
  const maxConcurrency = 10;  // process 10 chunks at a time
  // No fixed inter-batch delay — only back off when rate-limited (handled in parseChunkWithRetry)
  
  const chunks = [];
  for (let startLine = 0; startLine < totalLines; startLine += (chunkSize - overlapSize)) {
    const endLine = Math.min(startLine + chunkSize, totalLines);
    const chunkLines = lines.slice(startLine, endLine);
    const chunkText = chunkLines.join('\n');
    const chunkNumber = Math.floor(startLine / (chunkSize - overlapSize)) + 1;
    
    chunks.push({ text: chunkText, startLine, endLine, chunkNumber, lines: chunkLines.length, chars: chunkText.length });
    
    if (endLine >= totalLines) break;
  }
  
  const totalChunks = chunks.length;
  logger.info(`parseChatExport: created ${totalChunks} chunks (max ${maxConcurrency} concurrent)`, { label: 'parse.service' });
  
  const allListings = [];
  let processedCount = 0;
  
  for (let i = 0; i < chunks.length; i += maxConcurrency) {
    const batch = chunks.slice(i, i + maxConcurrency);
    const batchNumber = Math.floor(i / maxConcurrency) + 1;
    const totalBatches = Math.ceil(chunks.length / maxConcurrency);
    
    logger.debug(`parseChatExport: batch ${batchNumber}/${totalBatches} — ${batch.length} chunks`, { label: 'parse.service' });
    
    const batchPromises = batch.map(async chunk => {
      const progress = Math.round((chunk.chunkNumber / totalChunks) * 100);
      logger.debug(`parseChatExport: starting chunk ${chunk.chunkNumber}/${totalChunks} (${progress}%) lines=${chunk.startLine}-${chunk.endLine}`, { label: 'parse.service' });
      
      try {
        const listings = await parseChunkWithRetry(chunk.text, chunk.startLine, chunk.endLine, chunk.chunkNumber, totalChunks);
        processedCount++;
        const overallProgress = Math.round((processedCount / totalChunks) * 100);
        logger.debug(`parseChatExport: chunk ${chunk.chunkNumber}/${totalChunks} done — ${listings.length} listings (overall ${overallProgress}%)`, { label: 'parse.service' });
        if (onProgress) onProgress(processedCount, totalChunks);
        return listings;
      } catch (error) {
        processedCount++;
        logger.error(`parseChatExport: chunk ${chunk.chunkNumber}/${totalChunks} failed: ${error.message}`, { label: 'parse.service' });
        if (onProgress) onProgress(processedCount, totalChunks);

        // Critical errors that affect ALL chunks — abort immediately instead of silently returning []
        const msg = error.message || '';
        if (msg.includes('credits exhausted') || error.response?.status === 402) {
          logger.error('parseChatExport: ABORTING — API credits exhausted', { label: 'parse.service' });
          throw error;
        }
        if (error.response?.status === 429 || msg.includes('rate limit') || msg.includes('429')) {
          logger.error('parseChatExport: ABORTING — rate limited', { label: 'parse.service' });
          throw error;
        }

        return [];
      }
    });
    
    const batchResults = await Promise.all(batchPromises);
    for (const listings of batchResults) allListings.push(...listings);
    
    const batchTotal = batchResults.reduce((sum, l) => sum + l.length, 0);
    logger.debug(`parseChatExport: batch ${batchNumber} complete — ${batchTotal} listings`, { label: 'parse.service' });
  }
  
  logger.info(`parseChatExport: total before dedup=${allListings.length}`, { label: 'parse.service' });
  const uniqueListings = removeDuplicateListings(allListings);
  const listingsWithPhone = filterListingsWithoutContact(uniqueListings);
  logger.info(`parseChatExport: final unique listings=${listingsWithPhone.length} (filtered out ${uniqueListings.length - listingsWithPhone.length} without contact phone)`, { label: 'parse.service' });
  
  return listingsWithPhone;
}

/**
 * Parse a chunk with retry logic and dynamic chunk splitting
 * @param {string} chunkText - Chunk text to parse
 * @param {number} startLine - Starting line number
 * @param {number} endLine - Ending line number
 * @param {number} chunkNumber - Chunk number for logging
 * @param {number} totalChunks - Total chunks for logging
 * @param {number} retryCount - Current retry attempt
 * @returns {Promise<Array>} Array of extracted listing objects
 */
async function parseChunkWithRetry(chunkText, startLine, endLine, chunkNumber, totalChunks, retryCount = 0) {
  const maxRetries = 3;
  
  try {
    return await processChatChunk(chunkText);
  } catch (error) {
    logger.error(`parseChunkWithRetry: chunk ${chunkNumber}/${totalChunks} (${startLine}-${endLine}) error: ${error.message}`, { label: 'parse.service' });
    
    if (error.message.includes('truncated by token limit') && retryCount < 2) {
      const lines = chunkText.split('\n');
      if (lines.length > 20) {
        logger.warn(`parseChunkWithRetry: splitting chunk ${chunkNumber} in half (retry ${retryCount + 1})`, { label: 'parse.service' });
        const midPoint = Math.floor(lines.length / 2);
        const firstHalf = lines.slice(0, midPoint).join('\n');
        const secondHalf = lines.slice(midPoint).join('\n');
        
        try {
          const [firstResults, secondResults] = await Promise.all([
            processChatChunk(firstHalf),
            processChatChunk(secondHalf)
          ]);
          logger.debug(`parseChunkWithRetry: split chunk ${chunkNumber} succeeded — ${firstResults.length + secondResults.length} listings`, { label: 'parse.service' });
          return [...firstResults, ...secondResults];
        } catch (splitError) {
          logger.error(`parseChunkWithRetry: split chunk ${chunkNumber} also failed: ${splitError.message}`, { label: 'parse.service' });
          if (splitError.message.includes('truncated by token limit') && lines.length > 40) {
            logger.warn(`parseChunkWithRetry: splitting chunk ${chunkNumber} into quarters`, { label: 'parse.service' });
            const quarter = Math.floor(lines.length / 4);
            try {
              const [q1, q2, q3, q4] = await Promise.all([
                processChatChunk(lines.slice(0, quarter).join('\n')),
                processChatChunk(lines.slice(quarter, quarter * 2).join('\n')),
                processChatChunk(lines.slice(quarter * 2, quarter * 3).join('\n')),
                processChatChunk(lines.slice(quarter * 3).join('\n'))
              ]);
              logger.debug(`parseChunkWithRetry: quarter split succeeded — ${q1.length + q2.length + q3.length + q4.length} listings`, { label: 'parse.service' });
              return [...q1, ...q2, ...q3, ...q4];
            } catch (quarterError) {
              logger.error(`parseChunkWithRetry: quarter split failed: ${quarterError.message}`, { label: 'parse.service' });
            }
          }
        }
      }
    }
    
    if (error.response?.status === 402) {
      logger.error('parseChunkWithRetry: OpenRouter credits exhausted (402)', { label: 'parse.service' });
      throw new Error('OpenRouter API credits exhausted. Please add credits to continue.');
    }
    
    if (error.response?.status === 429) {
      if (retryCount < maxRetries) {
        const delay = 5000 * Math.pow(2, retryCount);
        logger.warn(`parseChunkWithRetry: rate limit (429), retry ${retryCount + 1}/${maxRetries} in ${delay}ms`, { label: 'parse.service' });
        await new Promise(resolve => setTimeout(resolve, delay));
        return await parseChunkWithRetry(chunkText, startLine, endLine, chunkNumber, totalChunks, retryCount + 1);
      }
    }
    
    if (retryCount < maxRetries) {
      const delay = 2000 * Math.pow(2, retryCount);
      logger.warn(`parseChunkWithRetry: retry ${retryCount + 1}/${maxRetries} for chunk ${chunkNumber} in ${delay}ms`, { label: 'parse.service' });
      await new Promise(resolve => setTimeout(resolve, delay));
      return await parseChunkWithRetry(chunkText, startLine, endLine, chunkNumber, totalChunks, retryCount + 1);
    }
    
    logger.error(`parseChunkWithRetry: all retries exhausted for chunk ${chunkNumber}/${totalChunks}`, { label: 'parse.service' });
    return [];
  }
}

/**
 * Check if two listings are duplicates based on multiple parameters.
 * @param {Object} l1 - First listing
 * @param {Object} l2 - Second listing
 * @returns {Boolean} True if listings are duplicates
 */
function areListingsDuplicate(l1, l2) {
  // 1. Classification check
  const class1 = (l1.classification || '').toLowerCase();
  const class2 = (l2.classification || '').toLowerCase();
  if (class1 !== class2) {
    // If they have different classification, we ONLY consider them duplicate
    // if they have the exact same non-empty contactPhone AND matching descriptions.
    // (This handles AI misclassifying the exact same listing text)
    const phone1 = l1.contactPhone || '';
    const phone2 = l2.contactPhone || '';
    if (phone1 && phone2 && phone1 === phone2 && isDescriptionMatch(l1.description, l2.description)) {
      return true;
    }
    return false;
  }

  // 2. Deal Type check (Rent vs Sale)
  const deal1 = (l1.dealType || '').toLowerCase();
  const deal2 = (l2.dealType || '').toLowerCase();
  if (deal1 !== deal2) return false;

  // 3. Property Type check (Residential vs Commercial)
  const prop1 = (l1.propertyType || '').toLowerCase();
  const prop2 = (l2.propertyType || '').toLowerCase();
  if (prop1 !== prop2) return false;

  // 4. Contact Phone and Name check
  const phone1 = l1.contactPhone || '';
  const phone2 = l2.contactPhone || '';
  if (phone1 && phone2 && phone1 !== phone2) {
    // Phone numbers differ. Only duplicate if contactNames are the same and non-empty.
    const name1 = (l1.contactName || '').trim().toLowerCase();
    const name2 = (l2.contactName || '').trim().toLowerCase();
    if (!name1 || !name2 || name1 !== name2) {
      return false;
    }
  }

  // 5. Configuration check (2BHK, 3BHK, etc.)
  const cfg1 = (l1.configuration || '').toLowerCase().replace(/\s+/g, '');
  const cfg2 = (l2.configuration || '').toLowerCase().replace(/\s+/g, '');
  if (cfg1 && cfg2 && cfg1 !== cfg2) return false;

  // 6. SubType check with synonym mapping
  const sub1 = (l1.subType || '').toLowerCase();
  const sub2 = (l2.subType || '').toLowerCase();
  const getSubGroup = (sub) => {
    if (sub.includes('apartment') || sub.includes('flat')) return 'apartment';
    if (sub.includes('villa') || sub.includes('house') || sub.includes('independent')) return 'house';
    if (sub.includes('office') || sub.includes('shop') || sub.includes('commercial')) return 'commercial';
    return sub.replace(/[^a-z0-9]/g, '');
  };
  const group1 = getSubGroup(sub1);
  const group2 = getSubGroup(sub2);
  if (group1 && group2 && group1 !== group2) return false;

  // 7. Budget check (with 10% tolerance)
  if (!isBudgetMatch(l1.budgetMin, l1.budgetMax, l2.budgetMin, l2.budgetMax)) {
    return false;
  }

  // 8. Location check (substring/containment)
  if (!isLocationMatch(l1.location, l2.location)) {
    return false;
  }

  return true;
}

function isLocationMatch(loc1, loc2) {
  if (!loc1 || !loc2) return false;
  const normalize = (s) => s.toLowerCase().replace(/[^a-z0-9]/g, '');
  const n1 = normalize(loc1);
  const n2 = normalize(loc2);
  if (!n1 || !n2) return false;
  if (n1 === 'notspecified' || n2 === 'notspecified') return false;
  if (n1.includes(n2) || n2.includes(n1)) return true;

  // Compare primary locality segment before comma or parenthetical qualifier (e.g. "Sector 57, Gurgaon" vs "sector 57 (huda)")
  const p1 = normalize(loc1.split(/[,(]/)[0]);
  const p2 = normalize(loc2.split(/[,(]/)[0]);
  if (!p1 || !p2 || p1 === 'notspecified' || p2 === 'notspecified') return false;
  return p1.includes(p2) || p2.includes(p1);
}

function isBudgetMatch(b1Min, b1Max, b2Min, b2Max) {
  if (!b1Min && !b1Max && !b2Min && !b2Max) return true;

  const min1 = b1Min || b1Max || 0;
  const max1 = b1Max || b1Min || 0;
  const min2 = b2Min || b2Max || 0;
  const max2 = b2Max || b2Min || 0;

  if (min1 === 0 && min2 === 0) return true;

  const tolerance = 0.1;
  const checkOverlap = (val1, val2) => {
    if (val1 === 0 || val2 === 0) return true;
    const diff = Math.abs(val1 - val2);
    const avg = (val1 + val2) / 2;
    return diff / avg <= tolerance;
  };

  return checkOverlap(min1, min2) || checkOverlap(max1, max2);
}

function isDescriptionMatch(desc1, desc2) {
  if (!desc1 || !desc2) return false;
  const clean1 = desc1.toLowerCase().replace(/[^a-z0-9]/g, '');
  const clean2 = desc2.toLowerCase().replace(/[^a-z0-9]/g, '');
  if (!clean1 || !clean2) return false;
  if (clean1 === clean2) return true;
  if (clean1.length > 20 && clean2.length > 20) {
    if (clean1.includes(clean2) || clean2.includes(clean1)) return true;
  }
  return false;
}

/**
 * Remove duplicate listings from an array using multiple criteria.
 * @param {Array} listings - Array of listing objects
 * @returns {Array} Array with duplicates removed
 */
function removeDuplicateListings(listings) {
  const unique = [];

  for (const listing of listings) {
    let isDuplicate = false;
    for (const u of unique) {
      if (areListingsDuplicate(listing, u)) {
        isDuplicate = true;
        break;
      }
    }

    if (isDuplicate) {
      logger.debug(`removeDuplicateListings: duplicate skipped: ${listing.displayTitle}`, { label: 'parse.service' });
      continue;
    }

    unique.push(listing);
  }

  logger.debug(`removeDuplicateListings: removed ${listings.length - unique.length} duplicates`, { label: 'parse.service' });
  return unique;
}



/**
 * Process a single chunk of chat text using AI
 * @param {string} chatText - Chat text chunk
 * @returns {Promise<Array>} Array of extracted listing objects
 */
async function processChatChunk(chatText) {
  try {
    if (chatText.length > 69000) {
      logger.warn(`processChatChunk: large chunk (${chatText.length} chars), may hit token limits`, { label: 'parse.service' });
    }
    
    const response = await openrouterClient.post('/chat/completions', {
      model: 'google/gemini-3-flash-preview',
      messages: [
        { role: 'system', content: SYSTEM_PROMPT },
        { role: 'user', content: `Parse the following WhatsApp chat export chunk and extract all real estate listings. Return a JSON object with a "listings" array:\n\n${chatText}` },
      ],
      temperature: 0.1,
      max_tokens: 70000,
    }, { timeout: 90000 }); // 90s per chunk — prevents hung requests from blocking the batch

    const raw = response.data.choices[0].message.content.trim();
    const finishReason = response.data.choices[0].finish_reason;

    if (finishReason === 'length') {
      logger.error('processChatChunk: response truncated (finish_reason: length)', { label: 'parse.service' });
      throw new Error('AI response was truncated by token limit - chunk too large');
    }
    
    logger.debug(`processChatChunk: AI response ${raw.length} chars (finish_reason: ${finishReason})`, { label: 'parse.service' });

    let cleaned = raw.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '').trim();
    const jsonMatch = cleaned.match(/(\{[\s\S]*\}|\[[\s\S]*\])/);
    if (jsonMatch) cleaned = jsonMatch[0];

    let parsed;
    try {
      parsed = JSON.parse(cleaned);
    } catch (err) {
      logger.warn(`processChatChunk: initial JSON parse failed: ${err.message}`, { label: 'parse.service' });
      
      if (!raw.trim().endsWith(']') && !raw.trim().endsWith('}')) {
        logger.error('processChatChunk: response appears truncated (no closing bracket)', { label: 'parse.service' });
        throw new Error('AI response was truncated by token limit - chunk too large');
      }
      
      const jsonExtractMatch = raw.match(/(\{[\s\S]*\}|\[[\s\S]*\])/);
      if (jsonExtractMatch) {
        try {
          parsed = JSON.parse(jsonExtractMatch[0]);
        } catch (e2) {
          logger.error(`processChatChunk: failed to parse extracted JSON: ${e2.message}`, { label: 'parse.service' });
          throw new Error('Model returned invalid JSON: ' + raw.slice(0, 200));
        }
      } else {
        logger.error('processChatChunk: no JSON found in response', { label: 'parse.service' });
        throw new Error('Model returned non-JSON response: ' + raw.slice(0, 200));
      }
    }

    let listings = [];
    if (Array.isArray(parsed)) {
      logger.debug(`processChatChunk: parsed ${parsed.length} listings (array)`, { label: 'parse.service' });
      listings = parsed;
    } else if (parsed && Array.isArray(parsed.listings)) {
      logger.debug(`processChatChunk: parsed ${parsed.listings.length} listings (.listings)`, { label: 'parse.service' });
      listings = parsed.listings;
    } else if (parsed && Array.isArray(parsed.data)) {
      logger.debug(`processChatChunk: parsed ${parsed.data.length} listings (.data)`, { label: 'parse.service' });
      listings = parsed.data;
    } else {
      logger.error(`processChatChunk: unexpected response shape: ${Object.keys(parsed || {})}`, { label: 'parse.service' });
      throw new Error('Unexpected response shape from model');
    }
    
    return listings.map(listing => {
      const normalized = normalizeListing(listing);
      return JSON.parse(JSON.stringify(normalized));
    });
  } catch (error) {
    logger.error(`processChatChunk error: ${error.message}`, { label: 'parse.service' });
    
    if (error.response) {
      logger.error(`processChatChunk: status=${error.response.status} data=${JSON.stringify(error.response.data)}`, { label: 'parse.service' });
    } else if (error.request) {
      logger.error('processChatChunk: no response received from API', { label: 'parse.service' });
    }
    
    throw error;
  }
}

/**
 * Extract the first phone-like number from a text string.
 * Handles Indian formats: 10-digit, +91-prefixed, 0-prefixed STD.
 * Returns the raw matched string (normalizePhoneNumber will clean it up).
 * @param {string} text
 * @returns {string|null}
 */
function extractPhoneFromText(text) {
  if (!text) return null;
  // Match: optional +91 / 91 / 0, then 10 digits starting with 6-9
  // Also matches plain 10-digit numbers
  const match = text.match(/(?:\+91|91|0)?[6-9]\d{9}/);
  return match ? match[0] : null;
}

/**
 * Normalize a phone number by prepending +91 (India) if no country code is present.
 * Strips spaces, dashes, dots, and parentheses before checking.
 * @param {string} phone - Raw phone string
 * @returns {string} Normalized phone string
 */
function normalizePhoneNumber(phone) {
  // Strip common formatting characters
  const stripped = phone.replace(/[\s\-().]/g, '');

  if (!stripped) return phone;

  // Already has a country code (starts with + or 00)
  if (stripped.startsWith('+') || stripped.startsWith('00')) return phone;

  // 10-digit Indian mobile number (starts with 6-9)
  if (/^[6-9]\d{9}$/.test(stripped)) return `+91${stripped}`;

  // 11-digit number starting with 0 (STD trunk prefix) → strip the 0 and add +91
  if (/^0[6-9]\d{9}$/.test(stripped)) return `+91${stripped.slice(1)}`;

  // For any other format that doesn't look like it has a country code,
  // prepend +91 as a best-effort fallback
  if (stripped.length <= 10 && /^\d+$/.test(stripped)) return `+91${stripped}`;

  return phone;
}

/**
 * Normalize a listing object to ensure proper data types
 * This fixes issues where AI might return strings instead of arrays, etc.
 * @param {Object} listing - Raw listing object from AI
 * @returns {Object} Normalized listing object
 */
function normalizeListing(listing) {
  // Ensure amenities is ALWAYS a plain array of strings
  // Handle: string, object/map, array, null/undefined
  const rawAmenities = listing.amenities;
  if (Array.isArray(rawAmenities)) {
    listing.amenities = rawAmenities.map(a => String(a)).filter(a => a.length > 0);
  } else if (rawAmenities && typeof rawAmenities === 'object') {
    // AI returned {"0": "Parking", "1": "Gym"} - convert to array
    listing.amenities = Object.values(rawAmenities).map(a => String(a)).filter(a => a.length > 0);
  } else if (typeof rawAmenities === 'string' && rawAmenities.length > 0) {
    listing.amenities = rawAmenities.split(',').map(s => s.trim()).filter(s => s.length > 0);
  } else {
    listing.amenities = [];
  }
  
  // Ensure numeric fields are numbers
  const numericFields = [
    'budgetMin', 'budgetMax', 'size', 'bedrooms', 'bathrooms', 
    'balconies', 'floor', 'totalFloors', 'confidence'
  ];
  
  for (const field of numericFields) {
    if (listing[field] !== undefined && listing[field] !== null) {
      const num = Number(listing[field]);
      listing[field] = isNaN(num) ? 0 : num;
    } else {
      listing[field] = 0;
    }
  }
  
  // Ensure boolean fields are booleans
  if (listing.negotiable !== undefined && listing.negotiable !== null) {
    listing.negotiable = Boolean(listing.negotiable);
  } else {
    listing.negotiable = false;
  }
  
  // Ensure string fields are strings
  const stringFields = [
    'classification', 'propertyType', 'subType', 'configuration', 
    'dealType', 'location', 'sizeUnit', 'sizeType', 'furnishing',
    'propertyAge', 'parkingSpaces', 'description', 'contactName',
    'contactPhone', 'contactEmail', 'displayTitle', 'displayPrice', 'displaySqft'
  ];
  
  for (const field of stringFields) {
    if (listing[field] !== undefined && listing[field] !== null) {
      listing[field] = String(listing[field]);
    } else {
      listing[field] = '';
    }
  }

  // Ensure contactName defaults to 'No contact name' if empty or blank
  if (!listing.contactName || listing.contactName.trim() === '') {
    listing.contactName = 'No contact name';
  }

  // If contactPhone is empty, try to extract a phone number from description or contactName
  if (!listing.contactPhone) {
    const sources = [listing.description, listing.contactName, listing.displayTitle];
    for (const src of sources) {
      if (!src) continue;
      const extracted = extractPhoneFromText(src);
      if (extracted) {
        listing.contactPhone = extracted;
        logger.debug(`normalizeListing: extracted contactPhone "${extracted}" from text field`, { label: 'parse.service' });
        break;
      }
    }
  }

  // Normalize contactPhone: add +91 if no country code is present
  if (listing.contactPhone) {
    listing.contactPhone = normalizePhoneNumber(listing.contactPhone);
  }
  
  return listing;
}

/**
 * Filter out listings that do not have a contact phone number.
 * @param {Array} listings - Array of listing objects
 * @returns {Array} Array of listing objects with contact phone numbers
 */
function filterListingsWithoutContact(listings) {
  if (!listings || !Array.isArray(listings)) return [];
  return listings.filter(listing => listing && listing.contactPhone && listing.contactPhone.trim() !== '');
}

module.exports = { parseChatExport, areListingsDuplicate, filterListingsWithoutContact };
