# Requirements Document

## Introduction

This document specifies the requirements for enhancing the Leads Screen in the Leasell Flutter mobile application. The enhancement transforms the current basic lead display into a comprehensive lead management interface that prominently shows counter-party details, provides real-time communication capabilities through native device apps, and improves lead prioritization through visual indicators.

The enhanced Leads Screen will help real estate brokers quickly identify high-value leads, understand which of their own listings generated each match, and immediately contact counter-parties through their preferred communication channel without leaving the context of the lead card.

## Glossary

- **Lead**: A matched property listing from another broker that meets the criteria of the current user's listing
- **Counter_Party**: The broker who owns the matched property listing
- **Source_Listing**: The current user's own listing that generated a specific lead match
- **Matched_Listing**: The counter-party's listing that was matched against the source listing
- **Match_Model**: The data structure containing match information including sourceId, matchedId, and snapshot data
- **Classification**: The type of listing - either "availability" (property for sale/rent) or "requirement" (buyer/tenant need)
- **Confidence_Score**: A percentage value (0-100) indicating the quality of the match between two listings
- **Viewed_Status**: A boolean flag indicating whether the user has opened/viewed a specific lead
- **Unread_Count**: The total number of leads that have not been viewed by the user
- **RTC_Actions**: Real-Time Communication actions (Call, WhatsApp, Email, SMS) that open native device apps
- **Deep_Link**: A URL scheme that opens a native device application (tel:, wa.me, mailto:, sms:)
- **Leads_Screen**: The Flutter screen component that displays matched leads in two tabs
- **Tab_Controller**: Flutter component managing the Availabilities and Requirements tabs
- **Lead_Card**: The UI component displaying a single lead with all its details
- **Counter_Party_Box**: A visually distinct section within the lead card showing matched listing details
- **Avatar**: A circular UI element displaying the initials of the counter-party's name
- **Tag**: A small labeled badge showing status or metadata (e.g., "New", "93% Match", "Rent")
- **Native_App**: Device-installed applications like Phone, WhatsApp, Email, SMS

## Requirements

### Requirement 1: Enhanced Header Display

**User Story:** As a broker, I want to see a clear header with my total unread lead count, so that I can quickly assess how many new opportunities require my attention.

#### Acceptance Criteria

1. THE Leads_Screen SHALL display "My Leads" as the primary title text
2. THE Leads_Screen SHALL display "Matched against your listings · Real-time contact" as the subtitle text below the title
3. WHEN the Unread_Count is greater than zero, THE Leads_Screen SHALL display an unread badge in the top-right corner of the header
4. THE unread badge SHALL display the Unread_Count as a number overlay on an icon
5. THE unread badge SHALL be positioned in the top-right area of the app bar

### Requirement 2: Lead Card Tag System

**User Story:** As a broker, I want to see important metadata as tags at the top of each lead card, so that I can quickly assess lead quality and status without reading detailed information.

#### Acceptance Criteria

1. WHEN displaying a Lead_Card, THE Leads_Screen SHALL show a tags row at the top of the card
2. THE tags row SHALL include a listing type tag displaying the Classification value (e.g., "Availability" or "Requirement")
3. WHEN the Viewed_Status for a lead is false, THE tags row SHALL include a "New" tag with a bullet point prefix
4. THE tags row SHALL include a confidence score tag displaying the Confidence_Score with a star icon prefix (e.g., "★ 93%")
5. THE tags SHALL be displayed in a horizontal row with appropriate spacing between each tag

### Requirement 3: Source Listing Display

**User Story:** As a broker, I want to see which of my own listings generated each lead, so that I can understand the context of the match and manage my portfolio effectively.

#### Acceptance Criteria

1. WHEN displaying a Lead_Card, THE Leads_Screen SHALL show the Source_Listing details that generated the match
2. THE Source_Listing display SHALL include the configuration and location (e.g., "2BHK · Ring Road, Ahmedabad")
3. THE Source_Listing display SHALL be positioned prominently near the top of the Lead_Card
4. THE Source_Listing display SHALL use a format that clearly distinguishes it from the Matched_Listing details

### Requirement 4: Deal Type and Price Meta Line

**User Story:** As a broker, I want to see the deal type and price information in a clear meta line, so that I can quickly understand the financial aspects of each lead.

