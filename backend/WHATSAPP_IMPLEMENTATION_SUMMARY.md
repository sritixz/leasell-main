# WhatsApp Lead Notification - Implementation Summary

## What Was Implemented

A complete WhatsApp notification system that automatically alerts brokers when a lead matches their availability listing.

## How It Works

1. **Lead Generation**: When a user creates a requirement listing, the system matches it against existing availability listings
2. **Match Detection**: If a match score is ≥65%, a match record is created for both users
3. **Broker Notification**: If the availability listing has a `contactPhone`, the broker receives a WhatsApp message
4. **Message Content**: The notification includes:
   - Match percentage
   - Broker's listing details (location, property type, price)
   - Lead's contact information (name, phone, email)
   - Call-to-action to open the Leasell app

## Files Created

### 1. `src/config/whatsapp.js`
Configuration file for WhatsApp Business API credentials.

**Key Features:**
- Loads credentials from environment variables
- Validates configuration on startup
- Provides warning if credentials are missing

### 2. `src/services/whatsapp.service.js`
Service layer for WhatsApp messaging functionality.

**Key Functions:**
- `sendTextMessage(to, message)` - Send plain text messages
- `sendTemplateMessage(to, templateName, languageCode, components)` - Send template messages
- `formatPhoneNumber(phone)` - Format phone numbers to E.164 format
- `formatLeadNotification(match, userDetails, listingDetails)` - Format notification messages

**Features:**
- Automatic phone number formatting (adds +91 for Indian numbers)
- Graceful error handling
- Detailed logging for debugging

### 3. `scripts/test-whatsapp.js`
Test script to verify WhatsApp integration.

**Run with:** `npm run test:whatsapp`

**Tests:**
- Configuration validation
- Phone number formatting
- Message formatting
- Optional: Send test message

## Files Modified

### 1. `src/services/matching.service.js`

**Added:**
- Import of `User` model and `whatsappService`
- `notifyBrokerOnWhatsApp()` function
- WhatsApp notification logic in `runRealtimeMatching()`

**Logic:**
- When a requirement matches an availability → notify the availability owner (broker)
- When an availability matches a requirement → notify the availability owner (broker)
- Only sends notifications if `contactPhone` exists in the listing
- Fetches lead user details from database
- Formats and sends WhatsApp message
- Logs success/failure without breaking the matching process

### 2. `.env`

**Added:**
```env
# WhatsApp Business API (Meta Cloud API)
WHATSAPP_PHONE_NUMBER_ID=your_phone_number_id_here
WHATSAPP_ACCESS_TOKEN=your_whatsapp_access_token_here
WHATSAPP_BUSINESS_ACCOUNT_ID=your_business_account_id_here
```

### 3. `package.json`

**Added:**
```json
"test:whatsapp": "node scripts/test-whatsapp.js"
```

## Environment Variables Required

You need to provide these values in your `.env` file:

| Variable | Description | Where to Get It |
|----------|-------------|-----------------|
| `WHATSAPP_PHONE_NUMBER_ID` | Your WhatsApp phone number ID | Meta Business Manager > WhatsApp > API Setup |
| `WHATSAPP_ACCESS_TOKEN` | Permanent access token | Meta Business Manager > System Users > Generate Token |
| `WHATSAPP_BUSINESS_ACCOUNT_ID` | Your business account ID (optional) | Meta Business Manager > WhatsApp > API Setup |

## Setup Steps

### 1. Get Meta WhatsApp API Credentials

Follow the detailed guide in `WHATSAPP_SETUP.md`

**Quick steps:**
1. Create Meta Business Account
2. Create/select an app in Meta for Developers
3. Add WhatsApp product
4. Get Phone Number ID and Access Token
5. Add and verify a phone number

### 2. Update Environment Variables

```bash
# Edit .env file
WHATSAPP_PHONE_NUMBER_ID=123456789012345
WHATSAPP_ACCESS_TOKEN=EAAxxxxxxxxxxxxxxxxxxxxx
WHATSAPP_BUSINESS_ACCOUNT_ID=123456789012345
```

### 3. Test the Integration

```bash
# Run test script
npm run test:whatsapp

# Optional: Uncomment test message code in the script to send a real message
```

### 4. Verify in Production

1. Create a test availability listing with a valid `contactPhone`
2. Create a requirement listing that matches it
3. Check server logs for notification status
4. Verify the broker receives the WhatsApp message

## Message Format

```
🎯 *New Lead on Leasell!*

You have a 85% match for your availability:
📍 Mumbai, Andheri West
🏠 3 BHK Apartment
💰 ₹45,000

*Lead Details:*
👤 Name: John Doe
📞 Phone: 9876543210
📧 Email: john@example.com

Open the Leasell app to view full details and connect with this lead!
```

## Important Notes

### Phone Number Requirements

- Brokers must have `contactPhone` in their availability listings
- Phone numbers are automatically formatted to E.164 format
- System adds +91 country code for Indian numbers

### Error Handling

- Notification failures don't break the matching process
- All errors are logged but not thrown
- System continues to work even if WhatsApp is not configured

### Rate Limits

- Meta WhatsApp API has rate limits (1,000 free conversations/month)
- Monitor usage in Meta Business Manager
- Consider upgrading for high volume

### Security

- Never commit `.env` file to version control
- Use permanent tokens for production
- Rotate tokens periodically
- Monitor API usage for suspicious activity

## Testing Checklist

- [ ] Environment variables are set correctly
- [ ] Test script runs without errors: `npm run test:whatsapp`
- [ ] Phone number formatting works correctly
- [ ] Message formatting looks good
- [ ] Test message sent successfully (optional)
- [ ] Server starts without WhatsApp errors
- [ ] Create test availability with `contactPhone`
- [ ] Create matching requirement
- [ ] Broker receives WhatsApp notification
- [ ] Check server logs for success message

## Troubleshooting

### "WhatsApp not configured" warning
- Check if all environment variables are set in `.env`
- Restart the server after updating `.env`

### "Invalid phone number" error
- Verify `contactPhone` format in listings
- Check if number is a valid mobile number
- Ensure number is registered on WhatsApp

### Messages not delivered
- Verify access token hasn't expired
- Check Meta Business Manager for API status
- Review server logs for detailed error messages
- Ensure phone number is verified in Meta

### Rate limit errors
- Monitor usage in Meta Business Manager
- Consider upgrading to paid tier
- Implement message queuing for high volume

## Next Steps

1. **Get WhatsApp API credentials** from Meta Business Manager
2. **Update `.env`** with your credentials
3. **Run test script** to verify setup: `npm run test:whatsapp`
4. **Test with real data** by creating matching listings
5. **Monitor logs** to ensure notifications are being sent
6. **Optional**: Create approved message templates for better deliverability

## Support Resources

- **Setup Guide**: `WHATSAPP_SETUP.md`
- **Meta WhatsApp Docs**: https://developers.facebook.com/docs/whatsapp
- **Meta Business Help**: https://www.facebook.com/business/help
- **Test Script**: `npm run test:whatsapp`
