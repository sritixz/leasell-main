import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/lead_model.dart';

import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class LeadsApiException implements Exception {
  final String message;
  const LeadsApiException(this.message);
  @override
  String toString() => message;
}

class LeadsApiService {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  static Future<List<LeadModel>> getLeads(String token,
      {String? classification}) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/leads').replace(
        queryParameters: classification != null
            ? {'classification': classification}
            : null,
      );
      final response = await http.get(uri, headers: _headers(token));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = body['data'] as List<dynamic>;
        return list.map((e) => LeadModel.fromJson(_normalize(e))).toList();
      }
      _throwFromBody(response);
    } on SocketException {
      throw const LeadsApiException('Network error.');
    } on LeadsApiException {
      rethrow;
    } catch (_) {
      throw const LeadsApiException('Network error.');
    }
    return [];
  }

  static Future<LeadModel> createLead(
      String token, Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/leads'),
        headers: _headers(token),
        body: jsonEncode(data),
      );
      if (response.statusCode == 201) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return LeadModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const LeadsApiException('Network error.');
    } on LeadsApiException {
      rethrow;
    } catch (_) {
      throw const LeadsApiException('Network error.');
    }
    throw const LeadsApiException('Unexpected error.');
  }

  static Future<LeadModel> updateLead(
      String token, String id, Map<String, dynamic> data) async {
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/api/leads/$id'),
        headers: _headers(token),
        body: jsonEncode(data),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return LeadModel.fromJson(_normalize(body['data']));
      }
      _throwFromBody(response);
    } on SocketException {
      throw const LeadsApiException('Network error.');
    } on LeadsApiException {
      rethrow;
    } catch (_) {
      throw const LeadsApiException('Network error.');
    }
    throw const LeadsApiException('Unexpected error.');
  }

  static Future<void> deleteLead(String token, String id) async {
    try {
      final response = await http.delete(
        Uri.parse('$_baseUrl/api/leads/$id'),
        headers: _headers(token),
      );
      if (response.statusCode == 200) return;
      _throwFromBody(response);
    } on SocketException {
      throw const LeadsApiException('Network error.');
    } on LeadsApiException {
      rethrow;
    } catch (_) {
      throw const LeadsApiException('Network error.');
    }
  }

  static void _throwFromBody(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      throw LeadsApiException(body['message'] as String? ?? 'Request failed.');
    } catch (_) {
      throw LeadsApiException('Request failed (${response.statusCode}).');
    }
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic> doc) {
    final m = Map<String, dynamic>.from(doc);
    m['id'] = m['_id']?.toString() ?? m['id'] ?? '';
    return m;
  }
}
