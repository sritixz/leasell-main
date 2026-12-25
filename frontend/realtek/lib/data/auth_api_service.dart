import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';

const String _baseUrl = kBaseUrl;

class AuthApiException implements Exception {
  final String message;
  const AuthApiException(this.message);

  @override
  String toString() => message;
}

class AuthResponse {
  final String token;
  final bool isRegistered;

  const AuthResponse({required this.token, required this.isRegistered});

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      token: json['token'] as String,
      isRegistered: json['isRegistered'] as bool,
    );
  }
}

class AuthApiService {
  /// Registers a user using email and password
  Future<AuthResponse> signUp(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

      if (response.statusCode == 200) {
        return AuthResponse.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      } else if (response.statusCode == 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw AuthApiException(
            body['message'] as String? ?? 'Invalid request.');
      } else {
        throw const AuthApiException('Registration failed. Please try again.');
      }
    } on SocketException {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    } on AuthApiException {
      rethrow;
    } catch (_) {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    }
  }

  /// Registers a user with complete profile data
  Future<AuthResponse> signUpComplete({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String rera,
    String? secondaryPhone,
    required String address,
    String? website,
    String? avatarUrl,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/register-complete'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'fullName': fullName,
          'phone': phone,
          'rera': rera,
          'secondaryPhone': secondaryPhone ?? '',
          'address': address,
          'website': website ?? '',
          'avatarUrl': avatarUrl ?? '',
        }),
      );

      if (response.statusCode == 200) {
        return AuthResponse.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      } else if (response.statusCode == 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw AuthApiException(
            body['message'] as String? ?? 'Invalid request.');
      } else {
        throw const AuthApiException('Registration failed. Please try again.');
      }
    } on SocketException {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    } on AuthApiException {
      rethrow;
    } catch (_) {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    }
  }

  /// Logs in a user using email and password
  Future<AuthResponse> signIn(String email, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

      if (response.statusCode == 200) {
        return AuthResponse.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      } else if (response.statusCode == 400 || response.statusCode == 401) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw AuthApiException(
            body['message'] as String? ?? 'Invalid credentials.');
      } else {
        throw const AuthApiException('Login failed. Please try again.');
      }
    } on SocketException {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    } on AuthApiException {
      rethrow;
    } catch (_) {
      throw const AuthApiException(
          'Network error. Please check your connection.');
    }
  }
}