#### Acceptance Criteria

1. WHEN displaying a Lead_Card, THE Leads_Screen SHALL show a meta line containing deal type and price information
2. THE meta line SHALL display the dealType value from the Matched_Listing
3. THE meta line SHALL display the price or rent value using the priceDisplay format
4. THE meta line SHALL be positioned between the Source_Listing display and the Counter_Party_Box

### Requirement 5: Counter Party Box Display

**User Story:** As a broker, I want to see detailed information about the counter-party broker and their matched property in a visually distinct box, so that I can quickly identify who to contact and what property they have.

#### Acceptance Criteria

1. WHEN displaying a Lead_Card, THE Leads_Screen SHALL show a Counter_Party_Box with a shaded background color
2. THE Counter_Party_Box SHALL display a label indicating the match type: "Counter Party — Requirement Match" when the Matched_Listing classification is "requirement", or "Counter Party — Availability Match" when the classification is "availability"
3. THE Counter_Party_Box SHALL display an Avatar showing the initials generated from the contactName field
4. THE Counter_Party_Box SHALL display the contactName as the counter-party broker's name
5. THE Counter_Party_Box SHALL display a property detail summary of the Matched_Listing including configuration, subType, and location
6. THE Counter_Party_Box SHALL be visually distinct from the rest of the Lead_Card through background color or border styling

### Requirement 6: Avatar Generation

**User Story:** As a broker, I want to see visual avatars with initials for each counter-party, so that I can quickly recognize and differentiate between different brokers.

#### Acceptance Criteria

1. WHEN generating an Avatar, THE Leads_Screen SHALL extract initials from the contactName field
2. THE Avatar SHALL display up to two initials: the first character of the first name and the first character of the last name
3. WHEN the contactName contains only one word, THE Avatar SHALL display only the first character
4. THE Avatar SHALL be displayed as a circular element with a background color
5. THE Avatar initials SHALL be displayed in a contrasting text color for readability

### Requirement 7: Real-Time Communication Action Row

**User Story:** As a broker, I want to have quick access to multiple communication channels (Call, WhatsApp, Email, SMS) for each lead, so that I can contact counter-parties through their preferred method immediately.

#### Acceptance Criteria

1. WHEN displaying a Lead_Card, THE Leads_Screen SHALL show an RTC_Actions row with four action buttons
2. THE RTC_Actions row SHALL include a Call button, WhatsApp button, Email button, and SMS button
3. THE buttons SHALL be displayed in a horizontal row with equal spacing
4. THE buttons SHALL use appropriate icons for each communication method
5. THE RTC_Actions row SHALL be positioned at the bottom of the Lead_Card

### Requirement 8: Native Call Action

**User Story:** As a broker, I want to tap the Call button to immediately open my phone's dialer with the counter-party's number, so that I can make a phone call without manually entering the number.

#### Acceptance Criteria

1. WHEN a user taps the Call button, THE Leads_Screen SHALL construct a Deep_Link using the "tel:" scheme with the contactPhone value
2. THE Leads_Screen SHALL launch the Native_App phone dialer using the constructed Deep_Link
3. IF the contactPhone field is empty, THE Call button SHALL be disabled or hidden
4. THE action SHALL NOT be handled within the Leasell application

### Requirement 9: Native WhatsApp Action

**User Story:** As a broker, I want to tap the WhatsApp button to immediately open a personal WhatsApp chat with the counter-party, so that I can send messages through WhatsApp without manually finding their contact.

#### Acceptance Criteria

1. WHEN a user taps the WhatsApp button, THE Leads_Screen SHALL construct a Deep_Link using the "wa.me" scheme with the contactPhone value
2. THE Leads_Screen SHALL launch the Native_App WhatsApp using the constructed Deep_Link
3. THE action SHALL open a personal WhatsApp chat, NOT use the Leasell API for WhatsApp messaging
4. IF the contactPhone field is empty, THE WhatsApp button SHALL be disabled or hidden
5. THE action SHALL NOT be handled within the Leasell application

### Requirement 10: Native Email Action

**User Story:** As a broker, I want to tap the Email button to immediately open my email app with the counter-party's email address, so that I can send an email without manually entering their address.

