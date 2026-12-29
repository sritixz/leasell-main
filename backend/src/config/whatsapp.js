/**
 * WhatsApp Business API Configuration
 * Supports both Meta Cloud API ('meta') and AiSensy ('aisensy') via WHATSAPP_PROVIDER.
 */

const config = {
  provider: (process.env.WHATSAPP_PROVIDER || 'meta').toLowerCase(),
  apiUrl: 'https://graph.facebook.com/v18.0',
  phoneNumberId: process.env.WHATSAPP_PHONE_NUMBER_ID,
  accessToken: process.env.WHATSAPP_ACCESS_TOKEN,
  businessAccountId: process.env.WHATSAPP_BUSINESS_ACCOUNT_ID,
  aisensy: {
    apiUrl: 'https://backend.aisensy.com/campaign/t1/api/v2',
    apiKey: process.env.AISENSY_API_KEY,
    phoneId: process.env.AISENSY_PHONE_ID,
    campaignName: process.env.AISENSY_CAMPAIGN_NAME || 'leasell_lead_notification',
  },
};

// Validate required configuration for the active provider
function validateConfig() {
  const missing = [];
  if (config.provider === 'aisensy') {
    if (!config.aisensy.apiKey) missing.push('AISENSY_API_KEY');
    if (!config.aisensy.campaignName) missing.push('AISENSY_CAMPAIGN_NAME');
  } else {
    if (!config.phoneNumberId) missing.push('WHATSAPP_PHONE_NUMBER_ID');
    if (!config.accessToken) missing.push('WHATSAPP_ACCESS_TOKEN');
  }

  if (missing.length > 0) {
    console.warn(`⚠️  WhatsApp (${config.provider}) configuration incomplete. Missing: ${missing.join(', ')}`);
    return false;
  }

  return true;
}

module.exports = { config, validateConfig };
