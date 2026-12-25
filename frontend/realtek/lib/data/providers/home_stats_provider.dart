import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../api_config.dart';
import '../secure_storage_service.dart';

// ─────────────────────────── Model ───────────────────────────

class HomeStats {
  /// Total matched leads for this user (from /api/matches).
  final int leadsCount;

  /// Count of user's own Availability listings.
  final int availabilitiesCount;

  /// Count of user's own Requirement listings.
  final int requirementsCount;

  /// Count of new matches (same as leadsCount for now).
  final int matchesCount;

  const HomeStats({
    this.leadsCount = 0,
    this.availabilitiesCount = 0,
    this.requirementsCount = 0,
    this.matchesCount = 0,
  });
}

// ─────────────────────────── Notifier ───────────────────────────

class HomeStatsNotifier extends AsyncNotifier<HomeStats> {
  late final SecureStorageService _secureStorage;

  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  @override
  FutureOr<HomeStats> build() async {
    _secureStorage = SecureStorageService();
    return _fetchStats();
  }

  Future<HomeStats> _fetchStats() async {
    final token = await _secureStorage.readToken();
    if (token == null) return const HomeStats();

    try {
      // Fetch listing stats and match count in parallel
      final results = await Future.wait([
        // GET /api/listings/stats — returns { availabilities, requirements } for THIS user
        http.get(
          Uri.parse('${kBaseUrl}/api/listings/stats'),
          headers: _headers(token),
        ),
        // GET /api/matches/stats — returns { total } for user's match count
        http.get(
          Uri.parse('${kBaseUrl}/api/matches/stats'),
          headers: _headers(token),
        ),
      ]);

      final statsRes = results[0] as http.Response;
      final matchStatsRes = results[1] as http.Response;

      int availabilitiesCount = 0;
      int requirementsCount = 0;
      int leadsCount = 0;

      // Parse listing stats
      if (statsRes.statusCode == 200) {
        final body = jsonDecode(statsRes.body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        availabilitiesCount = (data['availabilities'] as num?)?.toInt() ?? 0;
        requirementsCount = (data['requirements'] as num?)?.toInt() ?? 0;
      } else {
        // Fallback: fetch paginated listings and use totalCount from pagination
        final fallback = await Future.wait([
          http.get(
            Uri.parse('${kBaseUrl}/api/listings?classification=availability&limit=1&page=1'),
            headers: _headers(token),
          ),
          http.get(
            Uri.parse('${kBaseUrl}/api/listings?classification=requirement&limit=1&page=1'),
            headers: _headers(token),
          ),
        ]);
        final availRes = fallback[0] as http.Response;
        final reqRes = fallback[1] as http.Response;
        if (availRes.statusCode == 200) {
          final body = jsonDecode(availRes.body) as Map<String, dynamic>;
          final pagination = body['pagination'] as Map<String, dynamic>?;
          availabilitiesCount = (pagination?['total'] as num?)?.toInt() ?? 0;
        }
        if (reqRes.statusCode == 200) {
          final body = jsonDecode(reqRes.body) as Map<String, dynamic>;
          final pagination = body['pagination'] as Map<String, dynamic>?;
          requirementsCount = (pagination?['total'] as num?)?.toInt() ?? 0;
        }
      }

      // Parse match stats
      if (matchStatsRes.statusCode == 200) {
        final body = jsonDecode(matchStatsRes.body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        leadsCount = (data['total'] as num?)?.toInt() ?? 0;
      }

      return HomeStats(
        leadsCount: leadsCount,
        availabilitiesCount: availabilitiesCount,
        requirementsCount: requirementsCount,
        matchesCount: leadsCount, // Same as leadsCount
      );
    } on SocketException {
      return const HomeStats();
    } catch (e) {
      // Re-throw so the AsyncValue shows an error state instead of silently showing zeros
      rethrow;
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchStats());
  }

  void clear() => state = const AsyncValue.data(HomeStats());
}

// ─────────────────────────── Provider ───────────────────────────

final homeStatsProvider =
    AsyncNotifierProvider<HomeStatsNotifier, HomeStats>(
  () => HomeStatsNotifier(),
);
