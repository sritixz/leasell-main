import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/app_colors.dart';
import '../widgets/save_to_watchlist_button.dart';
import '../../data/providers/user_profile_provider.dart';

/// Strips non-digits and the +91 / 91 country-code prefix so that
/// '+919876543210' and '9876543210' compare equal.
String _normalizePhone(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  }
  return digits;
}

/// A detailed view for a listing that can be used from:
/// - Recommended listings (home feed)
/// - Watchlist
/// - Leads/Matches
class ListingDetailScreen extends ConsumerWidget {
  final String listingId;
  final String classification; // 'availability' | 'requirement'
  final String displayTitle;
  final String displayPrice;
  final String location;
  final String propertyType;
  final String subType;
  final String configuration;
  final String dealType;
  final double size;
  final String sizeUnit;
  final int bedrooms;
  final double budgetMin;
  final double budgetMax;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final String matchPercent;
  final String source; // 'feed', 'matches', 'listings', 'watchlist', etc.
  final DateTime? createdAt;
  final String description;

  const ListingDetailScreen({
    super.key,
    required this.listingId,
    required this.classification,
    required this.displayTitle,
    required this.displayPrice,
    required this.location,
    required this.propertyType,
    this.subType = '',
    this.configuration = '',
    this.dealType = '',
    this.size = 0,
    this.sizeUnit = 'sqft',
    this.bedrooms = 0,
    this.budgetMin = 0,
    this.budgetMax = 0,
    this.contactName = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.matchPercent = '',
    this.source = 'feed',
    this.createdAt,
    this.description = '',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final userName = profileAsync.value?.fullName ?? '';
    final isOwnListing = profileAsync.value != null &&
        (contactPhone.isNotEmpty && profileAsync.value!.phone.isNotEmpty &&
         _normalizePhone(contactPhone) == _normalizePhone(profileAsync.value!.phone));

    final isAvailability = classification == 'availability';
    final accentColor = isAvailability ? const Color(0xFF16A34A) : const Color(0xFFEA580C);
    final badgeText = isAvailability ? 'AVAILABILITY' : 'REQUIREMENT';
    final badgeIcon = isAvailability ? Icons.home_rounded : Icons.search_rounded;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1A1A1A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Property Details',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A1A1A),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SaveToWatchlistButton(
              entryId: listingId,
              entryModel: 'Listing',
              source: source,
              isCompact: false,
              ownerPhone: contactPhone,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header section with classification badge
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accentColor.withOpacity(0.1),
                    accentColor.withOpacity(0.05),
                  ],
                ),
                border: Border(
                  bottom: BorderSide(
                    color: accentColor.withOpacity(0.2),
                    width: 1,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Classification badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: accentColor.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 14, color: accentColor),
                        const SizedBox(width: 6),
                        Text(
                          badgeText,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Title
                  Text(
                    displayTitle.isNotEmpty
                        ? displayTitle
                        : [
                            if (configuration.isNotEmpty) configuration,
                            propertyType,
                          ].where((s) => s.isNotEmpty).join(' '),
                    style: GoogleFonts.inter(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A1A),
                      letterSpacing: -0.5,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Location
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 18,
                        color: const Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          location,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF666666),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Match percentage if available
                  if (matchPercent.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star, size: 16, color: Color(0xFF059669)),
                          const SizedBox(width: 6),
                          Text(
                            '$matchPercent Match',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF059669),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Price section
            if (displayPrice.isNotEmpty || budgetMin > 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.secondaryBlue.withOpacity(0.05),
                  border: Border(
                    bottom: BorderSide(
                      color: const Color(0xFFE0E0E0),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Price',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF888888),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.currency_rupee,
                          size: 28,
                          color: AppColors.secondaryBlue,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          displayPrice.isNotEmpty
                              ? displayPrice
                              : budgetMax > 0
                                  ? '${_formatBudget(budgetMin)} - ${_formatBudget(budgetMax)}'
                                  : _formatBudget(budgetMin),
                          style: GoogleFonts.inter(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.secondaryBlue,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            // Property details section
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Property Details',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A1A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _detailRow(
                    Icons.home_work_outlined,
                    'Property Type',
                    propertyType,
                  ),
                  if (subType.isNotEmpty)
                    _detailRow(
                      Icons.category_outlined,
                      'Sub Type',
                      subType,
                    ),
                  if (configuration.isNotEmpty)
                    _detailRow(
                      Icons.meeting_room_outlined,
                      'Configuration',
                      configuration,
                    ),
                  if (dealType.isNotEmpty)
                    _detailRow(
                      Icons.handshake_outlined,
                      'Deal Type',
                      dealType,
                    ),
                  if (size > 0)
                    _detailRow(
                      Icons.square_foot,
                      'Size',
                      '${size.toStringAsFixed(0)} $sizeUnit',
                    ),
                  if (bedrooms > 0)
                    _detailRow(
                      Icons.bed_outlined,
                      'Bedrooms',
                      bedrooms.toString(),
                    ),
                  if (createdAt != null)
                    _detailRow(
                      Icons.calendar_today_outlined,
                      'Posted',
                      _formatDate(createdAt!),
                    ),
                ],
              ),
            ),

            // Description section (always shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Description',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A1A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    description.isNotEmpty ? description : 'No description available',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: description.isNotEmpty
                          ? const Color(0xFF444444)
                          : const Color(0xFFAAAAAA),
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),

            // Contact section
            if (!isOwnListing && (contactName.isNotEmpty || contactPhone.isNotEmpty))
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE0E0E0),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.secondaryBlue,
                          child: Text(
                            contactName.isNotEmpty
                                ? contactName[0].toUpperCase()
                                : 'N',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Contact Person',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF888888),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                contactName.isNotEmpty ? contactName : 'No contact name',
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1A1A1A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (contactPhone.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            Icons.phone,
                            size: 16,
                            color: const Color(0xFF666666),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            contactPhone,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF666666),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (contactEmail.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.email_outlined,
                            size: 16,
                            color: const Color(0xFF666666),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              contactEmail,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF666666),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

            if (!isOwnListing) const SizedBox(height: 24),

            // Action buttons
            if (!isOwnListing && contactPhone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _makePhoneCall(contactPhone),
                        icon: const Icon(Icons.call, size: 20),
                        label: Text(
                          'Call',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openWhatsApp(contactPhone, userName),
                        icon: const Icon(Icons.chat, size: 20),
                        label: Text(
                          'WhatsApp',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF25D366),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(
                            color: Color(0xFF25D366),
                            width: 2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.secondaryBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 20,
              color: AppColors.secondaryBlue,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF888888),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A1A1A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatBudget(double amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(2)} Cr';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(2)} L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(2)} K';
    }
    return amount.toStringAsFixed(0);
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '$months ${months == 1 ? 'month' : 'months'} ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  Future<void> _openWhatsApp(String phoneNumber, String userName) async {
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final buffer = StringBuffer();
    buffer.writeln("Hi.");
    
    final title = displayTitle.isNotEmpty
        ? displayTitle
        : [
            if (configuration.isNotEmpty) configuration,
            propertyType,
          ].where((s) => s.isNotEmpty).join(' ');

    final price = displayPrice.isNotEmpty
        ? displayPrice
        : budgetMax > 0
            ? '${_formatBudget(budgetMin)} - ${_formatBudget(budgetMax)}'
            : _formatBudget(budgetMin);

    if (classification == 'availability') {
      buffer.writeln("I came across your property entry in LeaSell.");
      buffer.writeln("");
      buffer.writeln("Property Details:");
      buffer.writeln("- Title: $title");
      buffer.writeln("- Location: $location");
      buffer.writeln("- Price: $price");
      if (size > 0) {
        buffer.writeln("- Size: ${size.toInt()} $sizeUnit");
      }
    } else {
      buffer.writeln("I came across your Requirement in LeaSell.");
      buffer.writeln("");
      buffer.writeln("Requirement Details:");
      buffer.writeln("- Type: $title");
      buffer.writeln("- Location: $location");
      buffer.writeln("- Budget: $price");
      if (size > 0) {
        buffer.writeln("- Preferred Size: ${size.toInt()} $sizeUnit");
      }
    }
    buffer.writeln("");
    if (description.trim().isNotEmpty) {
      buffer.writeln("Description: ${description.trim()}");
      buffer.writeln("");
    }
    if (classification == 'availability') {
      buffer.writeln("Is this property still available?");
    } else {
      buffer.writeln("Is this Requirement still live?");
    }
    buffer.writeln("");
    buffer.writeln("Regards,");
    buffer.write(userName.isNotEmpty ? userName : "Broker");
    
    final encodedMessage = Uri.encodeComponent(buffer.toString());
    final Uri launchUri = Uri.parse('https://wa.me/$cleanNumber?text=$encodedMessage');
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri, mode: LaunchMode.externalApplication);
    }
  }
}
