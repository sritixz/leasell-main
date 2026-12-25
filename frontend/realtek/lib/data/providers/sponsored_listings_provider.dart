import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../api_config.dart';
import '../secure_storage_service.dart';

// ─────────────────────────── Model ───────────────────────────

class SponsoredListing {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String category;
  final String sponsorType;
  final String ctaText;
  final String ctaAction; // 'url' | 'phone' | 'whatsapp' | 'enquiry'
  final String ctaValue;  // encoded: 'Name||+91...' for contact, URL for url
  final int displayOrder;

  const SponsoredListing({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.category,
    required this.sponsorType,
    required this.ctaText,
    required this.ctaAction,
    required this.ctaValue,
    required this.displayOrder,
  });

  factory SponsoredListing.fromJson(Map<String, dynamic> j) {
    return SponsoredListing(
      id: j['_id']?.toString() ?? j['id']?.toString() ?? '',
      title: j['title'] as String? ?? '',
      subtitle: j['subtitle'] as String? ?? '',
      imageUrl: j['imageUrl'] as String? ?? '',
      category: j['category'] as String? ?? '',
      sponsorType: j['sponsorType'] as String? ?? 'premium',
      ctaText: j['ctaText'] as String? ?? 'View Details →',
      ctaAction: j['ctaAction'] as String? ?? 'enquiry',
      ctaValue: j['ctaValue'] as String? ?? '',
      displayOrder: (j['displayOrder'] as num?)?.toInt() ?? 0,
    );
  }

  /// For contact mode: decode 'Name||+91...' → (name, phone)
  (String, String) get contactInfo {
    final parts = ctaValue.split('||');
    return (parts.isNotEmpty ? parts[0] : '', parts.length > 1 ? parts[1] : '');
  }
}

// ─────────────────────────── Notifier ───────────────────────────

class SponsoredListingsNotifier
    extends AsyncNotifier<List<SponsoredListing>> {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  @override
  Future<List<SponsoredListing>> build() async {
    return _fetch();
  }

  Future<List<SponsoredListing>> _fetch() async {
    final token = await SecureStorageService().readToken();
    if (token == null) {
      debugPrint('[Sponsored] No token found');
      return [];
    }

    try {
      // Use /my-listings — works for all authenticated users.
      // The backend getListingsForUser now returns all active listings
      // regardless of subscription plan (no plan restriction).
      final uri = Uri.parse('$kBaseUrl/api/premium-listings/my-listings');
      debugPrint('[Sponsored] Fetching: $uri');
      final response = await http
          .get(uri, headers: _headers(token))
          .timeout(const Duration(seconds: 10));

      debugPrint('[Sponsored] Status: ${response.statusCode}');
      debugPrint('[Sponsored] Body: ${response.body}');

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (body['data'] as List<dynamic>? ?? [])
            .map((e) => SponsoredListing.fromJson(e as Map<String, dynamic>))
            .toList();
        debugPrint('[Sponsored] Loaded ${list.length} listings');
        return list;
      }
      return [];
    } on SocketException catch (e) {
      debugPrint('[Sponsored] SocketException: $e');
      return [];
    } catch (e) {
      debugPrint('[Sponsored] Error: $e');
      return [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetch);
  }

  /// Fire-and-forget impression tracking — called when card becomes visible
  Future<void> trackImpression(String listingId) async {
    if (listingId.isEmpty) return;
    final token = await SecureStorageService().readToken();
    if (token == null) return;
    try {
      final res = await http
          .post(
            Uri.parse('$kBaseUrl/api/premium-listings/$listingId/impression'),
            headers: _headers(token),
          )
          .timeout(const Duration(seconds: 5));
      debugPrint('[Sponsored] Impression tracked for $listingId — status ${res.statusCode}');
    } catch (e) {
      debugPrint('[Sponsored] Impression tracking failed for $listingId: $e');
    }
  }

  /// Fire-and-forget click tracking — called when CTA button is tapped
  Future<void> trackClick(String listingId) async {
    if (listingId.isEmpty) return;
    final token = await SecureStorageService().readToken();
    if (token == null) return;
    try {
      final res = await http
          .post(
            Uri.parse('$kBaseUrl/api/premium-listings/$listingId/click'),
            headers: _headers(token),
          )
          .timeout(const Duration(seconds: 5));
      debugPrint('[Sponsored] Click tracked for $listingId — status ${res.statusCode}');
    } catch (e) {
      debugPrint('[Sponsored] Click tracking failed for $listingId: $e');
    }
  }
}

// ─────────────────────────── Provider ───────────────────────────

final sponsoredListingsProvider =
    AsyncNotifierProvider<SponsoredListingsNotifier, List<SponsoredListing>>(
  SponsoredListingsNotifier.new,
);
