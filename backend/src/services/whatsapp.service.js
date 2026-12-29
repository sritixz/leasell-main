/**
 * WhatsApp Business API Service
 * Handles sending WhatsApp notifications via Meta's Cloud API.
 *
 * Strategy:
 *   1. Always try the approved template first (works for ANY number, no prior conversation needed)
 *   2. Fall back to free-form text only if the template send fails
 *      (free-form only works within a 24-hour customer-service window)
 */

const axios = require('axios');
const { config, validateConfig } = require('../config/whatsapp');
const logger = require('../utils/logger');

// Name of the approved Leasell lead notification template
const LEAD_TEMPLATE_NAME = 'leasell_lead_notification';
const LEAD_TEMPLATE_LANG = 'en';

/**
 * Format phone number to E.164 format (required by WhatsApp API)
 * Removes spaces, dashes, and adds +91 country code if missing (India default)
 * @param {string} phone
 * @returns {string|null}
 */
function formatPhoneNumber(phone) {
  if (!phone) return null;

  // Remove all non-digit characters
  let cleaned = phone.replace(/\D/g, '');

  // Remove leading 0 (common in India)
  if (cleaned.startsWith('0')) cleaned = cleaned.substring(1);

  // Add +91 if it's a bare 10-digit Indian number
  if (!cleaned.startsWith('91') && cleaned.length === 10) {
    cleaned = '91' + cleaned;
  }

  return cleaned || null;
}

/**
 * Send a WhatsApp template message.
 * Templates can be sent to ANY number without a prior conversation.
 * @param {string} to - Recipient phone (any format)
 * @param {string} templateName
 * @param {string} languageCode
 * @param {Array}  components  - Template variable components
 * @returns {Promise<{success: boolean, data?: object, error?: string}>}
 */
async function sendTemplateMessage(to, templateName, languageCode = 'en', components = []) {
  if (!validateConfig()) {
    logger.warn('sendTemplateMessage: WhatsApp not configured', { label: 'whatsapp.service' });
    return { success: false, error: 'WhatsApp not configured' };
  }

  const formattedPhone = formatPhoneNumber(to);
  if (!formattedPhone) {
    logger.error(`sendTemplateMessage: invalid phone number: ${to}`, { label: 'whatsapp.service' });
    return { success: false, error: 'Invalid phone number' };
  }

  try {
    logger.debug(`sendTemplateMessage: to=${formattedPhone} template=${templateName}`, { label: 'whatsapp.service' });
    const payload = {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: formattedPhone,
      type: 'template',
      template: {
        name: templateName,
        language: { code: languageCode },
        ...(components.length > 0 && { components }),
      },
    };

    const response = await axios.post(
      `${config.apiUrl}/${config.phoneNumberId}/messages`,
      payload,
      { headers: { Authorization: `Bearer ${config.accessToken}`, 'Content-Type': 'application/json' } }
    );

    logger.info(`sendTemplateMessage: sent to ${formattedPhone}`, { label: 'whatsapp.service' });
    return { success: true, data: response.data };
  } catch (error) {
    const errMsg = error.response?.data?.error?.message || error.message;
    logger.error(`sendTemplateMessage: failed for ${formattedPhone}: ${errMsg}`, { label: 'whatsapp.service' });
    return { success: false, error: errMsg };
  }
}

/**
 * Send a plain text WhatsApp message.
 * Only works if the recipient has messaged the business number within the last 24 hours.
 * @param {string} to
 * @param {string} message
 * @returns {Promise<{success: boolean, data?: object, error?: string}>}
 */
async function sendTextMessage(to, message) {
  if (!validateConfig()) {
    logger.warn('sendTextMessage: WhatsApp not configured', { label: 'whatsapp.service' });
    return { success: false, error: 'WhatsApp not configured' };
  }

  const formattedPhone = formatPhoneNumber(to);
  if (!formattedPhone) {
    logger.error(`sendTextMessage: invalid phone number: ${to}`, { label: 'whatsapp.service' });
    return { success: false, error: 'Invalid phone number' };
  }

  try {
    logger.debug(`sendTextMessage: to=${formattedPhone}`, { label: 'whatsapp.service' });
    const payload = {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: formattedPhone,
      type: 'text',
      text: { preview_url: false, body: message },
    };

    const response = await axios.post(
      `${config.apiUrl}/${config.phoneNumberId}/messages`,
      payload,
      { headers: { Authorization: `Bearer ${config.accessToken}`, 'Content-Type': 'application/json' } }
    );

    logger.info(`sendTextMessage: sent to ${formattedPhone}`, { label: 'whatsapp.service' });
    return { success: true, data: response.data };
  } catch (error) {
    const errMsg = error.response?.data?.error?.message || error.message;
    logger.error(`sendTextMessage: failed for ${formattedPhone}: ${errMsg}`, { label: 'whatsapp.service' });
    return { success: false, error: errMsg };
  }
}

