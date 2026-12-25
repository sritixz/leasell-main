import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import '../secure_storage_service.dart';

// ─── Keys ────────────────────────────────────────────────────────────────────
const _kLastSeenLeads     = 'badge_last_seen_leads';
const _kLastSeenWatchlist = 'badge_last_seen_watchlist';

// ─── Model ───────────────────────────────────────────────────────────────────
class BadgeCounts {
  final int leads;
  final int watchlist;
  const BadgeCounts({this.leads = 0, this.watchlist = 0});
  BadgeCounts copyWith({int? leads, int? watchlist}) =>
      BadgeCounts(leads: leads ?? this.leads, watchlist: watchlist ?? this.watchlist);
}

// ─── Notifier ────────────────────────────────────────────────────────────────
class BadgeNotifier extends Notifier<BadgeCounts> {
  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  @override
  BadgeCounts build() {
    Future.microtask(_refresh);
    return const BadgeCounts();
  }

  Future<void> _refresh() async {
    final token = await SecureStorageService().readToken();
    if (token == null) return;

    final prefs = await SharedPreferences.getInstance();
    final lastSeenLeads     = prefs.getInt(_kLastSeenLeads)     ?? 0;
    final lastSeenWatchlist = prefs.getInt(_kLastSeenWatchlist) ?? 0;

    try {
      // Fetch leads unviewed count + watchlist count in parallel
      final results = await Future.wait([
        http.get(Uri.parse('$kBaseUrl/api/matches/stats'),
            headers: _headers(token)),
        http.get(Uri.parse('$kBaseUrl/api/watchlist/count'),
            headers: _headers(token)),
      ]);

      int currentLeads     = 0;
      int currentWatchlist = 0;

      // Parse leads unviewed
      if (results[0].statusCode == 200) {
        final body = jsonDecode(results[0].body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        currentLeads = (data['unviewed'] as num?)?.toInt() ?? 0;
      }

      // Parse watchlist count — response: { success, data: { count } }
      if (results[1].statusCode == 200) {
        final body = jsonDecode(results[1].body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        currentWatchlist = (data['count'] as num?)?.toInt() ?? 0;
      }

      // Badge = how many new since last visit
      final leadsBadge     = (currentLeads     - lastSeenLeads).clamp(0, 99);
      final watchlistBadge = (currentWatchlist - lastSeenWatchlist).clamp(0, 99);

      state = BadgeCounts(leads: leadsBadge, watchlist: watchlistBadge);
    } catch (e) {
      debugPrint('[Badge] refresh error: $e');
    }
  }

  /// Call when user navigates to the Leads tab — clears the leads badge
  Future<void> clearLeads() async {
    if (state.leads == 0) return;
    // Clear badge immediately (optimistic) — don't wait for network
    state = state.copyWith(leads: 0);

    final token = await SecureStorageService().readToken();
    if (token == null) return;

    try {
      final res = await http.get(Uri.parse('$kBaseUrl/api/matches/stats'),
          headers: _headers(token));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        final current = (data['unviewed'] as num?)?.toInt() ?? 0;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_kLastSeenLeads, current);
      }
    } catch (_) {}
  }

  /// Call when user navigates to the Watchlist tab — clears the watchlist badge
  Future<void> clearWatchlist() async {
    if (state.watchlist == 0) return;
    // Clear badge immediately (optimistic) — don't wait for network
    state = state.copyWith(watchlist: 0);

    final token = await SecureStorageService().readToken();
    if (token == null) return;

    try {
      final res = await http.get(Uri.parse('$kBaseUrl/api/watchlist/count'),
          headers: _headers(token));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>? ?? {};
        final current = (data['count'] as num?)?.toInt() ?? 0;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_kLastSeenWatchlist, current);
      }
    } catch (_) {}
  }

  /// Force a full refresh (e.g. on app resume)
  Future<void> refresh() => _refresh();
}

// ─── Provider ────────────────────────────────────────────────────────────────
final badgeProvider = NotifierProvider<BadgeNotifier, BadgeCounts>(
  BadgeNotifier.new,
);