#### Acceptance Criteria

1. WHEN a user taps the Email button, THE Leads_Screen SHALL construct a Deep_Link using the "mailto:" scheme with the contactEmail value
2. THE Leads_Screen SHALL launch the Native_App email client using the constructed Deep_Link
3. IF the contactEmail field is empty, THE Email button SHALL be disabled or hidden
4. THE action SHALL NOT be handled within the Leasell application

### Requirement 11: Native SMS Action

**User Story:** As a broker, I want to tap the SMS button to immediately open my SMS app with the counter-party's phone number, so that I can send a text message without manually entering their number.

#### Acceptance Criteria

1. WHEN a user taps the SMS button, THE Leads_Screen SHALL construct a Deep_Link using the "sms:" scheme with the contactPhone value
2. THE Leads_Screen SHALL launch the Native_App SMS application using the constructed Deep_Link
3. IF the contactPhone field is empty, THE SMS button SHALL be disabled or hidden
4. THE action SHALL NOT be handled within the Leasell application

### Requirement 12: Viewed Status Tracking

**User Story:** As a broker, I want the system to track which leads I have viewed, so that I can distinguish between new and previously seen opportunities.

#### Acceptance Criteria

1. THE system SHALL maintain a Viewed_Status boolean field for each Match_Model
2. WHEN a user opens a Lead_Card detail view, THE system SHALL update the Viewed_Status to true
3. THE Viewed_Status SHALL persist across app sessions
4. THE Viewed_Status SHALL be stored in the backend Match model

### Requirement 13: Unread Count Calculation

**User Story:** As a broker, I want to see an accurate count of unread leads, so that I know how many new opportunities I need to review.

#### Acceptance Criteria

1. THE Leads_Screen SHALL calculate the Unread_Count by counting all Match_Model records where Viewed_Status is false
2. THE Unread_Count SHALL include leads from both Availabilities and Requirements tabs
3. WHEN the Viewed_Status of any lead changes, THE Unread_Count SHALL be recalculated
4. THE Unread_Count SHALL be updated in real-time when the user views a lead

### Requirement 14: Source Listing Data Retrieval

**User Story:** As a developer, I want to retrieve the source listing details for each match, so that the UI can display which of the user's listings generated each lead.

#### Acceptance Criteria

1. THE system SHALL store the sourceId reference in each Match_Model
2. WHEN displaying a Lead_Card, THE system SHALL retrieve the Source_Listing details using the sourceId
3. THE Source_Listing details SHALL include configuration, subType, location, and dealType fields
4. IF the Source_Listing cannot be retrieved, THE system SHALL display a fallback message

### Requirement 15: Tab Structure Preservation

**User Story:** As a broker, I want to continue using the existing tab structure to view Availabilities and Requirements separately, so that my workflow remains consistent.

#### Acceptance Criteria

1. THE Leads_Screen SHALL maintain the existing two-tab structure
2. THE first tab SHALL display leads where matchedModel equals "Lead" (Availabilities)
3. THE second tab SHALL display leads where matchedModel equals "Listing" (Requirements)
4. THE tab labels SHALL display the count of leads in each category
5. THE Tab_Controller SHALL allow users to switch between tabs

### Requirement 16: Pull-to-Refresh Functionality

**User Story:** As a broker, I want to pull down on the leads list to refresh the data, so that I can see the latest matches without restarting the app.

#### Acceptance Criteria

1. THE Leads_Screen SHALL maintain the existing pull-to-refresh functionality
2. WHEN a user performs a pull-to-refresh gesture, THE system SHALL reload all match data from the backend
3. THE system SHALL update the Unread_Count after refreshing
4. THE system SHALL display a loading indicator during the refresh operation

### Requirement 17: Styling Consistency

**User Story:** As a user, I want the enhanced leads screen to match the existing app design, so that the interface feels cohesive and familiar.

#### Acceptance Criteria

1. THE Leads_Screen SHALL use Google Fonts Inter for all typography
2. THE Leads_Screen SHALL use colors from the AppColors utility class
3. THE Lead_Card SHALL maintain the existing border radius and padding styles
4. THE Counter_Party_Box SHALL use a background color that complements the existing color scheme
5. THE RTC_Actions buttons SHALL follow the existing button styling patterns