/**
 * Send a WhatsApp campaign message via AiSensy API v2.
 */
async function sendAiSensyCampaign(to, campaignName, templateParams = [], userName = 'Broker') {
  if (!validateConfig()) {
    logger.warn('sendAiSensyCampaign: AiSensy not configured', { label: 'whatsapp.service' });
    return { success: false, error: 'AiSensy not configured' };
  }

  const formattedPhone = formatPhoneNumber(to);
  if (!formattedPhone) {
    logger.error(`sendAiSensyCampaign: invalid phone number: ${to}`, { label: 'whatsapp.service' });
    return { success: false, error: 'Invalid phone number' };
  }

  try {
    logger.debug(`sendAiSensyCampaign: to=${formattedPhone} campaign=${campaignName}`, { label: 'whatsapp.service' });
    const payload = {
      apiKey: config.aisensy.apiKey,
      campaignName,
      destination: formattedPhone,
      userName,
      templateParams: templateParams.map((p) => String(p ?? '')),
    };

    const response = await axios.post(config.aisensy.apiUrl, payload, {
      headers: { 'Content-Type': 'application/json' },
    });

    logger.info(`sendAiSensyCampaign: sent to ${formattedPhone}`, { label: 'whatsapp.service' });
    return { success: true, data: response.data };
  } catch (error) {
    const errMsg = error.response?.data?.message || error.response?.data?.error || error.message;
    logger.error(`sendAiSensyCampaign: failed for ${formattedPhone}: ${errMsg}`, { label: 'whatsapp.service' });
    return { success: false, error: errMsg };
  }
}

/**
 * Send a lead notification to a broker.
 * Uses AiSensy when WHATSAPP_PROVIDER=aisensy; otherwise tries Meta template first and falls back to free-form text.
 *
 * @param {string} to              - Broker's phone number
 * @param {Object} match           - Match object  { barPercent }
 * @param {Object} listingDetails  - Broker's availability listing
 * @param {Object} userDetails     - Lead user  { fullName, phone, email }
 */
async function sendLeadNotification(to, match, listingDetails, userDetails) {
  const matchPercent = match.barPercent ? Math.round(match.barPercent * 100) : 0;
  logger.info(`sendLeadNotification: provider=${config.provider} to=${to} matchPercent=${matchPercent}%`, { label: 'whatsapp.service' });

  const bodyValues = [
    `${matchPercent}%`,
    listingDetails.location || 'N/A',
    `${listingDetails.configuration || ''} ${listingDetails.subType || ''}`.trim() || 'N/A',
    listingDetails.displayPrice || `₹${listingDetails.budgetMin}`,
    userDetails.fullName || 'Not provided',
    userDetails.phone || 'Not provided',
    userDetails.email || 'Not provided',
  ];

  if (config.provider === 'aisensy') {
    return sendAiSensyCampaign(
      to,
      config.aisensy.campaignName,
      bodyValues,
      listingDetails.contactName || 'Broker'
    );
  }

  const templateComponents = [
    {
      type: 'body',
      parameters: bodyValues.map((text) => ({ type: 'text', text })),
    },
  ];

  const templateResult = await sendTemplateMessage(to, LEAD_TEMPLATE_NAME, LEAD_TEMPLATE_LANG, templateComponents);

  if (templateResult.success) return templateResult;

  logger.warn(`sendLeadNotification: template failed, falling back to free-form for ${to}`, { label: 'whatsapp.service' });
  const message = formatLeadNotification(match, userDetails, listingDetails);
  return sendTextMessage(to, message);
}

/**
 * Format a plain-text lead notification message (used as fallback)
 */
function formatLeadNotification(match, userDetails, listingDetails) {
  const matchPercent = match.barPercent ? Math.round(match.barPercent * 100) : 0;

  return (
    `🎯 *New Lead on Leasell!*\n\n` +
    `You have a ${matchPercent}% match for your ${listingDetails.classification}:\n` +
    `📍 ${listingDetails.location}\n` +
    `🏠 ${listingDetails.configuration} ${listingDetails.subType}\n` +
    `💰 ${listingDetails.displayPrice || `₹${listingDetails.budgetMin}`}\n\n` +
    `*Lead Details:*\n` +
    `👤 Name: ${userDetails.fullName || 'Not provided'}\n` +
    `📞 Phone: ${userDetails.phone || 'Not provided'}\n` +
    `📧 Email: ${userDetails.email || 'Not provided'}\n\n` +
    `Open the Leasell app to view full details and connect with this lead!`
  );
}

module.exports = {
  sendTextMessage,
  sendTemplateMessage,
  sendAiSensyCampaign,
  sendLeadNotification,
  formatLeadNotification,
  formatPhoneNumber,
};
