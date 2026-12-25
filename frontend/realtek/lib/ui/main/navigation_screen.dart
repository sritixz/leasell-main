import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:realtek/ui/main/leads/leads_screen.dart';
import 'package:realtek/ui/main/myListings/my_listing_screen.dart';
import 'package:realtek/ui/main/watchlist/watchlist_screen.dart';
import 'package:realtek/ui/main/brokerhood/brokerhood_screen.dart';
import 'package:realtek/utils/app_colors.dart';
import 'package:realtek/data/providers/badge_provider.dart';
import 'home/home_screen.dart';

class NavigationScreen extends ConsumerStatefulWidget {
  final String? successMessage;
  final int initialIndex;
  final List<Widget>? screens;
  
  const NavigationScreen({
    super.key,
    this.successMessage,
    this.initialIndex = 0,
    this.screens,
  });

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  late int _selectedIndex;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _screens = widget.screens ?? [
      const HomeScreen(),
      const MyListingScreen(),
      const LeadsScreen(),
      const WatchlistScreen(),
      const BrokerhoodScreen(),
    ];
    // Clear badge immediately if starting on leads or watchlist tab
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _clearBadgeForIndex(widget.initialIndex);
      if (widget.successMessage != null && widget.successMessage!.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.successMessage!,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            backgroundColor: Colors.green[600],
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    });
  }

  void _clearBadgeForIndex(int index) {
    if (index == 2) {
      ref.read(badgeProvider.notifier).clearLeads();
    } else if (index == 3) {
      ref.read(badgeProvider.notifier).clearWatchlist();
    }
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    _clearBadgeForIndex(index);
  }

  @override
  Widget build(BuildContext context) {
    final badges = ref.watch(badgeProvider);

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        setState(() {
          _selectedIndex = 0;
        });
      },
      child: Scaffold(
        body: _screens[_selectedIndex],

        bottomNavigationBar: SafeArea(
          child: Container(
            height: 80,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFF5F5DC), width: 1.5),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildNavItem(Icons.home_outlined,      'Home',         0),
                _buildNavItem(Icons.assignment_outlined, 'My Listings',  1),
                _buildNavItem(Icons.track_changes,       'My Leads',     2, badgeCount: badges.leads),
                _buildNavItem(Icons.bookmark_outline,    'My Watchlist', 3, badgeCount: badges.watchlist),
                _buildNavItem(Icons.handshake_outlined,  'Brokerhood',   4),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData iconData, String label, int index, {int badgeCount = 0}) {
    final bool isActive = _selectedIndex == index;

    // Colors
    final Color activeBgColor = const Color(0xFFE8F5E9); // Sage-light tint
    final Color activeColor = const Color(0xFF2E7D32); // Forest green
    final Color inactiveColor = AppColors.lightSecondary; // Muted label

    return Expanded(
      child: GestureDetector(
        onTap: () => _onItemTapped(index),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? activeBgColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    iconData,
                    size: 24,
                    color: isActive ? activeColor : inactiveColor,
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -4,
                      right: -6,
                      child: Container(
                        width: 15,
                        height: 15,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Color(0xFFD32F2F), // Rust-red circle
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          badgeCount > 9 ? '9+' : badgeCount.toString(),
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        color: isActive ? activeColor : inactiveColor,
                        fontSize: 10,
                        fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
