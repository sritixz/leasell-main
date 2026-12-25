import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/providers/watchlist_provider.dart';
import '../../data/providers/user_profile_provider.dart';
import '../../utils/app_colors.dart';

class SaveToWatchlistButton extends ConsumerStatefulWidget {
  final String entryId;
  final String entryModel; // 'Listing', 'Lead', 'Match'
  final String source; // 'feed', 'matches', 'listings', 'advertising'
  final bool isCompact; // If true, shows icon only; if false, shows icon + text
  final bool initialSavedState; // Initial saved state if known
  /// The contact phone of the listing owner. When this matches the logged-in
  /// user's phone the button is hidden (you can't save your own listing).
  final String ownerPhone;

  const SaveToWatchlistButton({
    super.key,
    required this.entryId,
    required this.entryModel,
    required this.source,
    this.isCompact = false,
    this.initialSavedState = false,
    this.ownerPhone = '',
  });

  @override
  ConsumerState<SaveToWatchlistButton> createState() => _SaveToWatchlistButtonState();
}

class _SaveToWatchlistButtonState extends ConsumerState<SaveToWatchlistButton> {
  bool _isSaved = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.initialSavedState;
    _checkWatchlistStatus();
  }

  Future<void> _checkWatchlistStatus() async {
    try {
      final apiService = ref.read(watchlistApiServiceProvider);
      final isInWatchlist = await apiService.checkWatchlist(
        entryId: widget.entryId,
        entryModel: widget.entryModel,
      );
      if (mounted) {
        setState(() {
          _isSaved = isInWatchlist;
        });
      }
    } catch (e) {
      // Silent fail for check
    }
  }

  Future<void> _toggleWatchlist() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final apiService = ref.read(watchlistApiServiceProvider);

      if (_isSaved) {
        // Need to find the watchlist entry ID to remove it
        // For now, we'll refresh the watchlist to get the ID
        final watchlistResponse = await apiService.getWatchlist(page: 1, limit: 100);
        final entries = watchlistResponse['data'] as List;
        final matchingEntry = entries.firstWhere(
          (entry) => entry['entryId'] == widget.entryId && entry['entryModel'] == widget.entryModel,
          orElse: () => null,
        );

        if (matchingEntry != null) {
          await apiService.removeFromWatchlist(matchingEntry['_id']);
          ref.read(watchlistCountProvider.notifier).decrement();
          
          if (mounted) {
            setState(() {
              _isSaved = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Removed from Watchlist',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                backgroundColor: Colors.orange[600],
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                margin: const EdgeInsets.all(16),
              ),
            );
          }
        }
      } else {
        // Add to watchlist
        await apiService.addToWatchlist(
          entryId: widget.entryId,
          entryModel: widget.entryModel,
          source: widget.source,
        );
        ref.read(watchlistCountProvider.notifier).increment();
        
        if (mounted) {
          setState(() {
            _isSaved = true;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Saved to Watchlist',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              backgroundColor: Colors.green[600],
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              margin: const EdgeInsets.all(16),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceAll('Exception: ', ''),
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            backgroundColor: Colors.red[600],
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hide the button if this listing belongs to the current user
    // (matched by phone number).
    if (widget.ownerPhone.isNotEmpty) {
      final profileAsync = ref.watch(userProfileProvider);
      final myPhone = profileAsync.value?.phone ?? '';
      if (myPhone.isNotEmpty && _normalisePhone(myPhone) == _normalisePhone(widget.ownerPhone)) {
        return const SizedBox.shrink();
      }
    }

    if (widget.isCompact) {
      // Icon-only button
      return GestureDetector(
        onTap: _isLoading ? null : _toggleWatchlist,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _isSaved ? const Color(0xFFEF4444).withOpacity(0.12) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _isSaved ? const Color(0xFFEF4444) : const Color(0xFFE0E0E0),
              width: 1.5,
            ),
          ),
          child: _isLoading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.secondaryBlue,
                  ),
                )
              : Icon(
                  _isSaved ? Icons.bookmark : Icons.bookmark_outline,
                  size: 18,
                  color: _isSaved ? const Color(0xFFEF4444) : const Color(0xFF666666),
                ),
        ),
      );
    } else {
      // Full button with text
      return GestureDetector(
        onTap: _isLoading ? null : _toggleWatchlist,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _isSaved ? const Color(0xFFEF4444).withOpacity(0.12) : AppColors.secondaryBlue.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isSaved ? const Color(0xFFEF4444).withOpacity(0.3) : AppColors.secondaryBlue.withOpacity(0.3),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isLoading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _isSaved ? const Color(0xFFEF4444) : AppColors.secondaryBlue,
                  ),
                )
              else
                Icon(
                  _isSaved ? Icons.bookmark : Icons.bookmark_outline,
                  size: 16,
                  color: _isSaved ? const Color(0xFFEF4444) : AppColors.secondaryBlue,
                ),
              const SizedBox(width: 6),
              Text(
                _isSaved ? 'Saved' : 'Save',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _isSaved ? const Color(0xFFEF4444) : AppColors.secondaryBlue,
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  /// Strip all non-digit characters and the leading 91 country code so
  /// "+91 98765 43210" == "9876543210".
  String _normalisePhone(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    return digits;
  }
}
