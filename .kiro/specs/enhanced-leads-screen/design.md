# Design Document: Enhanced Leads Screen

## Overview

The Enhanced Leads Screen transforms the current basic lead display into a comprehensive lead management interface for real estate brokers. The design focuses on three key improvements:

1. **Prominent Counter-Party Information**: Display matched listing details and broker contact information in a visually distinct "Counter Party Box"
2. **Real-Time Communication**: Provide one-tap access to native device apps (Phone, WhatsApp, Email, SMS) using deep links
3. **Lead Prioritization**: Show viewed status indicators and unread counts to help brokers focus on new opportunities

The design maintains the existing two-tab structure (Availabilities/Requirements) and pull-to-refresh functionality while adding new UI components and state management for viewed status tracking.

## Architecture

### High-Level Component Structure

```
LeadsScreen (StatefulWidget with TabController)
├── AppBar
│   ├── Title & Subtitle
│   └── Unread Badge (conditional)
├── TabBar (Availabilities / Requirements)
├── Filter & Sort Row
└── TabBarView
    ├── Availabilities List (RefreshIndicator + ListView)
    │   └── LeadCard (multiple instances)
    └── Requirements List (RefreshIndicator + ListView)
        └── LeadCard (multiple instances)

LeadCard (Stateless Widget)
├── Tags Row (Classification, New, Confidence)
├── Source Listing Display
├── Deal Type & Price Meta Line
├── Counter Party Box
│   ├── Label (Match Type)
│   ├── Avatar (Initials)
│   ├── Contact Name
│   └── Property Details
└── RTC Actions Row
    ├── Call Button
    ├── WhatsApp Button
    ├── Email Button
    └── SMS Button

Avatar Widget (Reusable Component)
└── Circular Container with Initials
```

### State Management Architecture

The application uses **Riverpod** for state management. The design introduces new state providers:

1. **matchesProvider**: Manages the list of all matches (existing)
2. **unreadCountProvider**: Computes the count of unviewed leads
3. **sourceListingsProvider**: Caches source listing details by ID
4. **viewedStatusProvider**: Manages viewed status updates

### Data Flow

```
User Action (View Lead) 
    ↓
Update Match.viewed = true (Backend API)
    ↓
Update Local State (Riverpod Provider)
    ↓
Recalculate Unread Count
    ↓
Update UI (Badge, "New" Tag)
```

## Components and Interfaces

### 1. LeadsScreen (Enhanced)

**Purpose**: Main container screen managing tabs, data loading, and navigation

**Key Changes**:
- Add subtitle text: "Matched against your listings · Real-time contact"
- Add unread badge in AppBar (top-right)
- Fetch source listing details for each match
- Calculate and display unread count

**State Variables**:
```dart
List<MatchModel> _availabilities
List<MatchModel> _requirements
Map<String, ListingModel> _sourceListings  // NEW: Cache of source listings
int _unreadCount  // NEW: Total unread leads
bool _isLoading
String? _error
TabController _tabController
```

**Methods**:
```dart
Future<void> _loadData()  // Enhanced to fetch source listings
Future<void> _fetchSourceListings(List<MatchModel> matches)  // NEW
int _calculateUnreadCount()  // NEW
Future<void> _markAsViewed(String matchId)  // NEW
```

### 2. LeadCard (Redesigned Widget)

**Purpose**: Display individual lead with enhanced layout and RTC actions

**Props**:
```dart
final MatchModel match
final ListingModel? sourceListing  // NEW: Source listing details
final VoidCallback onViewed  // NEW: Callback when card is tapped
```

**Layout Structure**:
1. **Tags Row**: Classification tag, "New" tag (conditional), Confidence score tag
2. **Source Listing Display**: Configuration + Location (e.g., "2BHK · Ring Road, Ahmedabad")
3. **Deal Type & Price Meta Line**: Deal type + Price display
4. **Counter Party Box**: Shaded background with label, avatar, name, property details
5. **RTC Actions Row**: Four buttons (Call, WhatsApp, Email, SMS)

**Methods**:
```dart
Widget _buildTagsRow()
Widget _buildSourceListingDisplay()
Widget _buildMetaLine()
Widget _buildCounterPartyBox()
Widget _buildRTCActionsRow()
```

### 3. Avatar Widget (New Reusable Component)

**Purpose**: Display circular avatar with initials extracted from contact name

**Props**:
```dart
final String contactName
final double size  // Default: 40
final Color? backgroundColor  // Default: AppColors.primaryBlue
final Color? textColor  // Default: Colors.white
```

