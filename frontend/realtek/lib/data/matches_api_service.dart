import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/match_model.dart';

import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class MatchesApiException implements Exception {
  final String message;
  const MatchesApiException(this.message);
  @override
  String toString() => message;
}

class MatchesApiService {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  static Future<List<MatchModel>> getMatches(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/matches'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = body['data'] as List<dynamic>;
        return list.map((e) => MatchModel.fromJson(_normalize(e))).toList();
      }
      _throwFromBody(response);
    } on SocketException {
      throw const MatchesApiException('Network error.');
    } on MatchesApiException {
      rethrow;
    } catch (_) {
      throw const MatchesApiException('Network error.');
    }
    return [];
  }

  static Future<MatchModel> getMatchById(String token, String id) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/matches/$id'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return MatchModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const MatchesApiException('Network error.');
    } on MatchesApiException {
      rethrow;
    } catch (_) {
      throw const MatchesApiException('Network error.');
    }
    throw const MatchesApiException('Unexpected error.');
  }

  static Future<List<MatchModel>> computeMatches(
      String token, String sourceId, String sourceModel) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/matches/compute'),
        headers: _headers(token),
        body: jsonEncode({'sourceId': sourceId, 'sourceModel': sourceModel}),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = body['data'] as List<dynamic>;
        return list.map((e) => MatchModel.fromJson(_normalize(e))).toList();
      }
      _throwFromBody(response);
    } on SocketException {
      throw const MatchesApiException('Network error.');
    } on MatchesApiException {
      rethrow;
    } catch (_) {
      throw const MatchesApiException('Network error.');
    }
    return [];
  }

  static Future<MatchModel> updateInterested(
      String token, String id, bool interestedSelected) async {
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/api/matches/$id/interested'),
        headers: _headers(token),
        body: jsonEncode({'interestedSelected': interestedSelected}),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return MatchModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const MatchesApiException('Network error.');
    } on MatchesApiException {
      rethrow;
    } catch (_) {
      throw const MatchesApiException('Network error.');
    }
    throw const MatchesApiException('Unexpected error.');
  }

  /// Mark a match as viewed
  /// Updates the viewed status to true for the specified match
  static Future<MatchModel> markMatchAsViewed(String token, String matchId) async {
    try {
      final response = await http.patch(
        Uri.parse('$_baseUrl/api/matches/$matchId/viewed'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return MatchModel.fromJson(_normalize(body['match']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const MatchesApiException('Network error.');
    } on MatchesApiException {
      rethrow;
    } catch (_) {
      throw const MatchesApiException('Network error.');
    }
    throw const MatchesApiException('Unexpected error.');
  }

  static void _throwFromBody(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw MatchesApiException(body['message'] as String? ?? 'Request failed.');
    } catch (_) {
      throw MatchesApiException('Request failed (${response.statusCode}).');
    }
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic> doc) {
    final m = Map<String, dynamic>.from(doc);
    m['id'] = m['_id']?.toString() ?? m['id'] ?? '';
    // Map snapshot fields for display
    if (m['snapshot'] != null) {
      final snap = m['snapshot'] as Map<String, dynamic>;
      m['propertyType'] ??= snap['propertyType'];
      m['subType'] ??= snap['subType'];
      m['configuration'] ??= snap['configuration'];
      m['dealType'] ??= snap['dealType'];
      m['location'] ??= snap['location'];
      m['budgetMin'] ??= snap['budgetMin'];
      m['budgetMax'] ??= snap['budgetMax'];
      m['size'] ??= snap['size'];
      m['sizeUnit'] ??= snap['sizeUnit'];
      m['furnishing'] ??= snap['furnishing'];
      m['contactName'] ??= snap['contactName'];
      m['contactPhone'] ??= snap['contactPhone'];
      m['contactEmail'] ??= snap['contactEmail'];
      m['amenities'] ??= snap['amenities'];
    }
    return m;
  }
}
