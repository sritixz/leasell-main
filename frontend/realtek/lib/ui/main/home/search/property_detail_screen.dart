import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:realtek/data/listings_api_service.dart';
import 'package:realtek/data/secure_storage_service.dart';
import 'package:realtek/data/providers/user_profile_provider.dart';
import 'package:realtek/models/listing_model.dart';
import 'package:realtek/utils/app_colors.dart';
import 'package:realtek/utils/deep_link_service.dart';

class PropertyDetailScreen extends ConsumerStatefulWidget {
  final ListingModel? listing;

  const PropertyDetailScreen({super.key, this.listing});

  @override
  ConsumerState<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends ConsumerState<PropertyDetailScreen> {
  bool _isDeleting = false;

  /// Strips non-digits and the +91 / 91 country-code prefix so that
  /// '+919876543210' and '9876543210' compare equal.
  String _normalizePhone(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    return digits;
  }

  TextStyle get headerStyle => GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.dark,
      );

  TextStyle get valueStyle => GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: AppColors.darkSecondary,
      );

  // ── Contact actions ────────────────────────────────────────────────────────

  Future<void> _onCall() async {
    final phone = widget.listing?.contactPhone ?? '';
    if (phone.isEmpty) {
      _showSnack('No phone number available');
      return;
    }
    final launched = await DeepLinkService.launchPhone(phone);
    if (!launched && mounted) _showSnack('Could not open phone dialer');
  }

  Future<void> _onWhatsApp() async {
    final phone = widget.listing?.contactPhone ?? '';
    if (phone.isEmpty) {
      _showSnack('No phone number available');
      return;
    }
    final l = widget.listing!;
    final message =
        'Hi, I am interested in your listing: ${l.title} (${l.location}) - ${l.priceDisplay}';
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final launched =
        await DeepLinkService.launchWhatsAppWithMessage(cleanPhone, message);
    if (!launched && mounted) _showSnack('Could not open WhatsApp');
  }

  Future<void> _onEmail() async {
    final email = widget.listing?.contactEmail ?? '';
    if (email.isEmpty) {
      _showSnack('No email address available');
      return;
    }
    final l = widget.listing!;
    final subject = Uri.encodeComponent('Enquiry: ${l.title}');
    final body = Uri.encodeComponent(
      'Hi,\n\nI am interested in your listing: ${l.title}\n'
      'Location: ${l.location}\nPrice: ${l.priceDisplay}\n\nPlease get in touch.',
    );
    final launched =
        await DeepLinkService.launchEmail('$email?subject=$subject&body=$body');
    if (!launched && mounted) _showSnack('Could not open email app');
  }

  void _onShare() {
    final l = widget.listing;
    if (l == null) return;
    final text = '${l.title}\n'
        '📍 ${l.location}\n'
        '💰 ${l.priceDisplay}${l.negotiable ? ' (Negotiable)' : ''}'
        '${l.size > 0 ? '\n📐 ${l.sqftDisplay}' : ''}'
        '${l.contactPhone.isNotEmpty ? '\n📞 ${l.contactPhone}' : ''}';
    Clipboard.setData(ClipboardData(text: text));
    _showSnack('Listing details copied to clipboard');
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins()),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Returns the phone number with +91 prefix for display when it's a plain
  /// 10-digit Indian number without a country code.
  String _displayPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91 $digits';
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+${digits.substring(0, 2)} ${digits.substring(2)}';
    }
    return phone; // already formatted or unknown — show as-is
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final profileAsync = ref.watch(userProfileProvider);
    final isOwner = profileAsync.value != null && l != null &&
        l.userId == profileAsync.value!.id;

    final isUserOwnContact = profileAsync.value != null && l != null &&
        (l.contactPhone.isNotEmpty && profileAsync.value!.phone.isNotEmpty &&
         _normalizePhone(l.contactPhone) == _normalizePhone(profileAsync.value!.phone));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        backgroundColor: Colors.white,
        title: Text(
          l?.title ?? 'Property Detail',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 17,
            color: Colors.black,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: isOwner
            ? [
                IconButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/editListing', arguments: l),
                  icon: const Icon(Icons.edit, color: Colors.black),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.black),
                  onSelected: (value) {
                    if (value == 'delete') _showDeleteConfirmation();
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Delete Listing',
                            style: GoogleFonts.poppins(color: Colors.red, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ]
            : null,
      ),
      body: _isDeleting
          ? const Center(child: CircularProgressIndicator())
          : l == null
              ? const Center(child: Text('No listing data'))
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "🏡 ${l.title}",
                                style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "For ${l.dealType}",
                          style:
                              valueStyle.copyWith(color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: Colors.black,
                          ),
                          child: Text(
                            "⭐ Confidence: ${l.confidenceDisplay}",
                            style: GoogleFonts.poppins(
                                color: Colors.white, fontSize: 12),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Divider(color: Colors.grey.shade300),

                        buildSection(
                          icon: Icons.location_on_outlined,
                          title: "Location",
                          child: Text(l.location, style: valueStyle),
                        ),

                        buildSection(
                          icon: Icons.currency_rupee,
                          title: "Price",
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.priceDisplay +
                                    (l.negotiable ? ' (Negotiable)' : ''),
                                style: valueStyle,
                              ),
                              if (l.size > 0 && l.budgetMin > 0)
                                Text(
                                  '₹${(l.budgetMin / l.size).toStringAsFixed(0)} per ${l.sizeUnit}',
                                  style:
                                      valueStyle.copyWith(color: Colors.grey),
                                ),
                            ],
                          ),
                        ),

                        if (l.size > 0)
                          buildSection(
                            icon: Icons.square_foot,
                            title: "Size",
                            child: Text(
                                '${l.sqftDisplay} (${l.sizeType})',
                                style: valueStyle),
                          ),

                        if (l.furnishing.isNotEmpty)
                          buildSection(
                            icon: Icons.chair_outlined,
                            title: "Furnishing",
                            child: Text(l.furnishing, style: valueStyle),
                          ),

                        if (l.bedrooms > 0 ||
                            l.bathrooms > 0 ||
                            l.balconies > 0)
                          buildSection(
                            icon: Icons.grid_view,
                            title: "Configuration",
                            child: Text(
                              [
                                if (l.bedrooms > 0)
                                  '${l.bedrooms} Bedroom${l.bedrooms > 1 ? 's' : ''}',
                                if (l.bathrooms > 0)
                                  '${l.bathrooms} Bathroom${l.bathrooms > 1 ? 's' : ''}',
                                if (l.balconies > 0)
                                  '${l.balconies} Balcon${l.balconies > 1 ? 'ies' : 'y'}',
                              ].join(', '),
                              style: valueStyle,
                            ),
                          ),

                        if (l.parkingSpaces.isNotEmpty)
                          buildSection(
                            icon: Icons.local_parking_outlined,
                            title: "Parking",
                            child: Text(l.parkingSpaces, style: valueStyle),
                          ),

                        if (l.floor > 0 || l.totalFloors > 0)
                          buildSection(
                            icon: Icons.stairs,
                            title: "Floor",
                            child: Text(
                              l.floor > 0 && l.totalFloors > 0
                                  ? '${l.floor}${_ordinal(l.floor)} Floor of ${l.totalFloors}'
                                  : l.floor > 0
                                      ? 'Floor ${l.floor}'
                                      : '${l.totalFloors} Total Floors',
                              style: valueStyle,
                            ),
                          ),

                        if (l.propertyAge.isNotEmpty)
                          buildSection(
                            icon: Icons.history,
                            title: "Property Age",
                            child: Text(l.propertyAge, style: valueStyle),
                          ),

                        if (l.amenities.isNotEmpty)
                          buildSection(
                            icon: Icons.auto_awesome,
                            title: "Amenities",
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: l.amenities
                                  .map((a) => Text('• $a', style: valueStyle))
                                  .toList(),
                            ),
                          ),

                        if (l.description.isNotEmpty)
                          buildSection(
                            icon: Icons.description_outlined,
                            title: "Description",
                            child: Text(l.description, style: valueStyle),
                          ),

                        if (!isUserOwnContact &&
                            (l.contactName.isNotEmpty ||
                             l.contactPhone.isNotEmpty)) ...[
                          Divider(color: Colors.grey.shade300),
                          buildSection(
                            icon: Icons.phone_outlined,
                            title: "Contact",
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (l.contactName.isNotEmpty)
                                  Text(l.contactName, style: valueStyle),
                                if (l.contactPhone.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(_displayPhone(l.contactPhone), style: valueStyle),
                                ],
                                if (l.contactEmail.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(l.contactEmail, style: valueStyle),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    expandedButton(
                                        "Call", Icons.phone, _onCall),
                                    const SizedBox(width: 10),
                                    expandedButton("WhatsApp",
                                        Icons.message_outlined, _onWhatsApp),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    expandedWhiteButton(
                                        "Email", Icons.mail_outline, _onEmail),
                                    const SizedBox(width: 10),
                                    expandedWhiteButton("Share",
                                        Icons.share_outlined, _onShare),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _ordinal(int n) {
    if (n >= 11 && n <= 13) return 'th';
    switch (n % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  void _showDeleteConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete Listing',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Are you sure you want to delete this listing? This action cannot be undone.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.poppins(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteListing();
            },
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                  color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteListing() async {
    final l = widget.listing;
    if (l == null || l.id.isEmpty) return;

    setState(() => _isDeleting = true);

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';

      if (token.isEmpty) {
        throw const ListingsApiException('Not authenticated');
      }

      await ListingsApiService.deleteListing(token, l.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Listing deleted successfully',
              style: GoogleFonts.poppins()),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isDeleting = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString(), style: GoogleFonts.poppins()),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget buildSection({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: AppColors.dark),
            const SizedBox(width: 8),
            Text(title, style: headerStyle),
          ]),
          const SizedBox(height: 10),
          child,
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget expandedButton(String text, IconData icon, VoidCallback onTap) =>
      Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Text(text, style: GoogleFonts.poppins(color: Colors.white)),
              ],
            ),
          ),
        ),
      );

  Widget expandedWhiteButton(String text, IconData icon, VoidCallback onTap) =>
      Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: Colors.black87),
                const SizedBox(width: 6),
                Text(text, style: GoogleFonts.poppins()),
              ],
            ),
          ),
        ),
      );
}
