# WhatsApp Business API Setup Guide

This guide explains how to set up WhatsApp notifications for broker lead alerts in the Leasell application.

## Overview

When a lead is generated (a requirement matches an availability listing), the broker who owns the availability listing will receive a WhatsApp notification with the lead's details.

## Features Implemented

✅ Automatic WhatsApp notifications when leads are generated
✅ Sends broker's listing details and matched user information
✅ Includes match percentage and contact details
✅ Graceful fallback if WhatsApp is not configured
✅ Phone number formatting for Indian numbers (+91)

## Required Environment Variables

Add these to your `.env` file:

```env
# WhatsApp Business API (Meta Cloud API)
WHATSAPP_PHONE_NUMBER_ID=your_phone_number_id_here
WHATSAPP_ACCESS_TOKEN=your_whatsapp_access_token_here
WHATSAPP_BUSINESS_ACCOUNT_ID=your_business_account_id_here
```

## How to Get WhatsApp API Credentials

### Step 1: Create a Meta Business Account

1. Go to [Meta Business Suite](https://business.facebook.com/)
2. Create a business account if you don't have one
3. Verify your business

### Step 2: Set Up WhatsApp Business API

1. Go to [Meta for Developers](https://developers.facebook.com/)
2. Create a new app or select an existing one
3. Add the **WhatsApp** product to your app
4. Follow the setup wizard

### Step 3: Get Your Credentials

#### WHATSAPP_PHONE_NUMBER_ID
1. In your app dashboard, go to **WhatsApp > API Setup**
2. You'll see a **Phone number ID** - copy this value
3. Example: `123456789012345`

#### WHATSAPP_ACCESS_TOKEN
1. In the same **API Setup** page, you'll see a **Temporary access token**
2. For production, generate a **Permanent access token**:
   - Go to **System Users** in Business Settings
   - Create a system user
   - Generate a token with `whatsapp_business_messaging` permission
3. Copy the token (starts with `EAA...`)

#### WHATSAPP_BUSINESS_ACCOUNT_ID
1. In your app dashboard, go to **WhatsApp > API Setup**
2. Look for **WhatsApp Business Account ID**
3. Copy this value
4. Example: `123456789012345`

### Step 4: Add a Phone Number

1. In **WhatsApp > API Setup**, add a phone number
2. Verify the phone number
3. This will be the sender number for all notifications

### Step 5: Configure Webhook (Optional)

If you want to receive message status updates:

1. Go to **WhatsApp > Configuration**
2. Set up a webhook URL
3. Subscribe to message events

## Testing the Integration

### Test Phone Number Formatting

The system automatically formats phone numbers:
- `9876543210` → `919876543210`
- `+91 98765 43210` → `919876543210`
- `0 98765 43210` → `919876543210`

### Test Message Sending

You can test by creating a new requirement listing that matches an existing availability listing with a `contactPhone` field.

### Sample Notification Message

```
🎯 *New Lead on Leasell!*

You have a 85% match for your availability:
📍 Mumbai, Andheri West
🏠 3 BHK Apartment
💰 ₹45000

*Lead Details:*
👤 Name: John Doe
📞 Phone: 9876543210
📧 Email: john@example.com

Open the Leasell app to view full details and connect with this lead!
```

## Important Notes

### Phone Number Requirements

- Brokers must have a `contactPhone` field in their availability listings
- Phone numbers should be valid Indian mobile numbers
- The system adds +91 country code automatically if missing

### Message Delivery

- Messages are sent asynchronously
- Notification failures won't break the matching process
- Check server logs for delivery status

### Rate Limits

Meta WhatsApp API has rate limits:
- **Free tier**: 1,000 conversations/month
- **Paid tier**: Higher limits based on your plan
- Monitor usage in Meta Business Manager

### Message Templates (Optional)

For better deliverability, you can create approved message templates:
1. Go to **WhatsApp > Message Templates**
2. Create a template for lead notifications
3. Wait for approval (usually 24-48 hours)
4. Update the code to use `sendTemplateMessage()` instead of `sendTextMessage()`

## Code Structure

### Files Created/Modified

1. **`src/config/whatsapp.js`** - WhatsApp API configuration
2. **`src/services/whatsapp.service.js`** - WhatsApp messaging service
3. **`src/services/matching.service.js`** - Updated to send notifications
4. **`.env`** - Added WhatsApp credentials

### Key Functions

- `sendTextMessage(to, message)` - Send plain text WhatsApp message
- `sendTemplateMessage(to, templateName, languageCode, components)` - Send template message
- `formatLeadNotification(match, userDetails, listingDetails)` - Format notification message
- `notifyBrokerOnWhatsApp(match, brokerListing, leadListing, leadUserId)` - Send broker notification

## Troubleshooting

### Messages Not Sending

1. Check if all environment variables are set correctly
2. Verify the access token hasn't expired
3. Check server logs for error messages
4. Ensure the phone number is verified in Meta Business Manager

### Invalid Phone Number Errors

1. Verify the `contactPhone` format in listings
2. Check if the number is a valid mobile number
3. Ensure the number is registered on WhatsApp

### Rate Limit Errors

1. Monitor your usage in Meta Business Manager
2. Consider upgrading to a paid tier
3. Implement message queuing for high volume

## Security Best Practices

1. **Never commit** `.env` file to version control
2. Use **permanent tokens** for production (not temporary)
3. Rotate access tokens periodically
4. Monitor API usage for suspicious activity
5. Set up IP whitelisting in Meta Business Manager

## Support

For Meta WhatsApp API issues:
- [WhatsApp Business API Documentation](https://developers.facebook.com/docs/whatsapp)
- [Meta Business Help Center](https://www.facebook.com/business/help)

For Leasell implementation issues:
- Check server logs: `npm run dev` or `pm2 logs`
- Review the matching service logs for notification status
