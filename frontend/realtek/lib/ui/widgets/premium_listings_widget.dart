import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../models/premium_listing_model.dart';
import '../../data/premium_listings_api_service.dart';
import '../../data/secure_storage_service.dart';
import '../../data/providers/user_profile_provider.dart';

class PremiumListingsWidget extends ConsumerStatefulWidget {
  const PremiumListingsWidget({super.key});

  @override
  ConsumerState<PremiumListingsWidget> createState() => _PremiumListingsWidgetState();
}

class _PremiumListingsWidgetState extends ConsumerState<PremiumListingsWidget> {
  List<PremiumListingModel> _listings = [];
  bool _isLoading = true;
  String? _error;
  String? _token;

  // Tracks which listing IDs have already had their impression counted this session
  final Set<String> _impressionTracked = {};

  @override
  void initState() {
    super.initState();
    _loadPremiumListings();
  }

  Future<void> _loadPremiumListings() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final token = await SecureStorageService().readToken();
      if (token == null) {
        setState(() {
          _isLoading = false;
          _listings = [];
        });
        return;
      }

      _token = token;
      final listings =
          await PremiumListingsApiService.getMyPremiumListings(token);

      // Do NOT track impressions here — they are tracked per-card when visible

      setState(() {
        _listings = listings;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Called by each card when it becomes visible on screen.
  void _onCardVisible(String listingId) {
    if (_token == null) return;
    if (_impressionTracked.contains(listingId)) return;

    _impressionTracked.add(listingId);
    PremiumListingsApiService.trackImpression(_token!, listingId);
  }

  Future<void> _handleCTA(PremiumListingModel listing) async {
    if (_token != null) {
      PremiumListingsApiService.trackClick(_token!, listing.id);
    }

    switch (listing.ctaAction) {
      case 'url':
        if (listing.ctaValue.isNotEmpty) {
          final uri = Uri.parse(listing.ctaValue);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        }
        break;

      case 'phone':
        if (listing.ctaValue.isNotEmpty) {
          final uri = Uri.parse('tel:${listing.ctaValue}');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        }
        break;

      case 'whatsapp':
        if (listing.ctaValue.isNotEmpty) {
          final phone = listing.ctaValue.replaceAll(RegExp(r'[^\d+]'), '');
          
          final profileAsync = ref.read(userProfileProvider);
          final userName = profileAsync.value?.fullName ?? '';

          final buffer = StringBuffer();
          buffer.writeln("Hi.");
          buffer.writeln("I came across your Premium Listing in LeaSell.");
          buffer.writeln("");
          buffer.writeln("Listing Details:");
          buffer.writeln("- Title: ${listing.title}");
          buffer.writeln("- Info: ${listing.subtitle}");
          buffer.writeln("");
          buffer.writeln("Is this still available?");
          buffer.writeln("");
          buffer.writeln("Regards,");
          buffer.write(userName.isNotEmpty ? userName : "Broker");

          final encodedMessage = Uri.encodeComponent(buffer.toString());
          final uri = Uri.parse('https://wa.me/$phone?text=$encodedMessage');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        }
        break;

      case 'enquiry':
      default:
        if (mounted) {
          _showEnquiryDialog(listing);
        }
        break;
    }
  }

  void _showEnquiryDialog(PremiumListingModel listing) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Enquire About',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              listing.title,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              listing.subtitle,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'This feature will be available soon. You can contact the property owner directly.',
              style: GoogleFonts.inter(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Color _hexToColor(String hex) {
    final hexCode = hex.replaceAll('#', '');
    return Color(int.parse('FF$hexCode', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _error != null || _listings.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Sponsored',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '·',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'Premium Listings',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Horizontal Scrollable Cards
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _listings.length,
            itemBuilder: (context, index) {
              final listing = _listings[index];
              return VisibilityDetector(
                // Unique key per listing so each card is tracked independently
                key: Key('premium-listing-${listing.id}'),
                onVisibilityChanged: (info) {
                  // Fire when at least 50% of the card is visible
                  if (info.visibleFraction >= 0.5) {
                    _onCardVisible(listing.id);
                  }
                },
                child: _PremiumListingCard(
                  listing: listing,
                  onTap: () => _handleCTA(listing),
                  hexToColor: _hexToColor,
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 18),
      ],
    );
  }
}

class _PremiumListingCard extends StatelessWidget {
  final PremiumListingModel listing;
  final VoidCallback onTap;
  final Color Function(String) hexToColor;

  const _PremiumListingCard({
    required this.listing,
    required this.onTap,
    required this.hexToColor,
  });

  @override
  Widget build(BuildContext context) {
    final categoryColor = hexToColor(listing.getCategoryColor());
    final sponsorColor = hexToColor(listing.getSponsorBadgeColor());

    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image Area with Category Color
          Stack(
            children: [
              Container(
                height: 110,
                decoration: BoxDecoration(
                  color: categoryColor.withOpacity(0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  image: listing.imageUrl.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(listing.imageUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: listing.imageUrl.isEmpty
                    ? Center(
                        child: Icon(
                          Icons.image_outlined,
                          size: 40,
                          color: categoryColor.withOpacity(0.5),
                        ),
                      )
                    : null,
              ),

              // Sponsor Type Badge
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: sponsorColor,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    listing.sponsorType.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Content Area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    listing.title,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1A1A1A),
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 4),

                  // Subtitle
                  Text(
                    listing.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF666666),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const Spacer(),

                  // CTA Button
                  GestureDetector(
                    onTap: onTap,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2563EB).withOpacity(0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        listing.ctaText,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
