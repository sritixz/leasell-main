import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class UserApiException implements Exception {
  final String message;
  const UserApiException(this.message);

  @override
  String toString() => message;
}

class UserApiService {
  static Future<Map<String, dynamic>> getProfile(String jwtToken) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/users/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $jwtToken',
        },
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return body['data'] as Map<String, dynamic>;
      } else {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw UserApiException(body['message'] as String? ?? 'Failed to fetch profile');
      }
    } on SocketException {
      throw const UserApiException('Network error. Please check your connection.');
    } on UserApiException {
      rethrow;
    } catch (e) {
      throw UserApiException('Unexpected error: $e');
    }
  }

  static Future<Map<String, dynamic>> updateProfile(
    String jwtToken,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.patch(
        Uri.parse('$_baseUrl/api/users/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $jwtToken',
        },
        body: jsonEncode(data),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return body['data'] as Map<String, dynamic>;
      } else {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw UserApiException(body['message'] as String? ?? 'Failed to update profile');
      }
    } on SocketException {
      throw const UserApiException('Network error. Please check your connection.');
    } on UserApiException {
      rethrow;
    } catch (e) {
      throw UserApiException('Unexpected error: $e');
    }
  }
}
