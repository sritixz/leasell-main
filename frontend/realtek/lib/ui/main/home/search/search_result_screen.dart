import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../data/search_api_service.dart';
import '../../../../data/secure_storage_service.dart';
import '../../../../models/listing_model.dart';
import '../../../../utils/app_colors.dart';
import '../../../widgets/save_to_watchlist_button.dart';
import 'filter_bottom_sheet.dart';

class SearchResultScreen extends StatefulWidget {
  final String? initialQuery;
  final bool nlMode;

  const SearchResultScreen({super.key, this.initialQuery, this.nlMode = false});

  @override
  State<SearchResultScreen> createState() => _SearchResultScreenState();
}

class _SearchResultScreenState extends State<SearchResultScreen> {
  // ── State
  String _query = '';
  bool _nlMode = false;
  Map<String, dynamic>? _interpreted;
  SearchFilters _filters = const SearchFilters();
  SearchFilterOptions? _filterOptions;
  List<ListingModel> _results = [];
  int _total = 0;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  final ScrollController _scroll = ScrollController();
  String? _token;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery ?? '';
    _nlMode = widget.nlMode;
    _scroll.addListener(_onScroll);
    _init();
  }

  Future<String> _getToken() async {
    _token ??= await SecureStorageService().readToken();
    return _token ?? '';
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    // Load filter options and first page in parallel
    final token = await _getToken();
    try {
      final opts = await SearchApiService.getFilterOptions(token);
      if (mounted) setState(() => _filterOptions = opts);
    } catch (_) {}
    await _fetchPage(reset: true);
  }

  Future<void> _fetchPage({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _hasMore = true;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final result = await SearchApiService.search(
        await _getToken(),
        q: _query.isNotEmpty ? _query : null,
        nl: _nlMode,
        classification: 'availability', // search always shows properties available — not requirements
        subTypes: _filters.subTypes.isNotEmpty ? _filters.subTypes : null,
        dealTypes: _filters.dealTypes.isNotEmpty ? _filters.dealTypes : null,
        configurations:
            _filters.configurations.isNotEmpty ? _filters.configurations : null,
        furnishings:
            _filters.furnishings.isNotEmpty ? _filters.furnishings : null,
        budgetMin: _filters.budgetRange.start > 0
            ? _filters.budgetRange.start.toInt()
            : null,
        budgetMax: _filters.budgetRange.end > 0
            ? _filters.budgetRange.end.toInt()
            : null,
        sizeMin:
            _filters.sizeRange.start > 0 ? _filters.sizeRange.start.toInt() : null,
        sizeMax:
            _filters.sizeRange.end > 0 ? _filters.sizeRange.end.toInt() : null,
        page: _page,
      );

      setState(() {
        if (reset) {
          _results = result.listings;
        } else {
          _results.addAll(result.listings);
        }
        _total = result.total;
        _hasMore = _page < result.pages;
        _interpreted = result.interpreted;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200 &&
        !_loadingMore &&
        _hasMore) {
      _page++;
      _fetchPage();
    }
  }

  void _openFilters() {
    if (_filterOptions == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => FilterBottomSheet(
        options: _filterOptions!,
        initial: _filters,
        onApply: (f) {
          setState(() => _filters = f);
          _fetchPage(reset: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _query.isNotEmpty ? _query : "Search Results",
          style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600, color: Colors.black, fontSize: 16),
        ),
        actions: const [
          Icon(Icons.more_vert, color: Colors.black),
          SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
        children: [
          _filterSortBar(),
          const SizedBox(height: 8),
          if (_interpreted != null && _nlMode) _interpretedBanner(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _loading ? "Searching…" : "$_total Results",
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _body()),
        ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: GoogleFonts.poppins(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: () => _fetchPage(reset: true),
                child: const Text("Retry")),
          ],
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Text("No results found",
            style: GoogleFonts.poppins(color: Colors.grey)),
      );
    }
    return ListView.builder(
      controller: _scroll,
      itemCount: _results.length + (_loadingMore ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _results.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return PropertyCard.fromModel(_results[i]);
      },
    );
  }

  Widget _interpretedBanner() {
    final parts = <String>[];
    final i = _interpreted!;
    if (i['configuration'] != null) parts.add(i['configuration']);
    if (i['subType'] != null) parts.add(i['subType']);
    if (i['dealType'] != null) parts.add('for ${i['dealType']}');
    if (i['location'] != null) parts.add('in ${i['location']}');
    if (i['budgetMax'] != null) {
      final v = double.tryParse(i['budgetMax'].toString()) ?? 0.0;
      parts.add('under ${_formatBudget(v)}');
    }
    if (i['budgetMin'] != null && i['budgetMax'] == null) {
      final v = double.tryParse(i['budgetMin'].toString()) ?? 0.0;
      parts.add('above ${_formatBudget(v)}');
    }
    if (i['furnishing'] != null) parts.add(i['furnishing']);
    if (parts.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF4FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBDD3FF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, size: 14, color: Color(0xFF1F6DB2)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'AI: ${parts.join(' · ')}',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF1F6DB2),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatBudget(double v) {
    if (v >= 10000000) return '₹${(v / 10000000).toStringAsFixed(1)}Cr';
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(0)}L';
    return '₹${v.toInt()}';
  }

  Widget _filterSortBar() {
    final activeCount = _filters.activeCount;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _chip(
            activeCount > 0 ? "Filters: $activeCount active" : "Filters",
            onTap: _openFilters,
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(text,
            style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PropertyCard
// ─────────────────────────────────────────────────────────────────────────────

class PropertyCard extends ConsumerWidget {
  final String id;
  final String ownerPhone;
  final String location;
  final String price;
  final bool negotiable;
  final String area;
  final String furnish;
  final String parking;
  final String floor;
  final String posted;
  final String title;
  final ListingModel? listing;

  const PropertyCard({
    super.key,
    required this.id,
    required this.ownerPhone,
    required this.location,
    required this.price,
    required this.negotiable,
    required this.area,
    required this.furnish,
    required this.parking,
    required this.floor,
    required this.posted,
    this.title = "Property",
    this.listing,
  });

  factory PropertyCard.fromModel(ListingModel m) {
    final floorStr = m.floor > 0 && m.totalFloors > 0
        ? "${m.floor}/${m.totalFloors} Floor"
        : m.floor > 0
            ? "Floor ${m.floor}"
            : "";
    final postedStr = _timeAgo(m.date.isNotEmpty ? DateTime.tryParse(m.date) : null);
    return PropertyCard(
      id: m.id,
      ownerPhone: m.contactPhone,
      title: m.displayTitle != null && m.displayTitle!.isNotEmpty
          ? m.displayTitle!
          : "${m.configuration.isNotEmpty ? m.configuration : m.subType} ${m.propertyType}",
      location: m.location,
      price: m.priceDisplay,
      negotiable: m.negotiable,
      area: m.sqftDisplay,
      furnish: m.furnishing,
      parking: m.parkingSpaces,
      floor: floorStr,
      posted: postedStr,
      listing: m,
    );
  }

  static String _timeAgo(DateTime? dt) {
    if (dt == null) return "";
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${diff.inDays}d ago";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/propertyDetail', arguments: listing),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xffE4E7EC)),
          color: Colors.white,
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.home_outlined, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(title,
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.location_on, size: 16, color: Colors.red),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(location,
                      style: GoogleFonts.poppins(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.currency_rupee, size: 18),
                Text(price,
                    style: GoogleFonts.poppins(
                        fontSize: 16, fontWeight: FontWeight.w600)),
                if (negotiable) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text("Negotiable",
                        style: GoogleFonts.poppins(
                            fontSize: 11, fontWeight: FontWeight.w400)),
                  ),
                ]
              ]),
              if (area.isNotEmpty || furnish.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(children: [
                  if (area.isNotEmpty) ...[
                    const Icon(Icons.square_foot, size: 18),
                    const SizedBox(width: 4),
                    Text(area, style: GoogleFonts.poppins()),
                    const SizedBox(width: 12),
                  ],
                  if (furnish.isNotEmpty) ...[
                    const Icon(Icons.chair, size: 18),
                    const SizedBox(width: 4),
                    Text(furnish, style: GoogleFonts.poppins()),
                  ],
                ]),
              ],
              if (parking.isNotEmpty || floor.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(children: [
                  if (parking.isNotEmpty) ...[
                    const Icon(Icons.local_parking,
                        size: 18, color: AppColors.primaryBlue),
                    const SizedBox(width: 4),
                    Text(parking, style: GoogleFonts.poppins()),
                    const SizedBox(width: 12),
                  ],
                  if (floor.isNotEmpty) ...[
                    const Icon(Icons.apartment, size: 18),
                    const SizedBox(width: 4),
                    Text(floor, style: GoogleFonts.poppins()),
                  ],
                ]),
              ],
              if (posted.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text("Posted: $posted",
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
              ],
              const SizedBox(height: 12),
              Row(children: [
                _actionButton(Icons.call, "Call"),
                const SizedBox(width: 10),
                _actionButton(Icons.chat, "Chat"),
                const Spacer(),
                if (id.isNotEmpty)
                  SaveToWatchlistButton(
                    entryId: id,
                    entryModel: 'Listing',
                    source: 'feed',
                    isCompact: true,
                    ownerPhone: ownerPhone,
                  ),
                const SizedBox(width: 12),
                _iconCircle(Icons.share),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton(IconData icon, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label, style: GoogleFonts.poppins(fontSize: 14)),
            ],
          ),
        ),
      );

  Widget _iconCircle(IconData icon) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            shape: BoxShape.circle),
        child: Icon(icon, size: 18),
      );
}