**Logic**:
```dart
String _extractInitials(String name) {
  // Split by whitespace
  // Take first character of first word
  // Take first character of second word (if exists)
  // Return uppercase initials (max 2 characters)
}
```

**Example**:
- "John Doe" → "JD"
- "Alice" → "A"
- "Bob Smith Jr" → "BS"

### 4. DeepLinkService (New Utility)

**Purpose**: Construct and launch deep links for native apps

**Methods**:
```dart
static Future<void> launchPhone(String phoneNumber)
static Future<void> launchWhatsApp(String phoneNumber)
static Future<void> launchEmail(String email)
static Future<void> launchSMS(String phoneNumber)
```

**Implementation**:
```dart
import 'package:url_launcher/url_launcher.dart';

class DeepLinkService {
  static Future<void> launchPhone(String phoneNumber) async {
    final uri = Uri.parse('tel:$phoneNumber');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  static Future<void> launchWhatsApp(String phoneNumber) async {
    // Remove any non-digit characters
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse('https://wa.me/$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static Future<void> launchEmail(String email) async {
    final uri = Uri.parse('mailto:$email');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  static Future<void> launchSMS(String phoneNumber) async {
    final uri = Uri.parse('sms:$phoneNumber');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}
```

### 5. MatchesApiService (Enhanced)

**Purpose**: API service for fetching and updating match data

**New Methods**:
```dart
static Future<void> markMatchAsViewed(String token, String matchId)
```

**API Endpoint**:
```
PATCH /api/matches/:matchId/viewed
Headers: { Authorization: Bearer <token> }
Body: { viewed: true }
```

## Data Models

### 1. MatchModel (Enhanced)

**New Fields**:
```dart
final bool viewed  // NEW: Viewed status flag
final String classification  // NEW: "availability" or "requirement" from matched listing
```

**Updated fromJson**:
```dart
factory MatchModel.fromJson(Map<String, dynamic> json) {
  return MatchModel(
    // ... existing fields ...
    viewed: json['viewed'] ?? false,  // NEW
    classification: json['snapshot']?['classification'] ?? 'availability',  // NEW
  );
}
```

### 2. ListingModel (Existing)

Used to display source listing details. No changes needed, but we'll fetch these using the `sourceId` from each match.

**Relevant Fields**:
```dart
final String id
final String classification
final String configuration
final String subType
final String location
final String dealType
```

### 3. Backend Match Model (Enhanced)

**New Field in MongoDB Schema**:
```javascript
{
  // ... existing fields ...
  viewed: { type: Boolean, default: false, index: true }  // NEW
}
```

**Migration**: Add `viewed: false` to all existing Match documents.

## UI Component Specifications

### 1. Enhanced Header

**Layout**:
```
┌─────────────────────────────────────────┐
│ My Leads                        [Badge] │
│ Matched against your listings ·         │
│ Real-time contact                       │
└─────────────────────────────────────────┘
```

**Unread Badge**:
- Position: Top-right of AppBar
- Icon: `Icons.notifications` with badge overlay
- Badge Color: Red (`AppColors.cons`)
- Badge Text: White, bold, size 10
- Show only when unreadCount > 0

### 2. Tags Row

**Layout**:
```
[Availability] • New  ★ 93%
```

**Tag Styling**:
- Classification Tag: Light gray background, dark text, rounded corners
- "New" Tag: Blue background (`AppColors.primaryBlue`), white text, bullet prefix
- Confidence Tag: Black background, white text, star icon prefix

**Implementation**:
```dart
Widget _buildTag({
  required String text,
  required Color backgroundColor,
  required Color textColor,
  String? prefix,
}) {
  return Container(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      prefix != null ? '$prefix $text' : text,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
    ),
  );
}
```

### 3. Source Listing Display

**Layout**:
```
Your Listing: 2BHK · Ring Road, Ahmedabad
```

**Styling**:
- Label: "Your Listing:" in gray (`AppColors.secondaryText`)
- Details: Bold, dark text (`AppColors.dark`)
- Font: Inter, size 14

### 4. Deal Type & Price Meta Line

**Layout**:
```
Rent · ₹25,000/month
```

**Styling**:
- Font: Inter, size 14, medium weight
- Color: Dark (`AppColors.dark`)
- Separator: " · " between deal type and price

### 5. Counter Party Box

**Layout**:
```
┌─────────────────────────────────────────┐
│ Counter Party — Availability Match      │
│                                         │
│  [JD]  John Doe                        │
│        3BHK Apartment · Satellite,      │
│        Ahmedabad                        │
└─────────────────────────────────────────┘
```

