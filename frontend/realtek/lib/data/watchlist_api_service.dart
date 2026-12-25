import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'secure_storage_service.dart';

class WatchlistApiService {
  final _storage = SecureStorageService();

  /// Add entry to watchlist
  Future<Map<String, dynamic>> addToWatchlist({
    required String entryId,
    required String entryModel, // 'Listing', 'Lead', 'Match'
    required String source, // 'feed', 'matches', 'listings', 'advertising'
  }) async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'entryId': entryId,
        'entryModel': entryModel,
        'source': source,
      }),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body);
    } else {
      final error = jsonDecode(response.body);
      throw Exception(error['message'] ?? 'Failed to add to watchlist');
    }
  }

  /// Remove entry from watchlist
  Future<Map<String, dynamic>> removeFromWatchlist(String watchlistId) async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist/$watchlistId');
    final response = await http.delete(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final error = jsonDecode(response.body);
      throw Exception(error['message'] ?? 'Failed to remove from watchlist');
    }
  }

  /// Get user's watchlist
  Future<Map<String, dynamic>> getWatchlist({
    int page = 1,
    int limit = 20,
    String? source,
    String? classification,
    String? dealType,
    String? propertyType,
  }) async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
      if (source != null) 'source': source,
      if (classification != null) 'classification': classification,
      if (dealType != null) 'dealType': dealType,
      if (propertyType != null) 'propertyType': propertyType,
    };

    final url = Uri.parse('$kBaseUrl/api/watchlist').replace(queryParameters: queryParams);
    
    try {
      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Please login again.');
      } else if (response.statusCode == 404) {
        throw Exception('Watchlist endpoint not found');
      } else {
        try {
          final error = jsonDecode(response.body);
          throw Exception(error['message'] ?? 'Failed to fetch watchlist');
        } catch (e) {
          throw Exception('Server error (${response.statusCode})');
        }
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: $e');
    }
  }

  /// Check if entry is in watchlist
  Future<bool> checkWatchlist({
    required String entryId,
    required String entryModel,
  }) async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist/check/$entryId/$entryModel');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data']['isInWatchlist'] ?? false;
    } else {
      return false;
    }
  }

  /// Get watchlist count
  Future<int> getWatchlistCount() async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist/count');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data']['count'] ?? 0;
    } else {
      return 0;
    }
  }

  /// Get user's interest profile
  Future<Map<String, dynamic>?> getUserInterests() async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist/interests');
    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    } else {
      return null;
    }
  }

  /// Bulk check if entries are in watchlist
  Future<List<Map<String, dynamic>>> bulkCheckWatchlist(
    List<Map<String, String>> entries,
  ) async {
    final token = await _storage.readToken();
    if (token == null) throw Exception('No auth token');

    final url = Uri.parse('$kBaseUrl/api/watchlist/bulk-check');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'entries': entries,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['data'] ?? []);
    } else {
      return [];
    }
  }
}
