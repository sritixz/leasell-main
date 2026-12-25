import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/premium_listing_model.dart';
import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class PremiumListingsApiException implements Exception {
  final String message;
  const PremiumListingsApiException(this.message);
  @override
  String toString() => message;
}

class PremiumListingsApiService {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// Get premium listings for the authenticated user
  static Future<List<PremiumListingModel>> getMyPremiumListings(
      String token) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/premium-listings/my-listings');
      final response = await http.get(uri, headers: _headers(token));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = body['data'] as List<dynamic>;
        return list
            .map((e) => PremiumListingModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      _throwFromBody(response);
    } on SocketException {
      throw const PremiumListingsApiException('Network error.');
    } on PremiumListingsApiException {
      rethrow;
    } catch (e) {
      throw PremiumListingsApiException('Error: $e');
    }
    throw const PremiumListingsApiException('Unexpected error.');
  }

  /// Track impression for a premium listing
  static Future<void> trackImpression(String token, String listingId) async {
    try {
      final uri =
          Uri.parse('$_baseUrl/api/premium-listings/$listingId/impression');
      final response = await http.post(uri, headers: _headers(token));

      if (response.statusCode == 200) return;
      // Silent fail for analytics
    } catch (_) {
      // Silent fail for analytics
    }
  }

  /// Track click for a premium listing
  static Future<void> trackClick(String token, String listingId) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/premium-listings/$listingId/click');
      final response = await http.post(uri, headers: _headers(token));

      if (response.statusCode == 200) return;
      // Silent fail for analytics
    } catch (_) {
      // Silent fail for analytics
    }
  }

  static void _throwFromBody(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw PremiumListingsApiException(
          body['message'] as String? ?? 'Request failed.');
    } catch (_) {
      throw PremiumListingsApiException(
          'Request failed (${response.statusCode}).');
    }
  }
}