**Styling**:
- Background: Light blue (`Color(0xFFF0F7FF)`)
- Border Radius: 12px
- Padding: 16px
- Label: Gray text, size 12, uppercase
- Avatar: 40px diameter, primary blue background
- Name: Bold, size 15, dark text
- Property Details: Regular, size 13, secondary text

**Match Type Label Logic**:
```dart
String _getCounterPartyLabel(String classification) {
  return classification == 'requirement'
      ? 'Counter Party — Requirement Match'
      : 'Counter Party — Availability Match';
}
```

### 6. RTC Actions Row

**Layout**:
```
┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐
│ Call │ │ WA   │ │Email │ │ SMS  │
└──────┘ └──────┘ └──────┘ └──────┘
```

**Button Styling**:
- Width: Equal (Expanded widgets)
- Height: 44px
- Border: 1px solid gray
- Border Radius: 10px
- Background: White
- Icon + Text: Centered, dark color
- Spacing: 8px between buttons

**Disabled State**:
- Opacity: 0.5
- No tap action
- Show when contact field is empty

**Implementation**:
```dart
Widget _buildRTCButton({
  required IconData icon,
  required String label,
  required VoidCallback? onTap,
}) {
  final isEnabled = onTap != null;
  return Opacity(
    opacity: isEnabled ? 1.0 : 0.5,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
          color: Colors.white,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.dark),
            SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
```

## Deep Link Handling

### URL Schemes

