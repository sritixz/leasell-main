/**
 * WhatsApp Business API Configuration
 * Uses Meta's Cloud API for sending WhatsApp messages
 */

const config = {
  apiUrl: 'https://graph.facebook.com/v18.0',
  phoneNumberId: process.env.WHATSAPP_PHONE_NUMBER_ID,
  accessToken: process.env.WHATSAPP_ACCESS_TOKEN,
  businessAccountId: process.env.WHATSAPP_BUSINESS_ACCOUNT_ID,
};

// Validate required configuration
function validateConfig() {
  const missing = [];
  if (!config.phoneNumberId) missing.push('WHATSAPP_PHONE_NUMBER_ID');
  if (!config.accessToken) missing.push('WHATSAPP_ACCESS_TOKEN');
  
  if (missing.length > 0) {
    console.warn(`⚠️  WhatsApp configuration incomplete. Missing: ${missing.join(', ')}`);
    return false;
  }
  
  return true;
}

module.exports = { config, validateConfig };
