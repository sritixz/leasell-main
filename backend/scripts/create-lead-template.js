/**
 * Creates a WhatsApp message template for Leasell lead notifications.
 * Templates can be sent to ANY number without prior conversation.
 * Run: node scripts/create-lead-template.js
 *
 * Template variables:
 *   {{1}} = match percentage  (e.g. "80%")
 *   {{2}} = listing location  (e.g. "Four Bunglows, Andheri West")
 *   {{3}} = configuration     (e.g. "2 BHK Apartment")
 *   {{4}} = price             (e.g. "₹1.65 Cr")
 *   {{5}} = lead name         (e.g. "Rahul Sharma")
 *   {{6}} = lead phone        (e.g. "9876543210")
 *   {{7}} = lead email        (e.g. "rahul@gmail.com")
 */
require('dotenv').config();
const axios = require('axios');

const ACCESS_TOKEN        = process.env.WHATSAPP_ACCESS_TOKEN;
const BUSINESS_ACCOUNT_ID = process.env.WHATSAPP_BUSINESS_ACCOUNT_ID;

async function main() {
  console.log('\n📝 Creating Leasell lead notification template...\n');

  const template = {
    name: 'leasell_lead_notification',
    language: 'en',
    category: 'UTILITY',
    components: [
      {
        type: 'HEADER',
        format: 'TEXT',
        text: 'New Lead on Leasell',
      },
      {
        type: 'BODY',
        text:
          'You have a *{{1}} match* for your listing:\n' +
          '📍 {{2}}\n' +
          '🏠 {{3}}\n' +
          '💰 {{4}}\n\n' +
          '*Lead Details:*\n' +
          '👤 Name: {{5}}\n' +
          '📞 Phone: {{6}}\n' +
          '📧 Email: {{7}}\n\n' +
          'Open the Leasell app to view full details and connect with this lead!',
        example: {
          body_text: [
            ['80%', 'Four Bunglows, Andheri West', '2 BHK Apartment', '₹1.65 Cr', 'Rahul Sharma', '9876543210', 'rahul@gmail.com'],
          ],
        },
      },
      {
        type: 'FOOTER',
        text: 'Leasell — Smart Property Matching',
      },
    ],
  };

  try {
    const res = await axios.post(
      `https://graph.facebook.com/v18.0/${BUSINESS_ACCOUNT_ID}/message_templates`,
      template,
      {
        headers: {
          Authorization: `Bearer ${ACCESS_TOKEN}`,
          'Content-Type': 'application/json',
        },
      }
    );

    console.log('✅ Template created successfully!');
    console.log('   Response:', JSON.stringify(res.data, null, 2));
    console.log('\n⏳ Status: Template is under review by Meta.');
    console.log('   Approval usually takes a few minutes to 24 hours.');
    console.log('   Check status: node scripts/fetch-templates.js');
    console.log('\n   Once APPROVED, the service will automatically use it.');
  } catch (err) {
    console.log('❌ Error:', JSON.stringify(err.response?.data, null, 2));

    if (err.response?.data?.error?.code === 100) {
      console.log('\n⚠️  Template may already exist with this name.');
      console.log('   Run: node scripts/fetch-templates.js to check status.');
    }
  }
}

main();
