const openrouterClient = require('../config/openrouter');
const { getPineconeIndex } = require('../config/pinecone');
const logger = require('../utils/logger');

/**
 * Build a plain-text representation of a listing/lead for embedding.
 */
function buildEmbeddingText(doc) {
  return [
    doc.classification,
    doc.propertyType,
    doc.subType,
    doc.configuration,
    doc.dealType,
    doc.location,
    `budget ${doc.budgetMin}-${doc.budgetMax}`,
    `${doc.size} ${doc.sizeUnit}`,
    doc.furnishing,
    doc.propertyAge,
    `${doc.bedrooms}BHK`,
    doc.amenities?.join(', '),
    doc.description,
  ]
    .filter(Boolean)
    .join(', ');
}

/**
 * Generate an embedding vector via OpenRouter.
 * @returns {number[]}
 */
async function generateEmbedding(text) {
  const response = await openrouterClient.post('/embeddings', {
    model: process.env.OPENROUTER_EMBEDDING_MODEL || 'openai/text-embedding-3-small',
    input: text,
  });
  return response.data.data[0].embedding;
}

/**
 * Upsert a vector into Pinecone.
 */
async function upsertToPinecone(id, vector, metadata = {}) {
  const index = await getPineconeIndex();
  await index.upsert([{ id: String(id), values: vector, metadata }]);
}

/**
 * Query Pinecone for nearest neighbours.
 * @returns {Array} matches array from Pinecone
 */
async function queryPinecone(vector, topK = 10) {
  const index = await getPineconeIndex();
  const result = await index.query({ vector, topK, includeMetadata: true });
  return result.matches || [];
}

/**
 * Delete a vector from Pinecone.
 */
async function deleteFromPinecone(id) {
  try {
    const index = await getPineconeIndex();
    await index.deleteOne(String(id));
  } catch (err) {
    logger.warn(`[embedding] Failed to delete Pinecone vector ${id}: ${err.message}`);
  }
}

module.exports = { buildEmbeddingText, generateEmbedding, upsertToPinecone, queryPinecone, deleteFromPinecone };
