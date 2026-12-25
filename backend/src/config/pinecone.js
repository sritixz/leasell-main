const { Pinecone } = require('@pinecone-database/pinecone');

let pineconeIndex = null;

async function getPineconeIndex() {
  if (pineconeIndex) return pineconeIndex;
  const pc = new Pinecone({ apiKey: process.env.PINECONE_API_KEY });
  pineconeIndex = pc.index(process.env.PINECONE_INDEX_NAME);
  return pineconeIndex;
}

module.exports = { getPineconeIndex };
