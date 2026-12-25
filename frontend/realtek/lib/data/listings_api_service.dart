import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/listing_model.dart';

import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class ListingsApiException implements Exception {
  final String message;
  const ListingsApiException(this.message);
  @override
  String toString() => message;
}

class ListingsApiService {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// Get a single listing by ID
  static Future<ListingModel> getListingById(String token, String id) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/listings/$id'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return ListingModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  /// Get paginated listings
  static Future<PaginatedListingsResponse> getListings(
    String token, {
    String? classification,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'page': page.toString(),
      };
      if (classification != null) {
        queryParams['classification'] = classification;
      }

      final uri = Uri.parse('$_baseUrl/api/listings').replace(
        queryParameters: queryParams,
      );
      final response = await http.get(uri, headers: _headers(token));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = body['data'] as List<dynamic>;
        final pagination = body['pagination'] as Map<String, dynamic>?;

        final listings = list.map((e) => ListingModel.fromJson(_normalize(e as Map<String, dynamic>))).toList();

        int _safeInt(dynamic v, int d) {
          if (v == null) return d;
          if (v is int) return v;
          if (v is num) return v.toInt();
          if (v is String) return int.tryParse(v) ?? d;
          return d;
        }

        final currentPage = _safeInt(pagination?['page'], page);
        final totalPages  = _safeInt(pagination?['pages'], 1);
        final totalCount  = _safeInt(pagination?['total'], listings.length);

        return PaginatedListingsResponse(
          listings: listings,
          currentPage: currentPage,
          totalPages: totalPages,
          totalCount: totalCount,
          hasMore: currentPage < totalPages,
        );
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  static Future<Map<String, dynamic>> parseChatExport(
      String token, String chatText, {bool save = true}) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/listings/parse-chat'),
        headers: _headers(token),
        body: jsonEncode({'chatText': chatText, 'save': save}),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final listings = (body['data'] as List<dynamic>)
            .map((e) => ListingModel.fromJson(_normalize(e)))
            .toList();
        return {
          'listings': listings,
          'saved': body['saved'] ?? 0,
          'total': body['total'] ?? 0,
          'message': body['message'] ?? '',
        };
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  static Future<ListingModel> createListing(
      String token, Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/listings'),
        headers: _headers(token),
        body: jsonEncode(data),
      );
      if (response.statusCode == 201) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return ListingModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  static Future<ListingModel> updateListing(
      String token, String id, Map<String, dynamic> data) async {
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/api/listings/$id'),
        headers: _headers(token),
        body: jsonEncode(data),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return ListingModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  static Future<void> deleteListing(String token, String id) async {
    try {
      final response = await http.delete(
        Uri.parse('$_baseUrl/api/listings/$id'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) return;
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
  }

  /// Get the user's listing quota (used / limit / canAdd)
  static Future<ListingQuota> getListingQuota(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/listings/quota'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>;
        return ListingQuota.fromJson(data);
      }
      _throwFromBody(response);
    } on SocketException {
      throw const ListingsApiException('Network error.');
    } on ListingsApiException {
      rethrow;
    } catch (_) {
      throw const ListingsApiException('Network error.');
    }
    throw const ListingsApiException('Unexpected error.');
  }

  static void _throwFromBody(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw ListingsApiException(body['message'] as String? ?? 'Request failed.');
    } catch (_) {
      throw ListingsApiException('Request failed (${response.statusCode}).');
    }
  }

  /// Normalize MongoDB _id to id and handle nested {$oid} maps
  static Map<String, dynamic> _normalize(Map<String, dynamic> doc) {
    final m = Map<String, dynamic>.from(doc);
    // Unwrap MongoDB {$oid: "..."} id objects
    final rawId = m['_id'] ?? m['id'];
    if (rawId is Map) {
      m['id'] = (rawId['\$oid'] ?? rawId['oid'] ?? rawId.values.first)?.toString() ?? '';
    } else {
      m['id'] = rawId?.toString() ?? '';
    }
    return m;
  }
}

/// Response model for paginated listings
class PaginatedListingsResponse {
  final List<ListingModel> listings;
  final int currentPage;
  final int totalPages;
  final int totalCount;
  final bool hasMore;

  PaginatedListingsResponse({
    required this.listings,
    required this.currentPage,
    required this.totalPages,
    required this.totalCount,
    required this.hasMore,
  });
}

/// Listing quota for the current user based on their active plan
class ListingQuota {
  final int used;
  final int limit;   // -1 means unlimited
  final bool canAdd;
  final String planId;
  final String planName;

  const ListingQuota({
    required this.used,
    required this.limit,
    required this.canAdd,
    required this.planId,
    required this.planName,
  });

  factory ListingQuota.fromJson(Map<String, dynamic> json) {
    return ListingQuota(
      used: (json['used'] as num?)?.toInt() ?? 0,
      limit: (json['limit'] as num?)?.toInt() ?? 5,
      canAdd: json['canAdd'] as bool? ?? true,
      planId: json['planId'] as String? ?? 'free',
      planName: json['planName'] as String? ?? 'Free',
    );
  }

  /// Human-readable label, e.g. "12 / 50" or "12 / Unlimited"
  String get usageLabel => limit == -1 ? '$used / Unlimited' : '$used / $limit';
}
