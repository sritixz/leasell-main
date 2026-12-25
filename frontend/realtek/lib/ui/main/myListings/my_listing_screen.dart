import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../data/listings_api_service.dart';
import '../../../data/secure_storage_service.dart';
import '../../../models/listing_model.dart';
import '../../../utils/app_colors.dart';
import 'package:file_picker/file_picker.dart';
import 'whatsapp_import_options_screen.dart';
import '../leads/leads_screen.dart';

class MyListingScreen extends StatefulWidget {
  const MyListingScreen({super.key});

  @override
  State<MyListingScreen> createState() => _MyListingScreenState();
}

class _MyListingScreenState extends State<MyListingScreen>
    with TickerProviderStateMixin {
  late AnimationController _iconController;
  late TabController _tabController;
  
  // Separate pagination state for each classification
  final List<ListingModel> _availabilities = [];
  int _availabilitiesPage = 1;
  bool _availabilitiesLoading = false;
  bool _availabilitiesHasMore = true;
  int _availabilitiesTotalCount = 0;
  
  final List<ListingModel> _requirements = [];
  int _requirementsPage = 1;
  bool _requirementsLoading = false;
  bool _requirementsHasMore = true;
  int _requirementsTotalCount = 0;

  // Plan quota state
  bool _canAddListing = true;
  int _listingLimit = -1;
  int _listingsUsed = 0;
  String _planName = '';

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

  // Apply sort + filter to a list of listings
  List<ListingModel> _applyFiltersAndSort(List<ListingModel> source) {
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
      final aDate = a.createdAt ?? DateTime(2000);
      final bDate = b.createdAt ?? DateTime(2000);
      return _sortOrder == 'newest'
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    });

    return result;
  }
  
  final ScrollController _availabilitiesScrollController = ScrollController();
  final ScrollController _requirementsScrollController = ScrollController();

  // ADD GLOBAL KEY FOR POSITIONING
  final GlobalKey addListingKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _iconController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      lowerBound: 0,
      upperBound: 0.5,
    );
    _tabController = TabController(length: 2, vsync: this);
    
    _availabilitiesScrollController.addListener(_onAvailabilitiesScroll);
    _requirementsScrollController.addListener(_onRequirementsScroll);
    
    _loadAvailabilities();
    _loadRequirements();
    _loadQuota();
  }

  void _onAvailabilitiesScroll() {
    if (_availabilitiesScrollController.position.pixels >= 
        _availabilitiesScrollController.position.maxScrollExtent * 0.8) {
      if (!_availabilitiesLoading && _availabilitiesHasMore) {
        _loadMoreAvailabilities();
      }
    }
  }

  void _onRequirementsScroll() {
    if (_requirementsScrollController.position.pixels >= 
        _requirementsScrollController.position.maxScrollExtent * 0.8) {
      if (!_requirementsLoading && _requirementsHasMore) {
        _loadMoreRequirements();
      }
    }
  }

  Future<void> _loadAvailabilities({bool refresh = false}) async {
    if (_availabilitiesLoading) return;
    
    setState(() {
      _availabilitiesLoading = true;
      if (refresh) {
        _availabilities.clear();
        _availabilitiesPage = 1;
        _availabilitiesHasMore = true;
      }
    });

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';
      
      final response = await ListingsApiService.getListings(
        token,
        classification: 'availability',
        page: _availabilitiesPage,
        limit: 50,
      );

      if (mounted) {
        setState(() {
          _availabilities.addAll(response.listings);
          _availabilitiesHasMore = response.hasMore;
          _availabilitiesTotalCount = response.totalCount;
          _availabilitiesLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _availabilitiesLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading availabilities: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadMoreAvailabilities() async {
    if (_availabilitiesLoading || !_availabilitiesHasMore) return;
    
    setState(() {
      _availabilitiesPage++;
    });
    
    await _loadAvailabilities();
  }

  Future<void> _loadRequirements({bool refresh = false}) async {
    if (_requirementsLoading) return;
    
    setState(() {
      _requirementsLoading = true;
      if (refresh) {
        _requirements.clear();
        _requirementsPage = 1;
        _requirementsHasMore = true;
      }
    });

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';
      
      final response = await ListingsApiService.getListings(
        token,
        classification: 'requirement',
        page: _requirementsPage,
        limit: 50,
      );

      if (mounted) {
        setState(() {
          _requirements.addAll(response.listings);
          _requirementsHasMore = response.hasMore;
          _requirementsTotalCount = response.totalCount;
          _requirementsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _requirementsLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading requirements: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadMoreRequirements() async {
    if (_requirementsLoading || !_requirementsHasMore) return;
    
    setState(() {
      _requirementsPage++;
    });
    
    await _loadRequirements();
  }

  void _refreshAll() {
    _loadAvailabilities(refresh: true);
    _loadRequirements(refresh: true);
    _loadQuota();
  }

  Future<void> _loadQuota() async {
    try {
      final storage = SecureStorageService();
      final token = await storage.readToken() ?? '';
      final quota = await ListingsApiService.getListingQuota(token);
      if (mounted) {
        setState(() {
          _canAddListing = quota.canAdd;
          _listingLimit = quota.limit;
          _listingsUsed = quota.used;
          _planName = quota.planName;
        });
      }
    } catch (_) {
      // Quota fetch failure is non-critical — keep canAdd = true as fallback
    }
  }

  @override
  void dispose() {
    _iconController.dispose();
    _tabController.dispose();
    _availabilitiesScrollController.dispose();
    _requirementsScrollController.dispose();
    super.dispose();
  }

  // SHOW ADD LISTING BOTTOM SHEET
  void _showAddListingMenu() {
    _iconController.forward();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddListingBottomSheet(
        onWhatsAppExport: () async {
          Navigator.pop(context);
          await _handleWhatsAppExport();
        },
        onImportFile: () async {
          Navigator.pop(context);
          await _pickWhatsAppFile();
        },
        onManualEntry: () async {
          Navigator.pop(context);
          await Navigator.pushNamed(context, '/manualEntry');
          _refreshAll();
        },
        onGuidedForm: () async {
          Navigator.pop(context);
          await Navigator.pushNamed(context, '/guidedForm');
          _refreshAll();
        },
      ),
    ).then((_) {
      _iconController.reverse();
    });
  }

  Future<void> _handleWhatsAppExport() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xff25D366).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.chat_bubble,
                  color: Color(0xff25D366), size: 20),
            ),
            const SizedBox(width: 10),
            Text(
              'How to Export',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Follow these steps in WhatsApp:',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            _AnimatedStepGuide(
              steps: const [
                '📱 WA',
                '⋮ More',
                '📤 Export',
                '🚫 No Media',
                '🟢 Leasell'
              ],
              color: const Color(0xff25D366),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'The exported file will be automatically imported into Leasell',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.blue[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Got it',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                number,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }



  Future<void> _pickWhatsAppFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final filePath = result.files.first.path;
        if (filePath != null) {
          // Check file size (10MB limit)
          final file = File(filePath);
          final fileSize = await file.length();
          if (fileSize > 10 * 1024 * 1024) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'File size (${(fileSize / (1024 * 1024)).toStringAsFixed(2)}MB) exceeds the 10MB limit. Please select a smaller file.',
                  ),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
            return;
          }

          // Navigate to the options screen so the user can choose
          // how many days of chat to parse (truncation happens server-side).
          final shouldRefresh = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  WhatsAppImportOptionsScreen(filePath: filePath),
            ),
          );

          // Refresh listings if import was successful
          if (shouldRefresh == true && mounted) {
            _refreshAll();
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error selecting file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isInitialLoading = (_availabilitiesLoading && _availabilities.isEmpty) ||
                             (_requirementsLoading && _requirements.isEmpty);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _buildAppBar(),
        body: SafeArea(
          child: isInitialLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    const SizedBox(height: 12),
                    _buildSegmentTabs(
                      _availabilitiesTotalCount,
                      _requirementsTotalCount,
                    ),
                    const SizedBox(height: 14),
                    _buildFilters(),
                    const SizedBox(height: 16),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          RefreshIndicator(
                            onRefresh: () => _loadAvailabilities(refresh: true),
                            child: _ListingTab(
                              listings: _applyFiltersAndSort(_availabilities),
                              onUpdate: _refreshAll,
                              scrollController: _availabilitiesScrollController,
                              isLoading: _availabilitiesLoading,
                              hasMore: _availabilitiesHasMore,
                              isAvailabilitiesTab: true,
                            ),
                          ),
                          RefreshIndicator(
                            onRefresh: () => _loadRequirements(refresh: true),
                            child: _ListingTab(
                              listings: _applyFiltersAndSort(_requirements),
                              onUpdate: _refreshAll,
                              scrollController: _requirementsScrollController,
                              isLoading: _requirementsLoading,
                              hasMore: _requirementsHasMore,
                              isAvailabilitiesTab: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // -------------------- APP BAR --------------------
  AppBar _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      toolbarHeight: 72,
      titleSpacing: 16,
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: title + sub-label
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "My Listings",
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Your authored entries only\nEdit, update & save",
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey[500],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Right: quota badge + Add button (or limit-reached badge)
          if (_canAddListing)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _AnimatedDropdownChip(
                  key: addListingKey,
                  label: "+ Add New Listing",
                  controller: _iconController,
                  onTap: _showAddListingMenu,
                ),
                if (_listingLimit > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    '$_listingsUsed / $_listingLimit used',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ],
            )
          else
            _LimitReachedBadge(
              used: _listingsUsed,
              limit: _listingLimit,
              planName: _planName,
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  // -------------------- SEGMENTED TAB --------------------
  Widget _buildSegmentTabs(int availCount, int reqCount) {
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
          labelStyle:
          GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
          unselectedLabelStyle:
          GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 14),
          dividerColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: [
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text("Availabilities ($availCount)"),
              ),
            ),
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text("Requirements ($reqCount)"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------- FILTER ROW --------------------
  Widget _buildFilters() {
    final hasFilters = _activeFilterCount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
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
} // end _MyListingScreenState

///////////////////////////////////////////////////////////////////
// BELOW: Widgets
///////////////////////////////////////////////////////////////////

class _ListingTab extends StatelessWidget {
  final List<ListingModel> listings;
  final VoidCallback onUpdate;
  final ScrollController scrollController;
  final bool isLoading;
  final bool hasMore;
  final bool isAvailabilitiesTab;

  const _ListingTab({
    required this.listings,
    required this.onUpdate,
    required this.scrollController,
    required this.isLoading,
    required this.hasMore,
    required this.isAvailabilitiesTab,
  });

  @override
  Widget build(BuildContext context) {
    if (listings.isEmpty && !isLoading) {
      final tabName = isAvailabilitiesTab ? 'availabilities' : 'requirements';
      final emoji = isAvailabilitiesTab ? '🏠' : '🔍';
      final message = isAvailabilitiesTab 
          ? 'No availabilities yet'
          : 'No requirements yet';
      final hint = isAvailabilitiesTab
          ? 'Add properties you have available for sale or rent'
          : 'Add properties you are looking for';
      
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                await Navigator.pushNamed(context, '/guidedForm');
                onUpdate();
              },
              icon: const Icon(Icons.add, size: 20),
              label: Text(
                'Add ${isAvailabilitiesTab ? 'Availability' : 'Requirement'}',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: listings.length + (hasMore ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == listings.length) {
          // Loading indicator at the bottom
          return const Padding(
            padding: EdgeInsets.all(16.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _ListingCard(data: listings[i], onUpdate: onUpdate);
      },
    );
  }
}

class _ListingCard extends ConsumerStatefulWidget {
  final ListingModel data;
  final VoidCallback onUpdate;

  const _ListingCard({required this.data, required this.onUpdate});

  @override
  ConsumerState<_ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends ConsumerState<_ListingCard> {

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final isAvailability = data.classification == 'availability';
    final accentColor =
        isAvailability ? const Color(0xFF16A34A) : const Color(0xFFEA580C);
    final badgeText = isAvailability ? 'AVAILABILITY' : 'REQUIREMENT';
    final badgeIcon = isAvailability ? Icons.home_rounded : Icons.search_rounded;
    final hasMatches = data.matchCount > 0;

    return GestureDetector(
      onTap: () async {
        final result = await Navigator.pushNamed(
            context, '/propertyDetail',
            arguments: data);
        if (result == true) widget.onUpdate();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xffE4E7EC)),
          color: Colors.white,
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
                // ── Coloured left accent bar ──
                Container(width: 5, color: accentColor),

                // ── Card body ──
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Tags row ──
                        Row(
                          children: [
                            // Classification badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: accentColor.withOpacity(0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(badgeIcon,
                                      size: 11, color: accentColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    badgeText,
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: accentColor,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (data.matchCount > 0) ...[
                              const SizedBox(width: 8),
                              // Match count badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red[50],
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: Colors.red.withOpacity(0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('🔴',
                                        style: TextStyle(fontSize: 9)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${data.matchCount} Match${data.matchCount == 1 ? '' : 'es'}',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.red[700],
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const Spacer(),
                            // Date
                            Text(
                              data.date,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        // ── Property title ──
                        Text(
                          '🏡 ${data.title}',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dark,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 6),

                        // ── Location ──
                        Row(children: [
                          const Text('📍', style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              data.location,
                              style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey[700]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ]),

                        const SizedBox(height: 8),

                        // ── Detail line: deal type · price · sqft · confidence ──
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (data.dealType.isNotEmpty)
                              _DetailChip(
                                  icon: '🏠', label: data.dealType),
                            _DetailChip(
                                icon: '💰', label: data.priceDisplay),
                            if (data.size > 0)
                              _DetailChip(
                                  icon: '🧱', label: data.sqftDisplay),
                            _ConfidenceChip(value: data.confidence),
                          ],
                        ),

                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFF0F0F0)),
                        const SizedBox(height: 10),

                        // ── Action buttons row ──
                        Row(
                          children: [
                            // ✏️ Edit
                            Expanded(
                              child: _ActionButton(
                                label: '✏️ Edit',
                                onTap: () async {
                                  final result = await Navigator.pushNamed(
                                      context, '/editListing',
                                      arguments: data);
                                  if (result == true) widget.onUpdate();
                                },
                              ),
                            ),
                            // 🎯 View Matches — only if matches exist
                            if (hasMatches) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: _ActionButton(
                                  label: '🎯 View Matches',
                                  isPrimary: true,
                                  onTap: () {
                                    // If this listing is a requirement, matched leads are
                                    // availabilities (tab 0). If it's an availability, matched
                                    // leads are requirements (tab 1).
                                    final tabIndex =
                                        data.classification == 'requirement' ? 0 : 1;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => LeadsScreen(
                                          filterListingId: data.id,
                                          initialTabIndex: tabIndex,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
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
}

// ── Small detail chip (deal type, price, sqft) ──
class _DetailChip extends StatelessWidget {
  final String icon;
  final String label;
  const _DetailChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Text(
        '$icon $label',
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.dark,
        ),
      ),
    );
  }
}

// ── Confidence chip ──
class _ConfidenceChip extends StatelessWidget {
  final int value;
  const _ConfidenceChip({required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.dark,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '⭐ Conf: $value%',
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ── Action button ──
class _ActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool isPrimary;
  final bool isLoading;

  const _ActionButton({
    required this.label,
    this.onTap,
    this.isPrimary = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isPrimary
              ? AppColors.primaryBlue
              : const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isPrimary
                ? AppColors.primaryBlue
                : const Color(0xFFE4E7EC),
          ),
        ),
        child: Center(
          child: isLoading
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: isPrimary ? Colors.white : AppColors.primaryBlue,
                  ),
                )
              : Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isPrimary ? Colors.white : AppColors.dark,
                  ),
                ),
        ),
      ),
    );
  }
}

// OUTLINED CHIP
class _OutlinedChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool iconLeading;
  final VoidCallback onTap;

  const _OutlinedChip({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.iconLeading = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 20, color: AppColors.dark);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xffD0D5DD)),
        ),
        child: Row(
          children: iconLeading
              ? [iconWidget, const SizedBox(width: 6), _text()]
              : [_text(), const SizedBox(width: 4), iconWidget],
        ),
      ),
    );
  }

  Widget _text() => Text(
    label,
    style: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w500),
  );
}

// ANIMATED DROPDOWN CHIP
class _AnimatedDropdownChip extends StatelessWidget {
  final AnimationController controller;
  final String label;
  final VoidCallback onTap;

  const _AnimatedDropdownChip({
    super.key,
    required this.controller,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xffD0D5DD), width: 1.5),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(width: 6),
            RotationTransition(
              turns: controller,
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 22,
                color: AppColors.dark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ADD LISTING BOTTOM SHEET
class _AddListingBottomSheet extends StatelessWidget {
  final VoidCallback onWhatsAppExport;
  final VoidCallback onImportFile;
  final VoidCallback onManualEntry;
  final VoidCallback onGuidedForm;

  const _AddListingBottomSheet({
    required this.onWhatsAppExport,
    required this.onImportFile,
    required this.onManualEntry,
    required this.onGuidedForm,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Add New Listing',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Choose your preferred input method',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),

              // ① WhatsApp Export
              _buildOptionCard(
                context,
                number: '①',
                title: 'WhatsApp Export',
                subtitle: 'Export directly from WhatsApp',
                icon: Icons.chat_bubble,
                iconColor: const Color(0xff25D366),
                buttonText: 'How to do it →',
                buttonColor: const Color(0xff7CB342),
                onTap: onWhatsAppExport,
              ),

              const SizedBox(height: 16),

              // ② Import File
              _buildImportFileCard(
                context,
                onTap: onImportFile,
              ),

              const SizedBox(height: 16),

              // ③ Manual Entry
              _buildSimpleOptionCard(
                context,
                number: '③',
                title: 'Manual Entry',
                subtitle: 'Paste or type property details',
                icon: Icons.edit_note,
                iconColor: Colors.orange,
                onTap: onManualEntry,
              ),

              const SizedBox(height: 16),

              // ④ Guided Form
              _buildSimpleOptionCard(
                context,
                number: '④',
                title: 'Guided Form',
                subtitle: 'Step-by-step structured form',
                icon: Icons.format_list_bulleted,
                iconColor: Colors.purple,
                onTap: onGuidedForm,
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard(
    BuildContext context, {
    required String number,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required String buttonText,
    required Color buttonColor,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    number,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(icon, color: iconColor, size: 28),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                buttonText,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImportFileCard(
    BuildContext context, {
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '②',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.blue,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Import File',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),
                    Text(
                      'Already downloaded? Attach it here',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.folder_zip, color: Colors.blue, size: 28),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Attach →',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleOptionCard(
    BuildContext context, {
    required String number,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  number,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.dark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}

// LIMIT REACHED BADGE — shown in the app bar when the user hits their plan cap
class _LimitReachedBadge extends StatelessWidget {
  final int used;
  final int limit;
  final String planName;

  const _LimitReachedBadge({
    required this.used,
    required this.limit,
    required this.planName,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You\'ve reached your $planName plan limit ($used/$limit listings). Upgrade to add more.',
            ),
            backgroundColor: Colors.orange[800],
            action: SnackBarAction(
              label: 'Upgrade',
              textColor: Colors.white,
              onPressed: () {
                // Navigate to plans/upgrade screen if available
                Navigator.pushNamed(context, '/plans');
              },
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.orange[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade300, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 14, color: Colors.orange[800]),
            const SizedBox(width: 6),
            Text(
              'Limit Reached',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.orange[800],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ANIMATED STEP GUIDE — vertical stepper layout
class _AnimatedStepGuide extends StatefulWidget {
  final List<String> steps;
  final Color color;

  const _AnimatedStepGuide({
    required this.steps,
    required this.color,
  });

  @override
  State<_AnimatedStepGuide> createState() => _AnimatedStepGuideState();
}

class _AnimatedStepGuideState extends State<_AnimatedStepGuide>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _currentStep = 0;

  // Full labels matching the emoji shorthand steps
  static const List<String> _labels = [
    'Open WhatsApp & select group chat',
    'Tap ⋮ (menu) → More',
    'Select "Export chat"',
    'Choose "Without Media"',
    'Share the file with Leasell',
  ];

  @override
  void initState() {
    super.initState();
    // Each step holds for ~1 second; total cycle = steps × 1000ms
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.steps.length * 1000),
    )..repeat();

    _controller.addListener(() {
      final newStep = (_controller.value * widget.steps.length).floor()
          .clamp(0, widget.steps.length - 1);
      if (newStep != _currentStep) {
        setState(() => _currentStep = newStep);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(widget.steps.length, (i) {
        final isActive = i == _currentStep;
        final isDone = i < _currentStep;
        final isLast = i == widget.steps.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left: connector line + circle
              SizedBox(
                width: 36,
                child: Column(
                  children: [
                    // Top connector (hidden for first item)
                    if (i > 0)
                      Container(width: 2, height: 8, color: Colors.grey[300])
                    else
                      const SizedBox(height: 8),
                    // Circle indicator
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isActive
                            ? widget.color
                            : isDone
                                ? widget.color.withOpacity(0.25)
                                : Colors.grey[200],
                        border: Border.all(
                          color: isActive ? widget.color : Colors.transparent,
                          width: 2,
                        ),
                        boxShadow: isActive
                            ? [
                                BoxShadow(
                                  color: widget.color.withOpacity(0.35),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                )
                              ]
                            : [],
                      ),
                      child: Center(
                        child: isDone
                            ? Icon(Icons.check, size: 16,
                                color: widget.color)
                            : Text(
                                widget.steps[i].split(' ').first, // emoji only
                                style: const TextStyle(fontSize: 14),
                              ),
                      ),
                    ),
                    // Bottom connector (hidden for last item)
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: Colors.grey[300],
                        ),
                      )
                    else
                      const SizedBox(height: 8),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Right: label
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isActive
                          ? widget.color.withOpacity(0.08)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isActive
                            ? widget.color.withOpacity(0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      i < _labels.length ? _labels[i] : widget.steps[i],
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: isActive
                            ? widget.color
                            : isDone
                                ? Colors.grey[500]
                                : Colors.grey[700],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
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

