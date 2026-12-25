import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../utils/app_colors.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  bool _nlMode = true;
  List<String> _recentSearches = [];

  static const _prefsKey = 'recent_searches';
  static const _maxRecent = 10;

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _recentSearches = prefs.getStringList(_prefsKey) ?? [];
    });
  }

  Future<void> _saveSearch(String query) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = [query, ..._recentSearches.where((s) => s != query)]
        .take(_maxRecent)
        .toList();
    await prefs.setStringList(_prefsKey, updated);
    setState(() => _recentSearches = updated);
  }

  Future<void> _removeSearch(String query) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = _recentSearches.where((s) => s != query).toList();
    await prefs.setStringList(_prefsKey, updated);
    setState(() => _recentSearches = updated);
  }

  Future<void> _clearAllSearches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    setState(() => _recentSearches = []);
  }

  void _submit(String query, {bool? forceNl}) async {
    if (query.trim().isEmpty) return;
    await _saveSearch(query.trim());
    if (!mounted) return;
    Navigator.pushNamed(context, '/searchResult', arguments: {
      'query': query.trim(),
      'nl': forceNl ?? _nlMode,
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSearchBar(context),
              // NL mode toggle
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 4),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _nlMode = !_nlMode),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _nlMode ? AppColors.primaryBlue.withValues(alpha: 0.1) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _nlMode ? AppColors.primaryBlue : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 14,
                              color: _nlMode ? AppColors.primaryBlue : Colors.grey,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              "AI Search",
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _nlMode ? AppColors.primaryBlue : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _nlMode ? "Try: \"2BHK rent Indiranagar under 30k\"" : "Keyword search",
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.grey.shade500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Recent Searches
              if (_recentSearches.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sectionTitle("Recent Searches"),
                    GestureDetector(
                      onTap: _clearAllSearches,
                      child: Text(
                        "Clear all",
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ..._recentSearches.map(
                  (e) => _RecentItem(
                    text: e,
                    onTap: () => _submit(e),
                    onDelete: () => _removeSearch(e),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              _sectionTitle("Popular Searches"),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ChipItem(text: "2BHK Rent Blr", onTap: () => _submit("2BHK for rent in Bangalore")),
                  _ChipItem(text: "3BHK Sale", onTap: () => _submit("3BHK apartment for sale")),
                  _ChipItem(text: "Villa Rent", onTap: () => _submit("villa for rent")),
                  _ChipItem(text: "Office Space", onTap: () => _submit("office space for rent")),
                  _ChipItem(text: "Plot Sale", onTap: () => _submit("plot for sale")),
                  _ChipItem(text: "PG Rooms", onTap: () => _submit("PG accommodation")),
                ],
              ),
              const SizedBox(height: 24),

              _sectionTitle("Suggestions"),
              const SizedBox(height: 16),

              ...[
                ("🏡", "2BHK Apartments", "Property", "2BHK apartment for sale"),
                ("🏢", "3BHK Apartments", "Property", "3BHK apartment for sale"),
                ("🏘️", "Villa Properties", "Property", "villa for sale"),
                ("📍", "Indiranagar", "Location", "properties in Indiranagar"),
                ("📍", "Koramangala", "Location", "properties in Koramangala"),
                ("📍", "Whitefield", "Location", "properties in Whitefield"),
                ("💰", "₹40–50 Lakhs", "Budget", "properties between 40 to 50 lakhs"),
                ("💰", "₹50–75 Lakhs", "Budget", "properties between 50 to 75 lakhs"),
              ].map((s) => _Suggestion(
                    icon: s.$1,
                    title: s.$2,
                    tag: s.$3,
                    onTap: () => _submit(s.$4),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, size: 22),
        ),
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: _submit,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: _nlMode
                          ? "e.g. 2BHK rent Indiranagar under 30k…"
                          : "Search properties, locations…",
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.mic_none_rounded, size: 22),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
    );
  }
}

// ------------------------------------------------------
// WIDGETS
// ------------------------------------------------------

class _RecentItem extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const _RecentItem({required this.text, this.onTap, this.onDelete});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap ??
          () => Navigator.pushNamed(context, '/searchResult',
              arguments: {'query': text, 'nl': true}),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.history, size: 18, color: Colors.grey.shade600),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 14))),
            if (onDelete != null)
              GestureDetector(
                onTap: onDelete,
                child: Icon(Icons.close, size: 16, color: Colors.grey.shade400),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChipItem extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;

  const _ChipItem({required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: GoogleFonts.inter(fontSize: 14)),
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  final String icon;
  final String title;
  final String tag;
  final VoidCallback? onTap;

  const _Suggestion({
    required this.icon,
    required this.title,
    required this.tag,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tagColor = tag == "Budget"
        ? Colors.green.shade50
        : tag == "Location"
            ? Colors.blue.shade50
            : Colors.purple.shade50;

    final tagTextColor = tag == "Budget"
        ? Colors.green
        : tag == "Location"
            ? Colors.blue
            : Colors.purple;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 22),
        child: Row(
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: GoogleFonts.inter(fontSize: 15))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: tagColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                tag,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tagTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
