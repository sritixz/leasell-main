# Implementation Plan: Enhanced Leads Screen

## Overview

This implementation plan transforms the existing Leads Screen into a comprehensive lead management interface with prominent counter-party information, real-time communication capabilities, and viewed status tracking. The implementation follows an incremental approach, building from backend data model changes through UI components to final integration.

## Tasks

- [x] 1. Backend: Add viewed status field to Match model
  - Add `viewed` boolean field to Match schema with default value `false`
  - Add index on `viewed` field for query performance
  - Create migration script to add `viewed: false` to all existing Match documents
  - _Requirements: 12.1, 12.3, 12.4_

- [ ] 2. Backend: Create API endpoint for marking matches as viewed
  - Add `PATCH /api/matches/:matchId/viewed` endpoint in matches routes
  - Implement controller method `markMatchAsViewed` to update viewed status
  - Add authentication middleware to verify user owns the match
  - Return updated match object in response
  - _Requirements: 12.2_

- [ ] 3. Frontend: Update MatchModel with viewed and classification fields
  - Add `viewed` boolean field to MatchModel class
  - Add `classification` string field to MatchModel class
  - Update `fromJson` factory to parse `viewed` field (default to false)
  - Update `fromJson` factory to extract `classification` from snapshot data
  - _Requirements: 12.1, 12.3_

- [ ] 4. Frontend: Create DeepLinkService utility
  - [ ] 4.1 Create `lib/utils/deep_link_service.dart` file
    - Implement `launchPhone(String phoneNumber)` method using `tel:` scheme
    - Implement `launchWhatsApp(String phoneNumber)` method using `https://wa.me/` URL
    - Implement `launchEmail(String email)` method using `mailto:` scheme
    - Implement `launchSMS(String phoneNumber)` method using `sms:` scheme
    - Add phone number cleaning logic for WhatsApp (remove non-digits)
    - Add error handling with `canLaunchUrl` checks
    - _Requirements: 8.1, 8.2, 9.1, 9.2, 10.1, 10.2, 11.1, 11.2_

  - [ ]* 4.2 Write unit tests for DeepLinkService
    - Test phone number cleaning for WhatsApp
    - Test URL construction for all schemes
    - Test error handling when app cannot be launched

- [ ] 5. Frontend: Create Avatar widget
  - [ ] 5.1 Create `lib/ui/widgets/avatar_widget.dart` file
    - Create stateless Avatar widget with contactName, size, backgroundColor, textColor props
    - Implement `_extractInitials` method to extract up to 2 initials from name
    - Handle single-word names (return first character only)
    - Handle multi-word names (return first character of first and second words)
    - Render circular container with background color
    - Display uppercase initials in contrasting text color
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5_

  - [ ]* 5.2 Write unit tests for Avatar initials extraction
    - Test single name: "Alice" → "A"
    - Test two names: "John Doe" → "JD"
    - Test three names: "Bob Smith Jr" → "BS"
    - Test empty string: "" → ""
    - Test special characters: "O'Brien" → "O"

- [ ] 6. Frontend: Enhance MatchesApiService with markMatchAsViewed method
  - Add `markMatchAsViewed(String token, String matchId)` static method
  - Implement PATCH request to `/api/matches/:matchId/viewed` endpoint
  - Include authorization header with token
  - Send `{ "viewed": true }` in request body
  - Return updated match data from response
  - Add error handling for network failures
  - _Requirements: 12.2_

