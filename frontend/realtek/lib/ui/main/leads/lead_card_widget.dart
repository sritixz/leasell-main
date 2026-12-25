import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../models/match_model.dart';
import '../../../models/listing_model.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/deep_link_service.dart';
import '../../../data/providers/user_profile_provider.dart';
import '../../widgets/avatar_widget.dart';
import '../listing_detail_screen.dart';

/// Lead card widget displaying match information with counter-party details and RTC actions
class LeadCardWidget extends ConsumerWidget {
  final MatchModel match;
  final ListingModel? sourceListing;
  final VoidCallback onViewed;

  const LeadCardWidget({
    super.key,
    required this.match,
    this.sourceListing,
    required this.onViewed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final userName = profileAsync.value?.fullName ?? '';

    return GestureDetector(
      onTap: () {
        onViewed();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ListingDetailScreen(
              listingId: match.matchedId.isNotEmpty ? match.matchedId : match.id,
              classification: match.classification,
              displayTitle: match.title,
              displayPrice: match.priceDisplay,
              location: match.location,
              propertyType: match.propertyType,
              subType: match.subType,
              configuration: match.configuration,
              dealType: match.dealType,
              size: match.size,
              sizeUnit: match.sizeUnit,
              bedrooms: match.bedrooms,
              budgetMin: match.budgetMin,
              budgetMax: match.budgetMax,
              contactName: match.contactName,
              contactPhone: match.contactPhone,
              contactEmail: match.contactEmail,
              matchPercent: match.matchPercent,
              source: 'matches',
              description: match.description,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16, left: 16, right: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xffE4E7EC)),
          color: Colors.white,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTagsRow(),
            const SizedBox(height: 12),
            _buildSourceListingDisplay(),
            const SizedBox(height: 8),
            _buildMetaLine(),
            const SizedBox(height: 14),
            _buildCounterPartyBox(),
            const SizedBox(height: 14),
            _buildRTCActionsRow(userName),
          ],
        ),
      ),
    );
  }

  /// Build tags row with classification, "New" tag, and confidence score
  Widget _buildTagsRow() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        // Classification tag
        _buildTag(
          text: match.classification == 'requirement' ? 'Requirement' : 'Availability',
          backgroundColor: Colors.grey.shade200,
          textColor: AppColors.dark,
        ),
        // "New" tag (shown only when not viewed)
        if (!match.viewed)
          _buildTag(
            text: '● New',
            backgroundColor: const Color(0xFF1F6DB2), // AppColors.primaryBlue
            textColor: Colors.white,
          ),
        // Confidence score tag
        _buildTag(
          text: '★ ${match.matchPercent}',
          backgroundColor: Colors.black,
          textColor: Colors.white,
        ),
      ],
    );
  }

  /// Build a single tag widget
  Widget _buildTag({
    required String text,
    required Color backgroundColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  /// Build source listing display showing which user listing generated this lead
  Widget _buildSourceListingDisplay() {
    String sourceText;
    if (sourceListing != null) {
      sourceText = '${sourceListing!.configuration} · ${sourceListing!.location}';
    } else {
      sourceText = 'Details unavailable';
    }

    return RichText(
      text: TextSpan(
        style: GoogleFonts.inter(fontSize: 14),
        children: [
          TextSpan(
            text: 'Your Listing: ',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w400,
            ),
          ),
          TextSpan(
            text: sourceText,
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Build meta line with deal type and price
  Widget _buildMetaLine() {
    return Text(
      '${match.dealType.isNotEmpty ? match.dealType : '—'} · ${match.priceDisplay}',
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.dark,
      ),
    );
  }

  /// Build counter party box with matched listing details
  Widget _buildCounterPartyBox() {
    final matchTypeLabel = match.classification == 'requirement'
        ? 'Counter Party — Requirement Match'
        : 'Counter Party — Availability Match';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F7FF), // Light blue background
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Match type label
          Text(
            matchTypeLabel.toUpperCase(),
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          // Avatar, name, and property details
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarWidget(
                contactName: match.contactName,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Counter-party name
                    Text(
                      match.contactName.isNotEmpty ? match.contactName : 'No contact name',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Property details
                    Text(
                      '${match.title} · ${match.location}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build RTC actions row with Call, WhatsApp, Email, SMS buttons
  Widget _buildRTCActionsRow(String userName) {
    final whatsAppMessage = _getWhatsAppMessage(userName);

    return Row(
      children: [
        // Call button
        Expanded(
          child: _buildRTCButton(
            icon: Icons.call,
            label: 'Call',
            onTap: match.contactPhone.isNotEmpty
                ? () => DeepLinkService.launchPhone(match.contactPhone)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        // WhatsApp button
        Expanded(
          child: _buildRTCButton(
            icon: Icons.chat,
            label: 'WhatsApp',
            onTap: match.contactPhone.isNotEmpty
                ? () => DeepLinkService.launchWhatsAppWithMessage(match.contactPhone, whatsAppMessage)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        // Email button
        Expanded(
          child: _buildRTCButton(
            icon: Icons.email,
            label: 'Email',
            onTap: match.contactEmail.isNotEmpty
                ? () => DeepLinkService.launchEmail(match.contactEmail)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        // SMS button
        Expanded(
          child: _buildRTCButton(
            icon: Icons.sms,
            label: 'SMS',
            onTap: match.contactPhone.isNotEmpty
                ? () => DeepLinkService.launchSMS(match.contactPhone)
                : null,
          ),
        ),
      ],
    );
  }

  /// Build a single RTC button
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
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade300),
            color: Colors.white,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.dark),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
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

  String _getWhatsAppMessage(String userName) {
    final buffer = StringBuffer();
    buffer.writeln("Hi.");
    if (match.classification == 'availability') {
      buffer.writeln("I came across your property entry in LeaSell.");
      buffer.writeln("");
      buffer.writeln("Property Details:");
      buffer.writeln("- Title: ${match.title}");
      buffer.writeln("- Location: ${match.location}");
      buffer.writeln("- Price: ${match.priceDisplay}");
      if (match.size > 0) {
        buffer.writeln("- Size: ${match.size.toInt()} ${match.sizeUnit}");
      }
    } else {
      buffer.writeln("I came across your Requirement in LeaSell.");
      buffer.writeln("");
      buffer.writeln("Requirement Details:");
      buffer.writeln("- Type: ${match.title}");
      buffer.writeln("- Location: ${match.location}");
      buffer.writeln("- Budget: ${match.priceDisplay}");
      if (match.size > 0) {
        buffer.writeln("- Preferred Size: ${match.size.toInt()} ${match.sizeUnit}");
      }
    }
    buffer.writeln("");
    if (match.description.trim().isNotEmpty) {
      buffer.writeln("Description: ${match.description.trim()}");
      buffer.writeln("");
    }
    if (match.classification == 'availability') {
      buffer.writeln("Is this property still available?");
    } else {
      buffer.writeln("Is this Requirement still live?");
    }
    buffer.writeln("");
    buffer.writeln("Regards,");
    buffer.write(userName.isNotEmpty ? userName : "Broker");
    return buffer.toString();
  }
}
