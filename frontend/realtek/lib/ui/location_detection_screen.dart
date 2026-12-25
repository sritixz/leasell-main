import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';

import '../data/providers/location_provider.dart';
import '../utils/app_colors.dart';

enum LocationScreenState { idle, detecting, denied, permDenied }

class LocationDetectionScreen extends ConsumerStatefulWidget {
  /// When true the screen was opened from the home screen to change location.
  /// After selecting, we just pop back instead of pushing /signIn.
  final bool fromHome;

  const LocationDetectionScreen({super.key, this.fromHome = false});

  @override
  ConsumerState<LocationDetectionScreen> createState() =>
      _LocationDetectionScreenState();
}

class _LocationDetectionScreenState
    extends ConsumerState<LocationDetectionScreen> {
  LocationScreenState _state = LocationScreenState.idle;
  String? _errorMessage;

  final TextEditingController _searchController = TextEditingController();
  List<Map<String, String>> _searchResults = [];

  static const _allCities = [
    {"city": "Bangalore", "state": "Karnataka"},
    {"city": "Mumbai", "state": "Maharashtra"},
    {"city": "Delhi", "state": "Delhi"},
    {"city": "Hyderabad", "state": "Telangana"},
    {"city": "Chennai", "state": "Tamil Nadu"},
    {"city": "Pune", "state": "Maharashtra"},
    {"city": "Kolkata", "state": "West Bengal"},
    {"city": "Ahmedabad", "state": "Gujarat"},
    {"city": "Jaipur", "state": "Rajasthan"},
    {"city": "Surat", "state": "Gujarat"},
    {"city": "Lucknow", "state": "Uttar Pradesh"},
    {"city": "Kochi", "state": "Kerala"},
    {"city": "Chandigarh", "state": "Punjab"},
    {"city": "Bhopal", "state": "Madhya Pradesh"},
    {"city": "Indore", "state": "Madhya Pradesh"},
    {"city": "Nagpur", "state": "Maharashtra"},
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Navigation ──────────────────────────────────────────────────
  void _done() {
    if (widget.fromHome) {
      // Just go back to home — location is already saved in provider
      Navigator.pop(context);
    } else {
      // Onboarding flow → proceed to sign in
      Navigator.pushNamedAndRemoveUntil(
          context, '/signIn', (route) => false);
    }
  }

  // ── Location detection ──────────────────────────────────────────
  Future<void> _detectLocation() async {
    setState(() {
      _state = LocationScreenState.detecting;
      _errorMessage = null;
    });

    try {
      final data = await detectCurrentLocation();
      if (!mounted) return;
      await ref.read(locationProvider.notifier).setLocation(data);
      _done();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      setState(() {
        _state = msg.contains('permanently')
            ? LocationScreenState.permDenied
            : LocationScreenState.denied;
        _errorMessage = msg.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _openAppSettings() async {
    await Geolocator.openAppSettings();
  }

  // ── City / search selection ─────────────────────────────────────
  Future<void> _selectCity(String city, String state) async {
    final data = LocationData(
      city: city,
      state: state,
      fullAddress: '$city, $state',
    );
    await ref.read(locationProvider.notifier).setLocation(data);
    await ref.read(recentSearchesProvider.notifier).add('$city, $state');
    _done();
  }

  Future<void> _selectRecent(String query) async {
    final parts = query.split(', ');
    final data = LocationData(
      city: parts.isNotEmpty ? parts[0] : query,
      state: parts.length > 1 ? parts[1] : '',
      fullAddress: query,
    );
    await ref.read(locationProvider.notifier).setLocation(data);
    _done();
  }

  // ── Search logic ────────────────────────────────────────────────
  void _onSearchChanged(String query) {
    if (query.trim().isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    final q = query.toLowerCase();
    setState(() {
      _searchResults = _allCities
          .where((c) =>
              c['city']!.toLowerCase().contains(q) ||
              c['state']!.toLowerCase().contains(q))
          .toList();
    });
  }

  Future<void> _submitSearch(String query) async {
    if (query.trim().isEmpty) return;
    await ref.read(recentSearchesProvider.notifier).add(query.trim());
    final q = query.toLowerCase();
    final match = _allCities.firstWhere(
      (c) =>
          c['city']!.toLowerCase() == q || c['state']!.toLowerCase() == q,
      orElse: () => {},
    );
    if (match.isNotEmpty) {
      await _selectCity(match['city']!, match['state']!);
    } else {
      final data =
          LocationData(city: query.trim(), state: '', fullAddress: query.trim());
      await ref.read(locationProvider.notifier).setLocation(data);
      _done();
    }
  }

  // ── Build ───────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final recentSearches = ref.watch(recentSearchesProvider).value ?? [];
    final showResults = _searchResults.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: widget.fromHome
          ? AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              leading: const BackButton(color: Colors.black87),
              title: Text(
                'Change Location',
                style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87),
              ),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              _buildTopCard(),
              const SizedBox(height: 25),
              _orDivider(),
              const SizedBox(height: 20),
              _buildSearchSection(),
              if (showResults) ...[
                _buildSearchResults(),
              ] else ...[
                const SizedBox(height: 20),
                if (recentSearches.isNotEmpty)
                  _buildRecentSearches(recentSearches),
                if (recentSearches.isNotEmpty) const SizedBox(height: 20),
                _buildPopularCities(),
              ],
              const SizedBox(height: 20),
              // Only show "Skip for now" during onboarding
              if (!widget.fromHome)
                GestureDetector(
                  onTap: () => Navigator.pushNamedAndRemoveUntil(
                      context, '/signIn', (route) => false),
                  child: Text(
                    "Skip for now",
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: AppColors.secondaryBlue,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  // ── Top card ────────────────────────────────────────────────────
  Widget _buildTopCard() {
    switch (_state) {
      case LocationScreenState.detecting:
        return _detectingCard();
      case LocationScreenState.denied:
        return _deniedCard(permanent: false);
      case LocationScreenState.permDenied:
        return _deniedCard(permanent: true);
      case LocationScreenState.idle:
        return _idleCard();
    }
  }

  Widget _idleCard() {
    return _card(
      child: Column(
        children: [
          const Icon(Icons.location_on, size: 65, color: Colors.blue),
          const SizedBox(height: 10),
          _title("Detect Your Location"),
          _subtitle(
              "We'll use your location to show nearby properties and relevant listings"),
          const SizedBox(height: 15),
          _button("Detect My Location", _detectLocation),
        ],
      ),
    );
  }

  Widget _detectingCard() {
    return _card(
      child: Column(
        children: [
          const SizedBox(height: 5),
          const CircularProgressIndicator(strokeWidth: 3),
          const SizedBox(height: 20),
          _title("Detecting Location..."),
          _subtitle("Please wait while we get your current location"),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _deniedCard({required bool permanent}) {
    final isServiceDisabled = _errorMessage?.contains('services are disabled') ?? false;
    
    return _card(
      child: Column(
        children: [
          Icon(
            isServiceDisabled ? Icons.location_off : Icons.location_disabled,
            size: 65,
            color: Colors.red,
          ),
          const SizedBox(height: 10),
          _title(isServiceDisabled 
              ? "Location Services Disabled" 
              : "Location Access Denied"),
          _subtitle(_errorMessage ??
              (permanent
                  ? "Permission permanently denied. Please enable it in app settings."
                  : "Unable to access location. Please enable location services.")),
          const SizedBox(height: 15),
          _button(
            isServiceDisabled 
                ? "Enable Location Services"
                : (permanent ? "Open App Settings" : "Try Again"),
            isServiceDisabled
                ? () async {
                    await Geolocator.openLocationSettings();
                    // Give user time to enable and return
                    await Future.delayed(const Duration(milliseconds: 500));
                    // Retry detection
                    _detectLocation();
                  }
                : (permanent ? _openAppSettings : _detectLocation),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(15),
      ),
      child: child,
    );
  }

  // ── Search section ──────────────────────────────────────────────
  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Search Manually", style: GoogleFonts.inter(fontSize: 16)),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onSubmitted: _submitSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: "Search city, area, or locality",
              hintStyle: GoogleFonts.inter(color: Colors.grey),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchResults = []);
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: _searchResults
            .map((c) => _listTile(
                  icon: Icons.location_city,
                  title: c['city']!,
                  subtitle: c['state']!,
                  onTap: () => _selectCity(c['city']!, c['state']!),
                ))
            .toList(),
      ),
    );
  }

  // ── Recent searches ─────────────────────────────────────────────
  Widget _buildRecentSearches(List<String> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Recent Searches", style: GoogleFonts.inter(fontSize: 16)),
              GestureDetector(
                onTap: () async {
                  for (final item in List.from(items)) {
                    await ref
                        .read(recentSearchesProvider.notifier)
                        .remove(item);
                  }
                },
                child: Text(
                  "Clear all",
                  style: GoogleFonts.inter(
                      fontSize: 13, color: AppColors.secondaryBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items.map((e) => _listTile(
                icon: Icons.history,
                title: e,
                onTap: () => _selectRecent(e),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                  onPressed: () =>
                      ref.read(recentSearchesProvider.notifier).remove(e),
                ),
              )),
        ],
      ),
    );
  }

  Widget _listTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Colors.grey.shade600),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GoogleFonts.inter(fontSize: 15)),
                  if (subtitle != null && subtitle.isNotEmpty)
                    Text(subtitle,
                        style: GoogleFonts.inter(
                            fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  // ── Popular cities ──────────────────────────────────────────────
  Widget _buildPopularCities() {
    final screenWidth = MediaQuery.of(context).size.width;
    // Each card is half the screen minus padding and spacing
    final cardWidth = (screenWidth - 40 - 15) / 2;
    // Font scales with screen width, clamped to a sensible range
    final cityFontSize = (screenWidth * 0.038).clamp(13.0, 16.0);
    final stateFontSize = (screenWidth * 0.030).clamp(11.0, 13.0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Popular Cities",
              style: GoogleFonts.inter(
                  fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 15),
          // Use Wrap instead of GridView so cards size to their content
          Wrap(
            spacing: 15,
            runSpacing: 15,
            children: _allCities.map((c) {
              return GestureDetector(
                onTap: () => _selectCity(c['city']!, c['state']!),
                child: SizedBox(
                  width: cardWidth,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          c['city']!,
                          style: GoogleFonts.inter(
                              fontSize: cityFontSize,
                              fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          c['state']!,
                          style: GoogleFonts.inter(
                              fontSize: stateFontSize, color: Colors.grey),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────
  Widget _orDivider() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text("OR",
              style: GoogleFonts.inter(color: Colors.grey, fontSize: 13)),
        ),
        _divider(),
      ],
    );
  }

  Widget _divider() =>
      Container(width: 100, height: 1, color: Colors.grey.shade300);

  Widget _button(String text, VoidCallback onTap) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 45),
        backgroundColor: Colors.blue,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onTap,
      child: Text(text,
          style: GoogleFonts.inter(color: Colors.white, fontSize: 16)),
    );
  }

  Widget _title(String text) => Text(
        text,
        style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600),
        textAlign: TextAlign.center,
      );

  Widget _subtitle(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          text,
          style: GoogleFonts.inter(fontSize: 14, color: Colors.black54),
          textAlign: TextAlign.center,
        ),
      );
}
