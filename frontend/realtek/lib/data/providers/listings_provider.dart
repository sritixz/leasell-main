import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../listings_api_service.dart';
import '../secure_storage_service.dart';

// ─────────────────────────── Notifier ───────────────────────────

class UserListingsNotifier extends AsyncNotifier<PaginatedListingsResponse> {
  late final SecureStorageService _secureStorage;

  @override
  FutureOr<PaginatedListingsResponse> build() async {
    _secureStorage = SecureStorageService();
    return _fetchListings();
  }

  Future<PaginatedListingsResponse> _fetchListings() async {
    final token = await _secureStorage.readToken();
    if (token == null) {
      return PaginatedListingsResponse(
        listings: [],
        currentPage: 1,
        totalPages: 0,
        totalCount: 0,
        hasMore: false,
      );
    }
    
    // Fetch both classifications to get accurate total count
    final availabilities = await ListingsApiService.getListings(
      token, 
      classification: 'availability',
      limit: 1,
      page: 1,
    );
    
    final requirements = await ListingsApiService.getListings(
      token,
      classification: 'requirement', 
      limit: 1,
      page: 1,
    );
    
    final totalCount = availabilities.totalCount + requirements.totalCount;
    
    return PaginatedListingsResponse(
      listings: [],
      currentPage: 1,
      totalPages: 1,
      totalCount: totalCount,
      hasMore: false,
    );
  }

  /// Loads listings from backend.
  Future<void> loadListings() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchListings());
  }

  /// Clears local listings (use on logout).
  void clear() {
    state = AsyncValue.data(
      PaginatedListingsResponse(
        listings: [],
        currentPage: 1,
        totalPages: 0,
        totalCount: 0,
        hasMore: false,
      ),
    );
  }
}

// ─────────────────────────── Provider ───────────────────────────

final userListingsProvider =
    AsyncNotifierProvider<UserListingsNotifier, PaginatedListingsResponse>(
  () => UserListingsNotifier(),
);
