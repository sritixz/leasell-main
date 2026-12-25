import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/matches_api_service.dart';
import '../../../data/listings_api_service.dart';
import '../../../data/secure_storage_service.dart';
import '../../../models/match_model.dart';
import '../../../models/listing_model.dart';
import '../../../utils/app_colors.dart';
import 'lead_card_widget.dart';

class LeadsScreen extends ConsumerStatefulWidget {
  /// When non-null, only matches whose sourceId equals this value are shown.
  final String? filterListingId;

  /// Initial tab index: 0 = Availabilities, 1 = Requirements.
  /// When navigating from a listing card:
  ///   - requirement listing → open Availabilities tab (0) — showing who has what you need
  ///   - availability listing → open Requirements tab (1)  — showing who is looking for what you have
  final int initialTabIndex;

  const LeadsScreen({super.key, this.filterListingId, this.initialTabIndex = 0});

  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<MatchModel> _availabilities = [];
  List<MatchModel> _requirements = [];
  Map<String, ListingModel> _sourceListings = {}; // Cache of source listings
  int _unreadCount = 0; // Total unread leads
  bool _isLoading = true;
  String? _error;

  // Filter & sort state
  String _sortOrder = 'newest'; // 'newest' | 'oldest'
  double? _filterSizeMin;
  double? _filterSizeMax;
  double? _filterBudgetMin;
  double? _filterBudgetMax;
  String _filterLocation = '';

  // Active filter count for badge
  int get _activeFilterCount {
    int count = 0;
    if (_filterSizeMin != null || _filterSizeMax != null) count++;
    if (_filterBudgetMin != null || _filterBudgetMax != null) count++;
    if (_filterLocation.isNotEmpty) count++;
    return count;
  }

