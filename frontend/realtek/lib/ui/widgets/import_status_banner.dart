import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/secure_storage_service.dart';
import '../../data/whatsapp_api_service.dart';
import '../../data/providers/listings_provider.dart';
import '../../utils/app_colors.dart';

class ImportStatusBanner extends ConsumerStatefulWidget {
  const ImportStatusBanner({Key? key}) : super(key: key);

  @override
  ConsumerState<ImportStatusBanner> createState() => _ImportStatusBannerState();
}

class _ImportStatusBannerState extends ConsumerState<ImportStatusBanner> {
  ImportJobStatus? _jobStatus;
  Timer? _pollTimer;
  bool _isLoading = true;
  bool _isRetrying = false;

  // ── helpers ──────────────────────────────────────────────────────────────

  Color get _accentColor {
    if (_jobStatus == null) return AppColors.primaryBlue;
    if (_jobStatus!.isDone) return const Color(0xFF16A34A);
    if (_jobStatus!.hasError) return const Color(0xFFDC2626);
    return AppColors.primaryBlue;
  }

  Color get _bgColor {
    if (_jobStatus == null) return Colors.blue[50]!;
    if (_jobStatus!.isDone) return const Color(0xFFF0FDF4);
    if (_jobStatus!.hasError) return const Color(0xFFFEF2F2);
    return const Color(0xFFEFF6FF);
  }

  Color get _borderColor {
    if (_jobStatus == null) return Colors.blue[200]!;
    if (_jobStatus!.isDone) return const Color(0xFFBBF7D0);
    if (_jobStatus!.hasError) return const Color(0xFFFECACA);
    return const Color(0xFFBFDBFE);
  }

  String get _titleText {
    if (_jobStatus == null) return 'Importing...';
    if (_jobStatus!.isDone) return 'Import Complete!';
    if (_jobStatus!.hasError) {
      // Check errorCode first for precise detection
      if (_jobStatus!.errorCode == 'AI_CREDITS_EXHAUSTED') return 'AI Credits Exhausted';
      if (_jobStatus!.errorCode == 'AI_RATE_LIMITED') return 'AI Service Busy';
      final msg = _jobStatus!.error ?? '';
      if (msg.contains('connect') || msg.contains('internet')) return 'Connection Problem';
      if (msg.contains('ZIP') || msg.contains('chat file')) return 'Invalid File';
      if (msg.contains('AI') || msg.contains('processing')) return 'AI Processing Failed';
      if (msg.contains('save') || msg.contains('extracted')) return 'Could Not Save';
      if (msg.contains('session') || msg.contains('log')) return 'Session Expired';
      return 'Import Failed';
    }
    return 'Importing Listings...';
  }

  IconData get _titleIcon {
    if (_jobStatus == null) return Icons.cloud_upload_outlined;
    if (_jobStatus!.isDone) return Icons.check_circle_rounded;
    if (_jobStatus!.hasError) {
      if (_jobStatus!.errorCode == 'AI_CREDITS_EXHAUSTED') {
        return Icons.account_balance_wallet_outlined;
      }
      return Icons.error_outline_rounded;
    }
    return Icons.cloud_upload_outlined;
  }

  // ── lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _checkForActiveJob();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkForActiveJob() async {
    final storage = SecureStorageService();
    final jobId = await storage.readImportJobId();

