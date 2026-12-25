import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/providers/location_provider.dart';
import '../../../data/providers/user_profile_provider.dart';
import '../../../data/providers/home_stats_provider.dart';
import '../../../data/providers/recommended_listings_provider.dart';
import '../../../data/providers/sponsored_listings_provider.dart';
import '../../../data/secure_storage_service.dart';
import '../../../data/billing_api_service.dart';
import '../../../utils/app_colors.dart';
import '../../widgets/import_status_banner.dart';
import '../../widgets/save_to_watchlist_button.dart';
import '../profile/profile_screen.dart';
import '../listing_detail_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int selectedIndex = 0;
  final ScrollController _scrollController = ScrollController();
  // Track which sponsored listing IDs have already had an impression fired
  final Set<String> _impressedIds = {};
  SubscriptionModel? _currentSub;

  // Filter & sort state for recommended feed
  final String _sortOrder = 'newest'; // 'newest' | 'oldest'
  double? _filterSizeMin;
  double? _filterSizeMax;
  double? _filterBudgetMin;
  double? _filterBudgetMax;
  String _filterLocation = '';

  int get _activeFilterCount {
    int count = 0;
    if (_filterSizeMin != null || _filterSizeMax != null) count++;
    if (_filterBudgetMin != null || _filterBudgetMax != null) count++;
    if (_filterLocation.isNotEmpty) count++;
    return count;
  }

  List<RecommendedListing> _applyFiltersAndSort(List<RecommendedListing> source) {
    var result = source.where((l) {
      // Location filter (case-insensitive substring)
      if (_filterLocation.isNotEmpty &&
          !l.location.toLowerCase().contains(_filterLocation.toLowerCase())) {
        return false;
      }
      // Size filter
      if (_filterSizeMin != null && l.size < _filterSizeMin!) {
        return false;
      }
      if (_filterSizeMax != null && l.size > _filterSizeMax!) {
        return false;
      }
      // Budget filter
      if (_filterBudgetMin != null) {
        final listingMax = l.budgetMax > 0 ? l.budgetMax : l.budgetMin;
        if (listingMax < _filterBudgetMin!) return false;
      }
      if (_filterBudgetMax != null) {
        if (l.budgetMin > _filterBudgetMax!) return false;
      }
      return true;
    }).toList();

    result.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;
      return _sortOrder == 'newest'
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    });

    return result;
  }

  Widget _buildFilters() {
    final hasFilters = _activeFilterCount > 0;
    return Row(
      children: [
        // Filters chip with active badge
        GestureDetector(
          onTap: _showFilterSheet,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasFilters ? AppColors.primaryBlue : Colors.grey.shade300,
                width: hasFilters ? 1.5 : 1,
              ),
              color: hasFilters ? AppColors.primaryBlue.withOpacity(0.06) : Colors.white,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.filter_list,
                    size: 18,
                    color: hasFilters ? AppColors.primaryBlue : AppColors.dark),
                const SizedBox(width: 6),
                Text(
                  hasFilters ? 'Filters ($_activeFilterCount)' : 'Filters',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: hasFilters ? AppColors.primaryBlue : AppColors.dark,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Clear filters button
        if (hasFilters) ...[
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => setState(() {
              _filterSizeMin = null;
              _filterSizeMax = null;
              _filterBudgetMin = null;
              _filterBudgetMax = null;
              _filterLocation = '';
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
                color: Colors.red.shade50,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.close, size: 16, color: Colors.red.shade600),
                  const SizedBox(width: 4),
                  Text(
                    'Clear',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }



  void _showFilterSheet() {
    double? tempSizeMin = _filterSizeMin;
    double? tempSizeMax = _filterSizeMax;
    double? tempBudgetMin = _filterBudgetMin;
    double? tempBudgetMax = _filterBudgetMax;
    String tempLocation = _filterLocation;

    final locationController = TextEditingController(text: _filterLocation);
    final sizeMinController = TextEditingController(text: tempSizeMin != null ? tempSizeMin.toInt().toString() : '');
    final sizeMaxController = TextEditingController(text: tempSizeMax != null ? tempSizeMax.toInt().toString() : '');
    final budgetMinController = TextEditingController(text: tempBudgetMin != null ? tempBudgetMin.toInt().toString() : '');
    final budgetMaxController = TextEditingController(text: tempBudgetMax != null ? tempBudgetMax.toInt().toString() : '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('Filters', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setSheetState(() {
                        tempSizeMin = null;
                        tempSizeMax = null;
                        tempBudgetMin = null;
                        tempBudgetMax = null;
                        tempLocation = '';
                        locationController.clear();
                        sizeMinController.clear();
                        sizeMaxController.clear();
                        budgetMinController.clear();
                        budgetMaxController.clear();
                      });
                    },
                    child: Text('Reset', style: GoogleFonts.inter(color: Colors.red)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Text('Location', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: locationController,
                onChanged: (v) => tempLocation = v,
                decoration: InputDecoration(
                  hintText: 'e.g. Mumbai, Bandra',
                  hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
                  prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('Size (sq ft)', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: sizeMinController,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => tempSizeMin = double.tryParse(v),
                      decoration: InputDecoration(
                        hintText: 'Min Size',
                        hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: sizeMaxController,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => tempSizeMax = double.tryParse(v),
                      decoration: InputDecoration(
                        hintText: 'Max Size',
                        hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text('Budget (INR)', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: budgetMinController,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => tempBudgetMin = double.tryParse(v),
                      decoration: InputDecoration(
                        hintText: 'From',
                        hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: budgetMaxController,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => tempBudgetMax = double.tryParse(v),
                      decoration: InputDecoration(
                        hintText: 'To',
                        hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _filterSizeMin = tempSizeMin;
                      _filterSizeMax = tempSizeMax;
                      _filterBudgetMin = tempBudgetMin;
                      _filterBudgetMax = tempBudgetMax;
                      _filterLocation = tempLocation.trim();
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text('Apply Filters',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }



  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSubscription();
  }

  Future<void> _loadSubscription() async {
    try {
      final token = await SecureStorageService().readToken();
      if (token != null && token.isNotEmpty) {
        final sub = await BillingApiService.getSubscription(token);
        if (mounted) setState(() => _currentSub = sub);
      }
    } catch (_) {
      // Default to free if fetch fails
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent * 0.8) {
      // Load more when user scrolls to 80% of the content
      ref.read(recommendedListingsProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final locationAsync = ref.watch(locationProvider);
    final location = locationAsync.value;
    final locationLabel = location?.displayLabel ?? 'Mumbai';
    final statsAsync = ref.watch(homeStatsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      
      // ---------------------- DRAWER ----------------------
      drawer: Drawer(
        width: MediaQuery.of(context).size.width * 0.72,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(24),
            bottomRight: Radius.circular(24),
          ),
        ),
        child: Column(
          children: [
            // ---- Profile Header ----
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.secondaryBlue,
                    const Color(0xFF0A3FCC),
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Avatar with ring
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.6),
                        width: 2.5,
                      ),
                    ),
                    child: profileAsync.value?.avatarUrl.isNotEmpty == true
                        ? CircleAvatar(
                            radius: 36,
                            backgroundImage: NetworkImage(
                                profileAsync.value!.avatarUrl),
                          )
                        : CircleAvatar(
                            radius: 36,
                            backgroundColor: Colors.white.withOpacity(0.2),
                            child: Text(
                              _getInitials(profileAsync.value?.fullName),
                              style: GoogleFonts.inter(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    profileAsync.value?.fullName ?? 'User',
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    profileAsync.value?.email ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withOpacity(0.8),
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (profileAsync.value?.phone.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone_outlined, size: 13, color: Colors.white.withOpacity(0.7)),
                        const SizedBox(width: 4),
                        Text(
                          profileAsync.value!.phone,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Current plan badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _currentSub?.plan == 'free' || _currentSub == null
                              ? Icons.star_outline_rounded
                              : Icons.workspace_premium_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _getPlanDisplayName(_currentSub?.plan),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ---- Menu Items ----
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _drawerMenuItem(
                      icon: Icons.person_outline_rounded,
                      label: 'Profile',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ProfileScreen()),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    _drawerMenuItem(
                      icon: Icons.notifications_outlined,
                      label: 'Notifications',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/notification');
                      },
                    ),
                    const SizedBox(height: 4),
                    _drawerMenuItem(
                      icon: Icons.workspace_premium_outlined,
                      label: 'Premium Plans',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/pricing');
                      },
                    ),

                    const Spacer(),

                    // Divider
                    Divider(color: const Color(0xFFE5E7EB), thickness: 1),
                    const SizedBox(height: 4),

                    // Logout
                    _drawerMenuItem(
                      icon: Icons.logout_rounded,
                      label: 'Logout',
                      iconColor: const Color(0xFFDC2626),
                      labelColor: const Color(0xFFDC2626),
                      onTap: () async {
                        // Clear all user-specific providers
                        ref.read(userProfileProvider.notifier).clear();
                        ref.read(homeStatsProvider.notifier).clear();
                        // Do NOT invalidate recommendedListingsProvider here —
                        // invalidating before the token is deleted causes an
                        // immediate rebuild with no token → empty state that
                        // persists into the next login session.
                        ref.invalidate(sponsoredListingsProvider);
                        await SecureStorageService().deleteToken();
                        if (context.mounted) {
                          Navigator.pushNamedAndRemoveUntil(
                              context, '/signIn', (route) => false);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),

      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFEEF2FF), // soft indigo-white
              Color(0xFFF0FDF4), // soft mint-white
              Color(0xFFFDF4FF), // soft lavender-white
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              // Top non-sticky part
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildTopRow(profileAsync, locationLabel),
                    const SizedBox(height: 16),
                    _buildSearchBar(),
                    const SizedBox(height: 16),
                    const ImportStatusBanner(),
                    const SizedBox(height: 16),
                    _buildStatsRow(statsAsync),
                    const SizedBox(height: 16),
                    _buildBrookerhoodBlock(),
                    const SizedBox(height: 16),
                  ]),
                ),
              ),

              // Sticky glassmorphic Recommended header + filters row
              SliverPersistentHeader(
                pinned: true,
                delegate: _StickyHeaderDelegate(
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        color: Colors.white.withOpacity(0.85),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const Text('🔥', style: TextStyle(fontSize: 20)),
                                const SizedBox(width: 6),
                                Text(
                                  "Recommended For You",
                                  style: GoogleFonts.inter(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1A1A1A),
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildFilters(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Filtered property listings feed
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: Consumer(
                    builder: (context, ref, child) {
                      final recommended = ref.watch(recommendedListingsProvider);
                      final sponsoredAsync = ref.watch(sponsoredListingsProvider);
                      final sponsored = sponsoredAsync.value ?? [];

                      if (recommended.isLoading && recommended.listings.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (recommended.error != null && recommended.listings.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.wifi_off_outlined, size: 40, color: Colors.grey[400]),
                                const SizedBox(height: 8),
                                Text(
                                  recommended.error!,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: const Color(0xFF888888),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      // Apply sorting and filtering in memory
                      final filteredListings = _applyFiltersAndSort(recommended.listings);

                      if (filteredListings.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              'No listings match your criteria.',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: const Color(0xFF888888),
                              ),
                            ),
                          ),
                        );
                      }

                      // ── Build interleaved list ──
                      // Insert one sponsored card after every 4 normal cards,
                      // cycling through the sponsored list.
                      // Also insert one at position 0 if sponsored listings exist.
                      const int insertEvery = 4;
                      final items = <Widget>[];
                      int sponsoredIndex = 0;

                      // Insert first sponsored card at the very top of the feed
                      if (sponsored.isNotEmpty) {
                        items.add(_buildSponsoredCard(
                            sponsored[sponsoredIndex % sponsored.length]));
                        sponsoredIndex++;
                      }

                      for (int i = 0; i < filteredListings.length; i++) {
                        items.add(_buildRecommendedCard(filteredListings[i]));

                        // After every `insertEvery` normal cards, inject a sponsored card
                        if (sponsored.isNotEmpty &&
                            (i + 1) % insertEvery == 0) {
                          items.add(_buildSponsoredCard(
                              sponsored[sponsoredIndex % sponsored.length]));
                          sponsoredIndex++;
                        }
                      }

                      return Column(
                        children: [
                          ...items,
                          // Loading indicator for pagination
                          if (recommended.isLoadingMore)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          // End of list indicator
                          if (!recommended.hasMore && filteredListings.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                'You\'ve reached the end',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFF888888),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 60),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============================================================
  //                         WIDGETS
  // =============================================================

  Widget _buildTopRow(AsyncValue<UserProfile?> profileAsync, String locationLabel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Left: Profile pic + Logo + Tagline
        Row(
          children: [
            Builder(
              builder: (context) => GestureDetector(
                onTap: () {
                  Scaffold.of(context).openDrawer();
                },
                child: profileAsync.value?.avatarUrl.isNotEmpty == true
                    ? CircleAvatar(
                        radius: 22,
                        backgroundImage: NetworkImage(
                            profileAsync.value!.avatarUrl),
                      )
                    : CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.secondaryBlue,
                        child: Text(
                          _getInitials(profileAsync.value?.fullName),
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LeaSell',
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.secondaryBlue,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'By Brokers. For Brokers.',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF666666),
                  ),
                ),
              ],
            ),
          ],
        ),

        // Right: Location pill
        GestureDetector(
          onTap: () {
            Navigator.pushNamed(context, '/locationDetection',
                arguments: true);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0FE),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.secondaryBlue.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.location_on,
                  color: AppColors.secondaryBlue,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  locationLabel,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryBlue,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.secondaryBlue,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, '/searchScreen');
      },
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: Color(0xFF999999), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Find your next property",
                style: GoogleFonts.inter(
                  color: const Color(0xFF999999),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(AsyncValue<HomeStats> statsAsync) {
    return statsAsync.when(
      data: (stats) => Row(
        children: [
          Expanded(
            child: _statCard(
              stats.leadsCount.toString(),
              "My Leads",
              Icons.people_outline,
              AppColors.secondaryBlue,
              () {
                Navigator.pushReplacementNamed(
                  context,
                  '/navigation',
                  arguments: {'initialIndex': 2},
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _statCard(
              stats.availabilitiesCount.toString(),
              "Availabilities",
              Icons.home_work_outlined,
              AppColors.secondaryBlue,
              () {
                Navigator.pushReplacementNamed(
                  context,
                  '/navigation',
                  arguments: {'initialIndex': 1},
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _statCard(
              stats.requirementsCount.toString(),
              "Requirements",
              Icons.search_outlined,
              AppColors.secondaryBlue,
              () {
                Navigator.pushReplacementNamed(
                  context,
                  '/navigation',
                  arguments: {'initialIndex': 1},
                );
              },
            ),
          ),
        ],
      ),
      loading: () => Row(
        children: [
          Expanded(child: _statCard("0", "My Leads", Icons.people_outline, AppColors.secondaryBlue, () {})),
          const SizedBox(width: 12),
          Expanded(child: _statCard("0", "Availabilities", Icons.home_work_outlined, AppColors.secondaryBlue, () {})),
          const SizedBox(width: 12),
          Expanded(child: _statCard("0", "Requirements", Icons.search_outlined, AppColors.secondaryBlue, () {})),
        ],
      ),
      error: (_, __) => Row(
        children: [
          Expanded(child: _statCard("0", "My Leads", Icons.people_outline, AppColors.secondaryBlue, () {})),
          const SizedBox(width: 12),
          Expanded(child: _statCard("0", "Availabilities", Icons.home_work_outlined, AppColors.secondaryBlue, () {})),
          const SizedBox(width: 12),
          Expanded(child: _statCard("0", "Requirements", Icons.search_outlined, AppColors.secondaryBlue, () {})),
        ],
      ),
    );
  }

  Widget _buildBrookerhoodBlock() {
    return GestureDetector(
      onTap: () {
        Navigator.pushReplacementNamed(
          context,
          '/navigation',
          arguments: {'initialIndex': 4},
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E7D32).withOpacity(0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Left: text + avatar strip
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Brokerhood',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'See brokers your exports brought in',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.75),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Avatar strip with "Your network" label beside it
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Overlapping avatar circles using Stack
                      SizedBox(
                        width: 4 * 24.0 + 10, // 4 avatars × 24px + last one's full width
                        height: 32,
                        child: Stack(
                          children: [
                            for (int i = 0; i < 4; i++)
                              Positioned(
                                left: i * 20.0,
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                    color: Colors.white.withOpacity(0.15),
                                  ),
                                  child: ClipOval(
                                    child: Image.network(
                                      'https://i.pravatar.cc/64?img=${i + 10}',
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: Colors.white.withOpacity(0.2),
                                        child: Icon(
                                          Icons.person,
                                          size: 18,
                                          color: Colors.white.withOpacity(0.8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Your network',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.85),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Right: arrow
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.chevron_right, color: Colors.white, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── Recommended card ────────────────────────────

  Widget _buildRecommendedCard(RecommendedListing listing) {
    final isAvailability = listing.classification == 'availability';
    final accentColor = isAvailability ? const Color(0xFF16A34A) : const Color(0xFFEA580C);
    
    final title = listing.displayTitle.isNotEmpty
        ? listing.displayTitle
        : [
            if (listing.configuration.isNotEmpty) listing.configuration,
            listing.propertyType,
          ].where((s) => s.isNotEmpty).join(' ');
    
    final price = listing.displayPrice.isNotEmpty
        ? listing.displayPrice
        : listing.budgetMin > 0
            ? '₹${_formatBudget(listing.budgetMin)}'
            : '—';
    
    final dealTypeDisplay = listing.dealType.isNotEmpty ? listing.dealType : '—';
    
    // Format date
    final dateStr = _formatDate(listing.createdAt);
    
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ListingDetailScreen(
              listingId: listing.id,
              classification: listing.classification,
              displayTitle: listing.displayTitle,
              displayPrice: listing.displayPrice,
              location: listing.location,
              propertyType: listing.propertyType,
              subType: listing.subType,
              configuration: listing.configuration,
              dealType: listing.dealType,
              size: listing.size,
              sizeUnit: listing.sizeUnit,
              bedrooms: listing.bedrooms,
              budgetMin: listing.budgetMin.toDouble(),
              budgetMax: listing.budgetMax.toDouble(),
              contactName: listing.contactName,
              contactPhone: listing.contactPhone,
              source: 'feed',
              createdAt: listing.createdAt,
              description: listing.description,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left accent bar
                Container(width: 5, color: accentColor),
                
                // Card content
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top row: Classification badge + Date
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: accentColor.withOpacity(0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isAvailability ? Icons.home : Icons.search,
                                    size: 13,
                                    color: accentColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isAvailability ? 'AVAILABILITY' : 'REQUIREMENT',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: accentColor,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            if (listing.id.isNotEmpty)
                              SaveToWatchlistButton(
                                entryId: listing.id,
                                entryModel: 'Listing',
                                source: 'feed',
                                isCompact: true,
                                ownerPhone: listing.contactPhone,
                              ),
                          ],
                        ),
                        
                        const SizedBox(height: 10),
                        
                        // Title
                        Text(
                          '🏠 $title',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1A1A1A),
                            letterSpacing: -0.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        
                        const SizedBox(height: 8),
                        
                        // Location
                        Row(
                          children: [
                            const Text('📍', style: TextStyle(fontSize: 14)),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                listing.location,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF6B7280),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 10),
                        
                        // Detail chips row
                        Row(
                          children: [
                            // Deal type chip
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('🏠', style: TextStyle(fontSize: 13)),
                                  const SizedBox(width: 3),
                                  Text(
                                    dealTypeDisplay,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF374151),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            const SizedBox(width: 6),
                            
                            // Price chip
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('💰', style: TextStyle(fontSize: 13)),
                                  const SizedBox(width: 3),
                                  Text(
                                    price,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF374151),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            const Spacer(),
                            
                            // Confidence chip (dark)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F2937),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('⭐', style: TextStyle(fontSize: 13)),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Conf: 90%',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 12),
                        
                        // Divider
                        Container(
                          height: 1,
                          color: const Color(0xFFF3F4F6),
                        ),
                        
                        const SizedBox(height: 10),
                        
                        // Date at bottom
                        Row(
                          children: [
                            Text(
                              dateStr,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Sponsored / Premium listing card ──────────────────────────────────────
  Widget _buildSponsoredCard(SponsoredListing listing) {
    // Sponsor type → accent colour
    final Color accentColor = listing.sponsorType == 'featured'
        ? const Color(0xFFF59E0B)
        : listing.sponsorType == 'sponsored'
            ? const Color(0xFF10B981)
            : const Color(0xFF6366F1); // premium (default)

    // Track impression once per listing per session
    if (listing.id.isNotEmpty && !_impressedIds.contains(listing.id)) {
      _impressedIds.add(listing.id);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(sponsoredListingsProvider.notifier).trackImpression(listing.id);
      });
    }

    final bool isContact =
        listing.ctaAction == 'phone' || listing.ctaAction == 'whatsapp';
    final (contactName, contactPhone) = listing.contactInfo;

    // Show contact bottom sheet for contact mode
    void showContactSheet() {
      // Resolve display name — fall back to "Contact" if blank
      final displayName = contactName.isNotEmpty ? contactName : 'Contact';

      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (_) => SafeArea(
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),

                // Avatar circle
                Container(
                  width: 64, height: 64,
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person_outline, size: 32, color: accentColor),
                ),
                const SizedBox(height: 12),

                // Name (always shown — fallback to "Contact")
                Text(
                  displayName,
                  style: GoogleFonts.inter(
                    fontSize: 18, fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 4),

                // Phone number
                Text(
                  contactPhone,
                  style: GoogleFonts.inter(
                    fontSize: 14, fontWeight: FontWeight.w500,
                    color: const Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 6),

                // Listing title as context
                Text(
                  listing.title,
                  style: GoogleFonts.inter(
                    fontSize: 12, color: const Color(0xFF9CA3AF),
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 24),

                // Action buttons
                Row(
                  children: [
                    // Call
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          final uri = Uri.parse('tel:$contactPhone');
                          if (await canLaunchUrl(uri)) await launchUrl(uri);
                        },
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: Text(
                          'Call',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // WhatsApp
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          final clean = contactPhone.replaceAll(RegExp(r'[^\d]'), '');
                          
                          final profileAsync = ref.read(userProfileProvider);
                          final userName = profileAsync.value?.fullName ?? '';

                          final buffer = StringBuffer();
                          buffer.writeln("Hi.");
                          buffer.writeln("I came across your Premium Listing in LeaSell.");
                          buffer.writeln("");
                          buffer.writeln("Listing Details:");
                          buffer.writeln("- Title: ${listing.title}");
                          buffer.writeln("- Info: ${listing.subtitle}");
                          buffer.writeln("");
                          buffer.writeln("Is this still available?");
                          buffer.writeln("");
                          buffer.writeln("Regards,");
                          buffer.write(userName.isNotEmpty ? userName : "Broker");

                          final encodedMessage = Uri.encodeComponent(buffer.toString());
                          final uri = Uri.parse('https://wa.me/$clean?text=$encodedMessage');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                        icon: const Icon(Icons.chat_outlined, size: 18),
                        label: Text(
                          'WhatsApp',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
      );
    }

    Future<void> handleCta() async {
      // Track click — fire and forget
      ref.read(sponsoredListingsProvider.notifier).trackClick(listing.id);

      if (isContact) {
        // Show bottom sheet with Call + WhatsApp options
        showContactSheet();
      } else if (listing.ctaAction == 'url' && listing.ctaValue.isNotEmpty) {
        final uri = Uri.tryParse(listing.ctaValue);
        if (uri != null && await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withOpacity(0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image banner ──
            if (listing.imageUrl.isNotEmpty)
              Stack(
                children: [
                  Image.network(
                    listing.imageUrl,
                    width: double.infinity,
                    height: 160,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 160,
                      color: accentColor.withOpacity(0.08),
                      child: Center(
                        child: Icon(Icons.image_not_supported_outlined,
                            color: accentColor.withOpacity(0.4), size: 40),
                      ),
                    ),
                  ),
                  // Gradient overlay
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.45),
                          ],
                          stops: const [0.5, 1.0],
                        ),
                      ),
                    ),
                  ),
                  // Sponsored badge — top-left
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: accentColor.withOpacity(0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('⭐', style: TextStyle(fontSize: 11)),
                          const SizedBox(width: 4),
                          Text(
                            listing.sponsorType.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

            // ── Content ──
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    listing.title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A1A),
                      letterSpacing: -0.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Subtitle
                  Text(
                    listing.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF6B7280),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 12),

                  // Contact preview row — shown when contact mode has a phone number
                  if (isContact && contactPhone.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFFE5E7EB), width: 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36, height: 36,
                            decoration: BoxDecoration(
                              color: accentColor.withOpacity(0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.person_outline,
                                size: 18, color: accentColor),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (contactName.isNotEmpty)
                                  Text(
                                    contactName,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1A1A1A),
                                    ),
                                  ),
                                Text(
                                  contactPhone,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Tap hint
                          Icon(Icons.chevron_right,
                              color: accentColor, size: 20),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // CTA button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: handleCta,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        listing.ctaText,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getInitials(String? fullName) {
    if (fullName == null || fullName.trim().isEmpty) return '?';
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length.clamp(1, 2)).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  String _formatBudget(int amount) {
    if (amount >= 10000000) {
      final cr = amount / 10000000;
      return '${cr % 1 == 0 ? cr.toInt() : cr.toStringAsFixed(1)} Cr';
    } else if (amount >= 100000) {
      final l = amount / 100000;
      return '${l % 1 == 0 ? l.toInt() : l.toStringAsFixed(1)} L';
    } else if (amount >= 1000) {
      final k = amount / 1000;
      return '${k % 1 == 0 ? k.toInt() : k.toStringAsFixed(1)} K';
    }
    return amount.toString();
  }

  String _getPlanDisplayName(String? planId) {
    switch (planId) {
      case 'premium_999':
        return 'Premium Basic';
      case 'premium_1999':
        return 'Premium Pro';
      case 'free':
      case null:
      default:
        return 'Free Plan';
    }
  }

  Widget _drawerMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color iconColor = const Color(0xFF374151),
    Color labelColor = const Color(0xFF1A1A1A),
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconColor == const Color(0xFFDC2626)
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFF0F4FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 14),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: labelColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(String value, String title, IconData icon, Color iconColor, VoidCallback onTap) {
    // Derive a soft tinted background from the icon color
    final bgColor = Color.alphaBlend(iconColor.withOpacity(0.07), Colors.white);
    final borderColor = iconColor.withOpacity(0.18);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.92),
              bgColor,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: iconColor.withOpacity(0.10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.white.withOpacity(0.8),
              blurRadius: 4,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 22, color: iconColor),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1A1A1A),
                letterSpacing: -1,
                height: 1,
              ),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _propertyCard({
    required String title,
    required String location,
    required String price,
    required String size,
    required String match,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE0E0E0), width: 1.5),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1A1A1A),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _matchBadge(match),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      size: 15,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF666666),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.currency_rupee,
                      size: 15,
                      color: Color(0xFF1A1A1A),
                    ),
                    Text(
                      price,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.square_foot,
                      size: 15,
                      color: Color(0xFF666666),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      size,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF666666),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _matchBadge(String percent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFF10B981).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star, size: 14, color: Color(0xFF059669)),
          const SizedBox(width: 4),
          Text(
            percent,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF059669),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _StickyHeaderDelegate({required this.child});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  double get maxExtent => 96.0;

  @override
  double get minExtent => 96.0;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return child != oldDelegate.child;
  }
}


