import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../watchlist_api_service.dart';
import '../models/watchlist_entry.dart';

// ─────────────────────────── API Service Provider ───────────────────────────

final watchlistApiServiceProvider = Provider<WatchlistApiService>((ref) {
  return WatchlistApiService();
});

// ─────────────────────────── Watchlist Count Notifier ───────────────────────────

class WatchlistCountNotifier extends Notifier<int> {
  @override
  int build() {
    _fetchCount();
    return 0;
  }

  Future<void> _fetchCount() async {
    try {
      final apiService = ref.read(watchlistApiServiceProvider);
      final count = await apiService.getWatchlistCount();
      state = count;
    } catch (e) {
      // Silent fail for count
      state = 0;
    }
  }

  Future<void> fetchCount() async {
    await _fetchCount();
  }

  void increment() {
    state = state + 1;
  }

  void decrement() {
    if (state > 0) state = state - 1;
  }
}

final watchlistCountProvider = NotifierProvider<WatchlistCountNotifier, int>(
  () => WatchlistCountNotifier(),
);

// ─────────────────────────── Watchlist Entries Notifier ───────────────────────────

class WatchlistEntriesNotifier extends AsyncNotifier<List<WatchlistEntry>> {
  int _currentPage = 1;
  bool _hasMore = true;
  String? _currentSource;
  String? _currentClassification;

  @override
  FutureOr<List<WatchlistEntry>> build() async {
    // Don't auto-fetch on build, return empty list
    // User can manually refresh if needed
    return [];
  }

  Future<List<WatchlistEntry>> _fetchWatchlist({
    String? source,
    String? classification,
    bool refresh = false,
  }) async {
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      _currentSource = source;
      _currentClassification = classification;
    }

    if (!_hasMore && !refresh) {
      return state.value ?? [];
    }

    try {
      final apiService = ref.read(watchlistApiServiceProvider);
      final response = await apiService.getWatchlist(
        page: _currentPage,
        limit: 20,
        source: source ?? _currentSource,
        classification: classification ?? _currentClassification,
      );

      final entries = (response['data'] as List)
          .map((json) => WatchlistEntry.fromJson(json))
          .toList();

      final pagination = response['pagination'];
      _hasMore = _currentPage < (pagination['pages'] ?? 1);
      _currentPage++;

      if (refresh || _currentPage == 2) {
        return entries;
      } else {
        final currentEntries = state.value ?? [];
        return [...currentEntries, ...entries];
      }
    } catch (e) {
      // If error, return empty list instead of throwing
      return [];
    }
  }

  Future<void> fetchWatchlist({
    String? source,
    String? classification,
    bool refresh = false,
  }) async {
    if (refresh) {
      state = const AsyncValue.loading();
    }
    state = await AsyncValue.guard(() => _fetchWatchlist(
          source: source,
          classification: classification,
          refresh: refresh,
        ));
  }

  Future<void> loadMore() async {
    if (_hasMore && !state.isLoading) {
      state = await AsyncValue.guard(() => _fetchWatchlist());
    }
  }

  Future<void> refresh() async {
    await fetchWatchlist(refresh: true);
    ref.read(watchlistCountProvider.notifier).fetchCount();
  }

  Future<void> removeEntry(String watchlistId) async {
    final apiService = ref.read(watchlistApiServiceProvider);
    await apiService.removeFromWatchlist(watchlistId);

    // Update local state
    final currentEntries = state.value ?? [];
    state = AsyncValue.data(
      currentEntries.where((entry) => entry.id != watchlistId).toList(),
    );

    // Update count
    ref.read(watchlistCountProvider.notifier).decrement();
  }
}

final watchlistEntriesProvider =
    AsyncNotifierProvider<WatchlistEntriesNotifier, List<WatchlistEntry>>(
  () => WatchlistEntriesNotifier(),
);

// ─────────────────────────── Check Watchlist Provider ───────────────────────────

final watchlistCheckProvider =
    FutureProvider.family<bool, Map<String, String>>((ref, params) async {
  final apiService = ref.read(watchlistApiServiceProvider);
  return await apiService.checkWatchlist(
    entryId: params['entryId']!,
    entryModel: params['entryModel']!,
  );
});

// ─────────────────────────── User Interests Provider ───────────────────────────

final userInterestsProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final apiService = ref.read(watchlistApiServiceProvider);
  return await apiService.getUserInterests();
});