    if (jobId == null || jobId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final token = await storage.readToken();
    if (token == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final status = await WhatsAppApiService.getJobStatus(jobId: jobId, token: token);

    if (status == null) {
      await storage.deleteImportJobId();
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (mounted) {
      setState(() {
        _jobStatus = status;
        _isLoading = false;
      });
    }

    if (status.isProcessing) {
      _startPolling(jobId, token);
    } else if (status.isDone) {
      ref.read(userListingsProvider.notifier).loadListings();
      // Done banner stays until user dismisses it — don't auto-clear
    }
    // Errors stay visible until the user acts
  }

  void _startPolling(String jobId, String token) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted) { timer.cancel(); return; }

      final status = await WhatsAppApiService.getJobStatus(jobId: jobId, token: token);

      if (!mounted) { timer.cancel(); return; }

      if (status == null) {
        timer.cancel();
        await SecureStorageService().deleteImportJobId();
        setState(() => _jobStatus = null);
        return;
      }

      setState(() => _jobStatus = status);

      if (status.isDone) {
        timer.cancel();
        ref.read(userListingsProvider.notifier).loadListings();
      } else if (status.hasError) {
        timer.cancel();
      }
    });
  }

  Future<void> _retryJob() async {
    if (_jobStatus == null) return;
    setState(() => _isRetrying = true);

    final storage = SecureStorageService();
    final jobId = await storage.readImportJobId();
    final token = await storage.readToken() ?? '';

    if (jobId == null || jobId.isEmpty) {
      if (mounted) setState(() => _isRetrying = false);
      return;
    }

    final success = await WhatsAppApiService.retryJob(jobId: jobId, token: token);

    if (!mounted) return;

    if (success) {
      setState(() {
        _isRetrying = false;
        // Optimistically reset to processing so the UI updates immediately
        _jobStatus = ImportJobStatus(
          status: 'processing',
          step: 'parsing',
          userId: _jobStatus!.userId,
          totalLines: _jobStatus!.totalLines,
          truncatedLines: _jobStatus!.truncatedLines,
          truncationDays: _jobStatus!.truncationDays,
          saved: 0,
          duplicates: 0,
          total: 0,
          retryable: false,
          startedAt: DateTime.now(),
        );
      });
      _startPolling(jobId, token);
    } else {
      setState(() => _isRetrying = false);
      // Show a snackbar — the job is gone, user needs to re-upload
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not retry this job. Please start a new import.',
              style: GoogleFonts.inter(fontSize: 13),
            ),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 4),
          ),
        );
        await _dismissBanner();
      }
    }
  }

  Future<void> _dismissBanner() async {
    _pollTimer?.cancel();
    await SecureStorageService().deleteImportJobId();
    if (mounted) setState(() => _jobStatus = null);
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _jobStatus == null) return const SizedBox.shrink();

    final status = _jobStatus!;
    final isParsing = status.step == 'parsing';
    final parseBarValue = status.parseTotalChunks > 0
        ? (status.parseChunksDone / status.parseTotalChunks).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _accentColor.withOpacity(0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 0),
            child: Row(
              children: [
                Icon(_titleIcon, color: _accentColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _titleText,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _accentColor,
                    ),
                  ),
                ),
                // Only show close on done or error
                if (status.isDone || status.hasError)
                  GestureDetector(
                    onTap: _dismissBanner,
                    child: Icon(Icons.close_rounded,
                        size: 20, color: Colors.grey[500]),
                  ),
              ],
            ),
          ),

          // ── Body ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── PROCESSING ──────────────────────────────────────────
                if (status.isProcessing) ...[
                  // Step label
                  Text(
                    status.stepLabel,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E3A5F),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Overall progress bar — label + % on one line, bar below
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Overall progress',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        status.progress > 0
                            ? '${(status.progress * 100).toInt()}%'
                            : '—',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: status.progress > 0 ? status.progress : null,
                      minHeight: 7,
                      backgroundColor: Colors.blue[100],
                      valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.primaryBlue),
                    ),
                  ),

                  // Real-time AI parsing sub-bar
                  if (isParsing) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'AI parsing',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A3A5C),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${status.parseProgress}%',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1565C0),
                              ),
                            ),
                            if (status.parseTotalChunks > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                '(${status.parseChunksDone}/${status.parseTotalChunks} chunks)',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: status.parseTotalChunks > 0
                            ? parseBarValue
                            : null,
                        minHeight: 9,
                        backgroundColor: Colors.blue[100],
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF1565C0)),
                      ),
                    ),
                  ],

                  // Step checklist
                  const SizedBox(height: 12),
                  _stepRow('uploading', 'Upload to cloud',
                      status.s3Key != null, status.step),
                  _stepRow(
                    'truncating',
                    'Filter by date range',
                    ['truncated', 'parsing', 'saving', 'done']
                        .contains(status.step),
                    status.step,
                  ),
                  _stepRow(
                    'parsing',
                    'AI extraction',
                    ['saving', 'done'].contains(status.step),
                    status.step,
                  ),
                  _stepRow(
                    'saving',
                    'Save listings',
                    status.step == 'done',
                    status.step,
                  ),

                  const SizedBox(height: 8),
                  Text(
                    'You can continue using the app.',
                    style: GoogleFonts.inter(
                        fontSize: 11, color: Colors.grey[500]),
                  ),
                ],

                // ── DONE ────────────────────────────────────────────────
                if (status.isDone) ...[
                  _doneRow('✅', '${status.saved} Records Imported'),
                  if (status.duplicates > 0) ...[
                    const SizedBox(height: 4),
                    _doneRow('🔄', '${status.duplicates} duplicates skipped'),
                  ],
                  if (status.quotaLimited > 0) ...[
                    const SizedBox(height: 4),
                    _doneRow('⚠️', '${status.quotaLimited} quota limited'),
                  ],
                  // ── Classification summary for author's own listings ──
                  if (status.ownAvailabilities > 0 || status.ownRequirements > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFD9F5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person, color: Color(0xFF1A3A5C), size: 15),
                              const SizedBox(width: 6),
                              Text(
                                'Your Listings',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1A3A5C),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (status.ownAvailabilities > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 21, bottom: 3),
                              child: Row(
                                children: [
                                  Icon(Icons.home_outlined, size: 14, color: Colors.green[700]),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${status.ownAvailabilities} Availabilit${status.ownAvailabilities == 1 ? 'y' : 'ies'} Created',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.green[800],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (status.ownRequirements > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 21, bottom: 3),
                              child: Row(
                                children: [
                                  Icon(Icons.search, size: 14, color: Colors.blue[700]),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${status.ownRequirements} Requirement${status.ownRequirements == 1 ? '' : 's'} Created',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue[800],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (status.saved == 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange[200]!),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Colors.orange[800]),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _getZeroSavedExplanation(),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: Colors.orange[900],
                                fontWeight: FontWeight.w500,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],

                // ── ERROR ────────────────────────────────────────────────
                if (status.hasError) ...[
                  Text(
                    status.error ??
                        'Something went wrong. Please try again.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: Colors.red[900],
                      height: 1.4,
                    ),
                  ),
                  if (status.retryable) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Your file is safe in the cloud — no need to re-upload.',
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.red[400]),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (status.retryable)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isRetrying ? null : _retryJob,
                        icon: _isRetrying
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          _isRetrying ? 'Retrying...' : 'Try Again',
                          style: GoogleFonts.inter(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange[700],
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              Colors.orange[300],
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                      ),
                    )
                  else
                    // Non-retryable: just dismiss — user needs a fresh upload
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _dismissBanner,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          side: BorderSide(color: Colors.red[300]!),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          'Dismiss',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.red[700],
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepRow(
      String stepKey, String label, bool completed, String currentStep) {
    final isActive = currentStep == stepKey;
    final Color color = completed
        ? const Color(0xFF16A34A)
        : isActive
            ? AppColors.primaryBlue
            : Colors.grey[400]!;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (isActive && !completed)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 1.8, color: color),
            )
          else
            Icon(
              completed
                  ? Icons.check_circle_rounded
                  : isActive
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
              size: 16,
              color: color,
            ),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight:
                  isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive
                  ? const Color(0xFF1A1A1A)
                  : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  String _getZeroSavedExplanation() {
    if (_jobStatus == null) return '';
    final status = _jobStatus!;
    if (status.total == 0) {
      if (status.noMessagesInDateRange) {
        return 'No messages found in selected date range.';
      } else {
        return 'No listings detected in chat.';
      }
    } else {
      if (status.duplicates == status.total) {
        return 'All listings were duplicates.';
      } else if (status.quotaLimited > 0 && status.duplicates + status.quotaLimited == status.total) {
        return 'All listings skipped due to subscription limit.';
      } else {
        return 'No new listings saved.';
      }
    }
  }

  Widget _doneRow(String emoji, String text) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF15803D),
          ),
        ),
      ],
    );
  }
}
