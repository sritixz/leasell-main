import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../api_config.dart';
import '../secure_storage_service.dart';
import 'location_provider.dart';

// ─────────────────────────── Model ───────────────────────────

class RecommendedListing {
  final String id;
  final String classification; // 'availability' | 'requirement'
  final String propertyType;
  final String subType;
  final String configuration;
  final String dealType;
  final String location;
  final String displayTitle;
  final String displayPrice;
  final String displaySqft;
  final String contactName;
  final String contactPhone;
  final int budgetMin;
  final int budgetMax;
  final int bedrooms;
  final double size;
  final String sizeUnit;
  final DateTime createdAt;
  final String description;

  const RecommendedListing({
    required this.id,
    required this.classification,
    required this.propertyType,
    required this.subType,
    required this.configuration,
    required this.dealType,
    required this.location,
    required this.displayTitle,
    required this.displayPrice,
    required this.displaySqft,
    required this.contactName,
    required this.contactPhone,
    required this.budgetMin,
    required this.budgetMax,
    required this.bedrooms,
    required this.size,
    required this.sizeUnit,
    required this.createdAt,
    this.description = '',
  });

  factory RecommendedListing.fromJson(Map<String, dynamic> j) {
    return RecommendedListing(
      id: j['id']?.toString() ?? j['_id']?.toString() ?? '',
      classification: j['classification'] as String? ?? '',
      propertyType: j['propertyType'] as String? ?? '',
      subType: j['subType'] as String? ?? '',
      configuration: j['configuration'] as String? ?? '',
      dealType: j['dealType'] as String? ?? '',
      location: j['location'] as String? ?? '',
      displayTitle: j['displayTitle'] as String? ?? '',
      displayPrice: j['displayPrice'] as String? ?? '',
      displaySqft: j['displaySqft'] as String? ?? '',
      contactName: j['contactName'] as String? ?? '',
      contactPhone: j['contactPhone'] as String? ?? '',
      budgetMin: (j['budgetMin'] as num?)?.toInt() ?? 0,
      budgetMax: (j['budgetMax'] as num?)?.toInt() ?? 0,
      bedrooms: (j['bedrooms'] as num?)?.toInt() ?? 0,
      size: (j['size'] as num?)?.toDouble() ?? 0,
      sizeUnit: j['sizeUnit'] as String? ?? 'sqft',
      createdAt: j['createdAt'] != null
          ? DateTime.tryParse(j['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      description: j['description'] as String? ?? '',
    );
  }
}

// ─────────────────────────── State ───────────────────────────

class RecommendedListingsState {
  final List<RecommendedListing> listings;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int currentPage;
  final String? error;

  const RecommendedListingsState({
    this.listings = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.currentPage = 0,
    this.error,
  });

  RecommendedListingsState copyWith({
    List<RecommendedListing>? listings,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? currentPage,
    String? error,
    bool clearError = false,
  }) {
    return RecommendedListingsState(
      listings: listings ?? this.listings,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// ─────────────────────────── Notifier (Riverpod v3) ───────────────────────────

class RecommendedListingsNotifier
    extends Notifier<RecommendedListingsState> {
  static const int _pageSize = 25;

  // A fresh random seed is generated each time loadInitial() is called.
  // All pages within the same session share this seed so pagination stays
  // stable (no duplicate/missing cards), but the next refresh produces a
  // completely different ordering.
  int _sessionSeed = _newSeed();

  static int _newSeed() {
    // Use a large prime-ish range so the modulus distribution is well-spread
    // across MongoDB ObjectIds.
    return Random().nextInt(999983) + 10007; // range [10007, 1009990)
  }

  static Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  @override
  RecommendedListingsState build() {
    // Kick off the initial load after the first frame
    Future.microtask(loadInitial);
    return const RecommendedListingsState();
  }

  String _getCity() {
    final locationAsync = ref.read(locationProvider);
    return locationAsync.value?.city ?? '';
  }

  Future<void> loadInitial() async {
    if (state.isLoading) return;
    // New seed on every refresh so the feed looks different each time.
    _sessionSeed = _newSeed();
    state = state.copyWith(
      isLoading: true,
      listings: [],
      currentPage: 0,
      hasMore: true,
      clearError: true,
    );
    await _fetchPage(1);
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    await _fetchPage(state.currentPage + 1);
  }

  Future<void> _fetchPage(int page) async {
    try {
      final storage = SecureStorageService();
      final token = await storage.readToken();
      if (token == null) {
        state = state.copyWith(
          isLoading: false,
          isLoadingMore: false,
          hasMore: false,
        );
        return;
      }

      final city = _getCity();
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': _pageSize.toString(),
        'seed': _sessionSeed.toString(),
        if (city.isNotEmpty) 'city': city,
      };

      final uri = Uri.parse('$kBaseUrl/api/listings/recommended')
          .replace(queryParameters: queryParams);

      final response = await http
          .get(uri, headers: _headers(token))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (body['data'] as List<dynamic>? ?? [])
            .map((e) =>
                RecommendedListing.fromJson(e as Map<String, dynamic>))
            .toList();

        final pagination = body['pagination'] as Map<String, dynamic>?;
        final totalPages = (pagination?['pages'] as num?)?.toInt() ?? 1;
        final hasMore = page < totalPages;

        state = state.copyWith(
          listings: page == 1 ? list : [...state.listings, ...list],
          isLoading: false,
          isLoadingMore: false,
          hasMore: hasMore,
          currentPage: page,
        );
      } else {
        Map<String, dynamic>? body;
        try {
          body = jsonDecode(response.body) as Map<String, dynamic>?;
        } catch (_) {}
        final msg = body?['message'] as String? ?? 'Failed to load listings';
        state = state.copyWith(
          isLoading: false,
          isLoadingMore: false,
          error: msg,
        );
      }
    } on SocketException {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: 'No internet connection',
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: 'Something went wrong',
      );
    }
  }
}

// ─────────────────────────── Provider ───────────────────────────

final recommendedListingsProvider =
    NotifierProvider<RecommendedListingsNotifier, RecommendedListingsState>(
  RecommendedListingsNotifier.new,
);
