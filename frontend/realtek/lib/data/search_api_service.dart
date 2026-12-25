import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/listing_model.dart';

import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class SearchApiException implements Exception {
  final String message;
  const SearchApiException(this.message);
  @override
  String toString() => message;
}

class SearchFilterOptions {
  final List<String> propertyTypes;
  final List<String> subTypes;
  final List<String> dealTypes;
  final List<String> configurations;
  final List<String> furnishings;
  final double budgetMin;
  final double budgetMax;
  final double sizeMin;
  final double sizeMax;

  const SearchFilterOptions({
    required this.propertyTypes,
    required this.subTypes,
    required this.dealTypes,
    required this.configurations,
    required this.furnishings,
    required this.budgetMin,
    required this.budgetMax,
    required this.sizeMin,
    required this.sizeMax,
  });

  factory SearchFilterOptions.fromJson(Map<String, dynamic> j) {
    return SearchFilterOptions(
      propertyTypes: List<String>.from(j['propertyTypes'] ?? []),
      subTypes: List<String>.from(j['subTypes'] ?? []),
      dealTypes: List<String>.from(j['dealTypes'] ?? []),
      configurations: List<String>.from(j['configurations'] ?? []),
      furnishings: List<String>.from(j['furnishings'] ?? []),
      budgetMin: ((j['budget']?['min'] ?? 0) as num).toDouble(),
      budgetMax: ((j['budget']?['max'] ?? 10000000) as num).toDouble(),
      sizeMin: ((j['size']?['min'] ?? 0) as num).toDouble(),
      sizeMax: ((j['size']?['max'] ?? 10000) as num).toDouble(),
    );
  }
}

class SearchResult {
  final List<ListingModel> listings;
  final int total;
  final int page;
  final int pages;
  final Map<String, dynamic>? interpreted; // NL parse result for "Interpreted as:" UI

  const SearchResult({
    required this.listings,
    required this.total,
    required this.page,
    required this.pages,
    this.interpreted,
  });
}

class SearchApiService {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// Fetch dynamic filter options from the backend.
  static Future<SearchFilterOptions> getFilterOptions(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/search/filters'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return SearchFilterOptions.fromJson(body['data'] as Map<String, dynamic>);
      }
      _throw(response);
    } on SocketException {
      throw const SearchApiException('Network error.');
    } on SearchApiException {
      rethrow;
    } catch (_) {
      throw const SearchApiException('Network error.');
    }
    throw const SearchApiException('Unexpected error.');
  }

  /// Search listings with optional text query + filters.
  /// Set [nl] = true to enable natural language parsing via Gemini Flash.
  static Future<SearchResult> search(
    String token, {
    String? q,
    bool nl = false,
    String? classification,
    List<String>? propertyTypes,
    List<String>? subTypes,
    List<String>? dealTypes,
    List<String>? configurations,
    List<String>? furnishings,
    int? budgetMin,
    int? budgetMax,
    int? sizeMin,
    int? sizeMax,
    bool? negotiable,
    int? bedroomsMin,
    int? bedroomsMax,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final params = <String, String>{
        'page': '$page',
        'limit': '$limit',
      };
      if (q != null && q.isNotEmpty) params['q'] = q;
      if (nl) params['nl'] = 'true';
      if (classification != null) params['classification'] = classification;
      if (propertyTypes != null && propertyTypes.isNotEmpty) {
        params['propertyType'] = propertyTypes.join(',');
      }
      if (subTypes != null && subTypes.isNotEmpty) params['subType'] = subTypes.join(',');
      if (dealTypes != null && dealTypes.isNotEmpty) params['dealType'] = dealTypes.join(',');
      if (configurations != null && configurations.isNotEmpty) {
        params['configuration'] = configurations.join(',');
      }
      if (furnishings != null && furnishings.isNotEmpty) params['furnishing'] = furnishings.join(',');
      if (budgetMin != null) params['budgetMin'] = budgetMin.toString();
      if (budgetMax != null) params['budgetMax'] = budgetMax.toString();
      if (sizeMin != null) params['sizeMin'] = sizeMin.toString();
      if (sizeMax != null) params['sizeMax'] = sizeMax.toString();
      if (negotiable != null) params['negotiable'] = '$negotiable';
      if (bedroomsMin != null) params['bedroomsMin'] = '$bedroomsMin';
      if (bedroomsMax != null) params['bedroomsMax'] = '$bedroomsMax';

      final uri = Uri.parse('$_baseUrl/api/search').replace(queryParameters: params);
      final response = await http.get(uri, headers: _headers(token));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (body['data'] as List<dynamic>)
            .map((e) => ListingModel.fromJson(_normalize(e as Map<String, dynamic>)))
            .toList();
        final pagination = body['pagination'] as Map<String, dynamic>;
        return SearchResult(
          listings: list,
          total: (pagination['total'] as num?)?.toInt() ?? 0,
          page: (pagination['page'] as num?)?.toInt() ?? 1,
          pages: (pagination['pages'] as num?)?.toInt() ?? 1,
          interpreted: body['interpreted'] as Map<String, dynamic>?,
        );
      }
      _throw(response);
    } on SocketException {
      throw const SearchApiException('Network error.');
    } on SearchApiException {
      rethrow;
    } catch (_) {
      throw const SearchApiException('Network error.');
    }
    throw const SearchApiException('Unexpected error.');
  }

  static void _throw(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw SearchApiException(body['message'] as String? ?? 'Request failed.');
    } catch (_) {
      throw SearchApiException('Request failed (${response.statusCode}).');
    }
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic> doc) {
    final m = Map<String, dynamic>.from(doc);
    m['id'] = m['_id']?.toString() ?? m['id'] ?? '';
    return m;
  }
}