  // Apply sort + filter to a list of matches
  List<MatchModel> _applyFiltersAndSort(List<MatchModel> source) {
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
        final budgetMax = l.budgetMax > 0 ? l.budgetMax : l.budgetMin;
        if (budgetMax < _filterBudgetMin!) return false;
      }
      if (_filterBudgetMax != null) {
        if (l.budgetMin > _filterBudgetMax!) return false;
      }
      return true;
    }).toList();

    result.sort((a, b) {
      final aDate = a.createdAt ?? DateTime(2000);
      final bDate = b.createdAt ?? DateTime(2000);
      return _sortOrder == 'newest'
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    });

    return result;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';
      final all = await MatchesApiService.getMatches(token);
      if (mounted) {
        // If filtering by a specific listing, only show matches for that listing
        final filtered = widget.filterListingId != null
            ? all.where((m) => m.sourceId == widget.filterListingId).toList()
            : all;

        setState(() {
          // Split by the matched listing's classification (stored in snapshot)
          // Availabilities tab: matched listing is an availability (someone has what you're looking for)
          // Requirements tab: matched listing is a requirement (someone is looking for what you have)
          _availabilities =
              filtered.where((m) => m.classification == 'availability').toList();
          _requirements =
              filtered.where((m) => m.classification == 'requirement').toList();
          _isLoading = false;
        });

        // Fetch source listings and calculate unread count
        await _fetchSourceListings(filtered, token);
        _calculateUnreadCount();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  /// Fetch source listing details for all matches
  Future<void> _fetchSourceListings(List<MatchModel> matches, String token) async {
    try {
      // Extract unique sourceIds
      final sourceIds = matches.map((m) => m.sourceId).toSet().toList();

      // Fetch listing details for each sourceId
      for (final sourceId in sourceIds) {
        if (sourceId.isNotEmpty && !_sourceListings.containsKey(sourceId)) {
          try {
            final listing = await ListingsApiService.getListingById(token, sourceId);
            if (mounted) {
              setState(() {
                _sourceListings[sourceId] = listing;
              });
            }
          } catch (e) {
            // Log error but continue with other listings
            print('Error fetching source listing $sourceId: $e');
          }
        }
      }
    } catch (e) {
      print('Error in _fetchSourceListings: $e');
    }
  }

  /// Calculate unread count from both availabilities and requirements
  void _calculateUnreadCount() {
    final unviewed = [..._availabilities, ..._requirements]
        .where((m) => !m.viewed)
        .length;
    if (mounted) {
      setState(() {
        _unreadCount = unviewed;
      });
    }
  }

  /// Mark a match as viewed
  Future<void> _markAsViewed(String matchId) async {
    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';

      // Optimistically update local state
      setState(() {
        // Update in availabilities list
        final availIndex = _availabilities.indexWhere((m) => m.id == matchId);
        if (availIndex != -1) {
          _availabilities[availIndex] = MatchModel(
            id: _availabilities[availIndex].id,
            sourceId: _availabilities[availIndex].sourceId,
            matchedId: _availabilities[availIndex].matchedId,
            matchPercent: _availabilities[availIndex].matchPercent,
            barPercent: _availabilities[availIndex].barPercent,
            sourceModel: _availabilities[availIndex].sourceModel,
            matchedModel: _availabilities[availIndex].matchedModel,
            propertyType: _availabilities[availIndex].propertyType,
            subType: _availabilities[availIndex].subType,
            configuration: _availabilities[availIndex].configuration,
            dealType: _availabilities[availIndex].dealType,
            location: _availabilities[availIndex].location,
            budgetMin: _availabilities[availIndex].budgetMin,
            budgetMax: _availabilities[availIndex].budgetMax,
            negotiable: _availabilities[availIndex].negotiable,
            size: _availabilities[availIndex].size,
            sizeUnit: _availabilities[availIndex].sizeUnit,
            sizeType: _availabilities[availIndex].sizeType,
            furnishing: _availabilities[availIndex].furnishing,
            propertyAge: _availabilities[availIndex].propertyAge,
            bedrooms: _availabilities[availIndex].bedrooms,
            bathrooms: _availabilities[availIndex].bathrooms,
            balconies: _availabilities[availIndex].balconies,
            floor: _availabilities[availIndex].floor,
            totalFloors: _availabilities[availIndex].totalFloors,
            parkingSpaces: _availabilities[availIndex].parkingSpaces,
            amenities: _availabilities[availIndex].amenities,
            description: _availabilities[availIndex].description,
            contactName: _availabilities[availIndex].contactName,
            contactPhone: _availabilities[availIndex].contactPhone,
            contactEmail: _availabilities[availIndex].contactEmail,
            matchText: _availabilities[availIndex].matchText,
            tag: _availabilities[availIndex].tag,
            tagColorHex: _availabilities[availIndex].tagColorHex,
            showInterestedButton: _availabilities[availIndex].showInterestedButton,
            interestedSelected: _availabilities[availIndex].interestedSelected,
            viewed: true, // Mark as viewed
            classification: _availabilities[availIndex].classification,
            date: _availabilities[availIndex].date,
            createdAt: _availabilities[availIndex].createdAt,
          );
        }

        // Update in requirements list
        final reqIndex = _requirements.indexWhere((m) => m.id == matchId);
        if (reqIndex != -1) {
          _requirements[reqIndex] = MatchModel(
            id: _requirements[reqIndex].id,
            sourceId: _requirements[reqIndex].sourceId,
            matchedId: _requirements[reqIndex].matchedId,
            matchPercent: _requirements[reqIndex].matchPercent,
            barPercent: _requirements[reqIndex].barPercent,
            sourceModel: _requirements[reqIndex].sourceModel,
            matchedModel: _requirements[reqIndex].matchedModel,
            propertyType: _requirements[reqIndex].propertyType,
            subType: _requirements[reqIndex].subType,
            configuration: _requirements[reqIndex].configuration,
            dealType: _requirements[reqIndex].dealType,
            location: _requirements[reqIndex].location,
            budgetMin: _requirements[reqIndex].budgetMin,
            budgetMax: _requirements[reqIndex].budgetMax,
            negotiable: _requirements[reqIndex].negotiable,
            size: _requirements[reqIndex].size,
            sizeUnit: _requirements[reqIndex].sizeUnit,
            sizeType: _requirements[reqIndex].sizeType,
            furnishing: _requirements[reqIndex].furnishing,
            propertyAge: _requirements[reqIndex].propertyAge,
            bedrooms: _requirements[reqIndex].bedrooms,
            bathrooms: _requirements[reqIndex].bathrooms,
            balconies: _requirements[reqIndex].balconies,
            floor: _requirements[reqIndex].floor,
            totalFloors: _requirements[reqIndex].totalFloors,
            parkingSpaces: _requirements[reqIndex].parkingSpaces,
            amenities: _requirements[reqIndex].amenities,
            description: _requirements[reqIndex].description,
            contactName: _requirements[reqIndex].contactName,
            contactPhone: _requirements[reqIndex].contactPhone,
            contactEmail: _requirements[reqIndex].contactEmail,
            matchText: _requirements[reqIndex].matchText,
            tag: _requirements[reqIndex].tag,
            tagColorHex: _requirements[reqIndex].tagColorHex,
            showInterestedButton: _requirements[reqIndex].showInterestedButton,
            interestedSelected: _requirements[reqIndex].interestedSelected,
            viewed: true, // Mark as viewed
            classification: _requirements[reqIndex].classification,
            date: _requirements[reqIndex].date,
            createdAt: _requirements[reqIndex].createdAt,
          );
        }
      });

      // Recalculate unread count
      _calculateUnreadCount();

      // Call API to persist the change
      await MatchesApiService.markMatchAsViewed(token, matchId);
    } catch (e) {
      print('Error marking match as viewed: $e');
      // Optionally retry once
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayedAvail = _applyFiltersAndSort(_availabilities);
    final displayedReq = _applyFiltersAndSort(_requirements);

    return Scaffold(
      backgroundColor: Colors.white,

      // ------------------ APPBAR ------------------
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        centerTitle: false,
        automaticallyImplyLeading: widget.filterListingId != null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "My Leads",
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            Text(
              widget.filterListingId != null
                  ? "Filtered for this listing"
                  : "Matched against your listings · Real-time contact",
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
        actions: [
          // Unread badge (shown only when unreadCount > 0)
          if (_unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.notifications_outlined,
                    size: 28,
                    color: AppColors.dark,
                  ),
                  Positioned(
                    right: 0,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFB71C1C), // AppColors.cons (red)
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        _unreadCount > 99 ? '99+' : '$_unreadCount',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),

      // ------------------ BODY ------------------
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Failed to load leads',
                          style: GoogleFonts.inter(fontSize: 16)),
                      const SizedBox(height: 12),
                      ElevatedButton(
                          onPressed: _loadData, child: const Text('Retry')),
                    ],
                  ),
                )
              : SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTabBar(),

                      const SizedBox(height: 12),

                      _buildFilterRow(),

                      const SizedBox(height: 12),

                      // ------------------ TAB CONTENT ------------------
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            // ---------------- TAB 1 (Availabilities) ----------------
                            displayedAvail.isEmpty
                                ? _buildEmptyState(
                                    'No availability matches yet')
                                : RefreshIndicator(
                                    onRefresh: _loadData,
                                    child: ListView.builder(
                                      padding:
                                          const EdgeInsets.only(bottom: 20),
                                      itemCount: displayedAvail.length,
                                      itemBuilder: (_, i) {
                                        final match = displayedAvail[i];
                                        return LeadCardWidget(
                                          match: match,
                                          sourceListing: _sourceListings[match.sourceId],
                                          onViewed: () => _markAsViewed(match.id),
                                        );
                                      },
                                    ),
                                  ),

                            // ---------------- TAB 2 (Requirements) ----------------
                            displayedReq.isEmpty
                                ? _buildEmptyState('No requirement matches yet')
                                : RefreshIndicator(
                                    onRefresh: _loadData,
                                    child: ListView.builder(
                                      padding:
                                          const EdgeInsets.only(bottom: 20),
                                      itemCount: displayedReq.length,
                                      itemBuilder: (_, i) {
                                        final match = displayedReq[i];
                                        return LeadCardWidget(
                                          match: match,
                                          sourceListing: _sourceListings[match.sourceId],
                                          onViewed: () => _markAsViewed(match.id),
                                        );
                                      },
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

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search_off, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(message,
              style: GoogleFonts.inter(fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),
          Text('Pull to refresh',
              style: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400])),
        ],
      ),
    );
  }

  // ------------------ TAB BAR ------------------
  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller: _tabController,
          padding: const EdgeInsets.all(5),
          indicator: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          labelColor: AppColors.dark,
          unselectedLabelColor: AppColors.dark,
          labelStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          unselectedLabelStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: [
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Availabilities (${_availabilities.length})'),
              ),
            ),
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Requirements (${_requirements.length})'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------ FILTER + SORT ROW ------------------
  Widget _buildFilterRow() {
    final hasFilters = _activeFilterCount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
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
          const SizedBox(width: 10),
          // Sort dropdown
          GestureDetector(
            onTap: _showSortMenu,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Sort: ${_sortOrder == 'newest' ? 'Newest' : 'Oldest'}',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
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
      ),
    );
  }

  void _showSortMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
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
            Text('Sort by', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _SortOption(
              label: 'Newest First',
              icon: Icons.arrow_downward_rounded,
              selected: _sortOrder == 'newest',
              onTap: () {
                setState(() => _sortOrder = 'newest');
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 8),
            _SortOption(
              label: 'Oldest First',
              icon: Icons.arrow_upward_rounded,
              selected: _sortOrder == 'oldest',
              onTap: () {
                setState(() => _sortOrder = 'oldest');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterSheet() {
    // Local state for the sheet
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
              // Handle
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
                  // Reset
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

              // ── Location filter ──
              Text('Location', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: locationController,
                onChanged: (v) => tempLocation = v,
                decoration: InputDecoration(
                  hintText: 'e.g. Mumbai, Andheri',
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

              // ── Size filter ──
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

              // ── Budget filter ──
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

              // ── Apply button ──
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
}

// ── Sort option row used inside the sort bottom sheet ──
class _SortOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SortOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : Colors.grey.shade200,
            width: selected ? 1.5 : 1,
          ),
          color: selected ? AppColors.primaryBlue.withOpacity(0.06) : Colors.grey[50],
        ),
        child: Row(
          children: [
            Icon(icon, size: 20,
                color: selected ? AppColors.primaryBlue : Colors.grey[600]),
            const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? AppColors.primaryBlue : AppColors.dark,
              ),
            ),
            const Spacer(),
            if (selected)
              Icon(Icons.check_circle_rounded,
                  size: 20, color: AppColors.primaryBlue),
          ],
        ),
      ),
    );
  }
}