1. **Phone Call**: `tel:<phone_number>`
2. **WhatsApp**: `https://wa.me/<phone_number>` (use https, not wa.me:// scheme)
3. **Email**: `mailto:<email_address>`
4. **SMS**: `sms:<phone_number>`

### Phone Number Formatting

For WhatsApp, remove all non-digit characters:
```dart
final cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
```

### Error Handling

If `canLaunchUrl` returns false:
- Show a SnackBar: "Cannot open [app name]. Please check if it's installed."
- Log error for debugging

### Platform Considerations

- **Android**: All schemes work natively
- **iOS**: Requires URL scheme declarations in Info.plist (already configured for url_launcher)
- **Web**: Not applicable (mobile-only feature)

## Viewed Status Tracking Mechanism

### When to Mark as Viewed

Mark a lead as viewed when the user **taps on the lead card** to view details. This happens in the `onTap` callback of the `GestureDetector` wrapping the `LeadCard`.

### Update Flow

1. User taps lead card
2. Call `_markAsViewed(matchId)` method
3. Send PATCH request to backend: `/api/matches/:matchId/viewed`
4. Update local state (Riverpod provider)
5. Navigate to detail screen
6. UI updates automatically (remove "New" tag, update unread count)

### Backend API

**Endpoint**: `PATCH /api/matches/:matchId/viewed`

**Request**:
```json
{
  "viewed": true
}
```

**Response**:
```json
{
  "success": true,
  "match": { /* updated match object */ }
}
```

**Controller Logic** (backend):
```javascript
exports.markMatchAsViewed = async (req, res) => {
  try {
    const { matchId } = req.params;
    const userId = req.user.id;

    const match = await Match.findOneAndUpdate(
      { _id: matchId, userId },
      { viewed: true },
      { new: true }
    );

    if (!match) {
      return res.status(404).json({ error: 'Match not found' });
    }

    res.json({ success: true, match });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
};
```

### Persistence

- Viewed status is stored in the backend MongoDB database
- Persists across app sessions
- Synced on app launch when matches are fetched

## Error Handling

### 1. Source Listing Not Found

If `sourceId` cannot be resolved to a listing:
- Display fallback text: "Your Listing (Details unavailable)"
- Log warning for debugging
- Continue displaying the rest of the card

### 2. Deep Link Launch Failure

If native app cannot be opened:
- Show SnackBar with error message
- Provide alternative action (e.g., copy phone number to clipboard)

### 3. API Errors

If marking as viewed fails:
- Retry once automatically
- If still fails, log error but don't block UI
- User can still view the lead (viewed status will sync on next refresh)

### 4. Empty Contact Fields

If contact phone/email is empty:
- Disable corresponding RTC buttons
- Show with reduced opacity (0.5)
- No error message (expected state)

## Testing Strategy

### Unit Tests

1. **Avatar Initials Extraction**:
   - Test single name: "Alice" → "A"
   - Test two names: "John Doe" → "JD"
   - Test three names: "Bob Smith Jr" → "BS"
   - Test empty string: "" → ""
   - Test special characters: "O'Brien" → "O"

2. **Deep Link URL Construction**:
   - Test phone number formatting for WhatsApp
   - Test email with special characters
   - Test SMS with country code

3. **Unread Count Calculation**:
   - Test with all viewed: count = 0
   - Test with mixed viewed/unviewed
   - Test with all unviewed: count = total

4. **Counter Party Label Logic**:
   - Test "availability" → "Counter Party — Availability Match"
   - Test "requirement" → "Counter Party — Requirement Match"

### Integration Tests

1. **Lead Card Tap Flow**:
   - Tap card → API called → State updated → Navigation occurs
   - Verify "New" tag disappears after viewing
   - Verify unread count decrements

2. **RTC Actions**:
   - Tap Call button → Phone app opens
   - Tap WhatsApp button → WhatsApp opens
   - Tap Email button → Email app opens
   - Tap SMS button → SMS app opens

3. **Pull-to-Refresh**:
   - Pull down → API called → Data refreshed → UI updates
   - Verify unread count recalculated after refresh

4. **Tab Switching**:
   - Switch tabs → Correct data displayed
   - Verify unread count includes both tabs

### Widget Tests

1. **LeadCard Rendering**:
   - Verify all sections render correctly
   - Verify "New" tag shows when viewed = false
   - Verify "New" tag hidden when viewed = true
   - Verify disabled buttons when contact fields empty

2. **Avatar Widget**:
   - Verify initials display correctly
   - Verify circular shape
   - Verify colors applied correctly

3. **Unread Badge**:
   - Verify badge shows when count > 0
   - Verify badge hidden when count = 0
   - Verify correct count displayed

## Styling Consistency

### Typography

All text uses **Google Fonts Inter**:
- Titles: 16-18px, weight 600
- Body: 14px, weight 400-500
- Labels: 12px, weight 500
- Tags: 12px, weight 600

### Colors

From `AppColors` utility:
- Primary: `AppColors.primaryBlue` (#1F6DB2)
- Dark Text: `AppColors.dark` (#101828)
- Secondary Text: `AppColors.secondaryText` (#717182)
- Light Gray: `AppColors.lightGray` (#F3F3F5)
- Error/Badge: `AppColors.cons` (#B71C1C)

### Spacing

- Card padding: 16px
- Section spacing: 12px
- Element spacing: 8px
- Tag spacing: 6px

### Border Radius

- Cards: 16px
- Buttons: 10-12px
- Tags: 8px
- Avatar: 50% (circular)

### Borders

- Card border: 1px solid #E4E7EC
- Button border: 1px solid Colors.grey.shade300

## Performance Considerations

### 1. Source Listing Caching

Cache source listings in a Map to avoid redundant API calls:
```dart
Map<String, ListingModel> _sourceListingsCache = {};
```

### 2. Lazy Loading

Load source listings only for visible cards (first 10-20 items). Load more as user scrolls.

### 3. Debounced Viewed Status Updates

If user rapidly taps multiple cards, debounce API calls to avoid overwhelming the backend.

### 4. Optimistic UI Updates

Update local state immediately when marking as viewed, don't wait for API response. Revert if API call fails.

## Accessibility

### 1. Semantic Labels

Add semantic labels for screen readers:
- Unread badge: "X unread leads"
- RTC buttons: "Call [name]", "Send WhatsApp to [name]"
- Avatar: "[Name] avatar"

### 2. Touch Targets

Ensure all interactive elements meet minimum touch target size (44x44 dp):
- RTC buttons: 44px height
- Lead card: Full card is tappable

### 3. Color Contrast

Ensure text meets WCAG AA standards:
- Dark text on white: ✓ (21:1 ratio)
- White text on primary blue: ✓ (4.5:1 ratio)
- White text on black tags: ✓ (21:1 ratio)

## Migration Notes

### Backend Migration

Add `viewed` field to existing Match documents:
```javascript
db.matches.updateMany(
  { viewed: { $exists: false } },
  { $set: { viewed: false } }
);
```

### Frontend Migration

No data migration needed. The app will handle missing `viewed` field gracefully (defaults to `false`).

## Future Enhancements

1. **Bulk Actions**: Mark multiple leads as viewed
2. **Filtering**: Filter by viewed/unviewed status
3. **Sorting**: Sort by viewed status, confidence score, date
4. **Notes**: Add private notes to leads
5. **Reminders**: Set follow-up reminders for leads
6. **Analytics**: Track which communication channels are most used