- [ ] 7. Frontend: Create LeadCard widget
  - [ ] 7.1 Create `lib/ui/main/leads/lead_card_widget.dart` file
    - Create stateless LeadCard widget with match, sourceListing, onViewed props
    - Implement main card container with border, padding, and tap gesture
    - Add GestureDetector with onTap callback to trigger onViewed
    - _Requirements: 2.1, 3.1_

  - [ ] 7.2 Implement tags row section
    - Create `_buildTagsRow()` method
    - Add classification tag (Availability/Requirement) with light gray background
    - Add "New" tag conditionally when `match.viewed == false` with blue background and bullet prefix
    - Add confidence score tag with star icon prefix and black background
    - Use horizontal row layout with spacing between tags
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_

  - [ ] 7.3 Implement source listing display section
    - Create `_buildSourceListingDisplay()` method
    - Display "Your Listing:" label in gray text
    - Display source listing configuration and location (e.g., "2BHK · Ring Road, Ahmedabad")
    - Handle case when sourceListing is null (show fallback message)
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 14.4_

  - [ ] 7.4 Implement deal type and price meta line
    - Create `_buildMetaLine()` method
    - Display dealType from matched listing
    - Display price using priceDisplay format
    - Use " · " separator between deal type and price
    - _Requirements: 4.1, 4.2, 4.3, 4.4_

  - [ ] 7.5 Implement counter party box section
    - Create `_buildCounterPartyBox()` method
    - Add container with light blue background color (#F0F7FF)
    - Display match type label based on classification (Availability Match / Requirement Match)
    - Integrate Avatar widget with contactName
    - Display contactName as counter-party broker name
    - Display property detail summary (configuration, subType, location)
    - Apply border radius and padding for visual distinction
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6_

  - [ ] 7.6 Implement RTC actions row section
    - Create `_buildRTCActionsRow()` method
    - Create `_buildRTCButton()` helper method for individual buttons
    - Add Call button with phone icon, call DeepLinkService.launchPhone on tap
    - Add WhatsApp button with WhatsApp icon, call DeepLinkService.launchWhatsApp on tap
    - Add Email button with email icon, call DeepLinkService.launchEmail on tap
    - Add SMS button with SMS icon, call DeepLinkService.launchSMS on tap
    - Disable buttons when corresponding contact field is empty (reduce opacity to 0.5)
    - Use equal spacing with Expanded widgets
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 8.1, 8.2, 8.3, 9.1, 9.2, 9.3, 9.4, 10.1, 10.2, 10.3, 11.1, 11.2, 11.3_

- [ ] 8. Checkpoint - Ensure all new components compile and render
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 9. Frontend: Enhance LeadsScreen with unread count and viewed status
  - [ ] 9.1 Add state variables for source listings and unread count
    - Add `Map<String, ListingModel> _sourceListings` state variable
    - Add `int _unreadCount` state variable
    - _Requirements: 13.1, 13.2, 14.1_

  - [ ] 9.2 Implement source listing fetching logic
    - Create `_fetchSourceListings(List<MatchModel> matches)` method
    - Extract unique sourceIds from matches
    - Fetch listing details for each sourceId using ListingsApiService
    - Store results in `_sourceListings` map
    - Handle errors gracefully (log and continue)
    - _Requirements: 14.1, 14.2, 14.3_

  - [ ] 9.3 Implement unread count calculation
    - Create `_calculateUnreadCount()` method
    - Count matches where `viewed == false` from both availabilities and requirements
    - Update `_unreadCount` state variable
    - _Requirements: 13.1, 13.2_

  - [ ] 9.4 Implement mark as viewed functionality
    - Create `_markAsViewed(String matchId)` method
    - Call MatchesApiService.markMatchAsViewed with token and matchId
    - Update local match object's viewed status optimistically
    - Recalculate unread count after update
    - Handle errors (retry once, log if fails)
    - _Requirements: 12.2, 13.3, 13.4_

  - [ ] 9.5 Update _loadData method to fetch source listings and calculate unread count
    - Call `_fetchSourceListings()` after loading matches
    - Call `_calculateUnreadCount()` after loading matches
    - Update setState to include new state variables
    - _Requirements: 13.1, 13.2, 14.2_

- [ ] 10. Frontend: Update LeadsScreen AppBar with subtitle and unread badge
  - [ ] 10.1 Add subtitle text to AppBar
    - Add second Text widget below title: "Matched against your listings · Real-time contact"
    - Use gray color and smaller font size (11px)
    - _Requirements: 1.2_

  - [ ] 10.2 Add unread badge to AppBar
    - Add badge widget in AppBar actions (top-right)
    - Use Stack with notification icon and badge overlay
    - Display unread count as text on badge
    - Use red background color (AppColors.cons)
    - Show badge only when `_unreadCount > 0`
    - _Requirements: 1.3, 1.4, 1.5_

- [ ] 11. Frontend: Integrate LeadCard into LeadsScreen ListView
  - [ ] 11.1 Replace existing _buildLeadCard with new LeadCard widget
    - Pass match, sourceListing, and onViewed callback to LeadCard
    - Retrieve sourceListing from `_sourceListings` map using match.sourceId
    - Pass `_markAsViewed` method as onViewed callback
    - Remove old _buildLeadCard implementation
    - _Requirements: 2.1, 3.1, 12.2_

  - [ ] 11.2 Update tab labels to show counts
    - Update Availabilities tab label to show count: "Availabilities (X)"
    - Update Requirements tab label to show count: "Requirements (X)"
    - _Requirements: 15.4_

  - [ ] 11.3 Ensure pull-to-refresh functionality works with new data flow
    - Verify RefreshIndicator calls _loadData correctly
    - Verify unread count updates after refresh
    - Verify source listings refresh after pull-to-refresh
    - _Requirements: 16.1, 16.2, 16.3, 16.4_

- [ ] 12. Frontend: Apply consistent styling across all components
  - Verify all text uses Google Fonts Inter
  - Verify all colors use AppColors utility class
  - Verify card border radius is 16px
  - Verify button border radius is 10-12px
  - Verify counter party box uses complementary background color
  - Verify spacing and padding match design specifications
  - _Requirements: 17.1, 17.2, 17.3, 17.4, 17.5_

- [ ] 13. Final checkpoint - End-to-end testing
  - Test viewing a lead marks it as viewed and removes "New" tag
  - Test unread count decrements when viewing leads
  - Test unread badge shows/hides correctly
  - Test all RTC actions open correct native apps
  - Test disabled RTC buttons when contact fields are empty
  - Test source listing display shows correct information
  - Test counter party box displays correct match type label
  - Test avatar displays correct initials
  - Test pull-to-refresh updates all data correctly
  - Test tab switching maintains correct state
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- The `url_launcher` package is already included in pubspec.yaml (version ^6.3.1)
- Backend changes should be deployed before frontend changes to avoid API errors
- Consider running backend migration script during off-peak hours
