import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../data/secure_storage_service.dart';
import '../../../data/whatsapp_api_service.dart';
import '../../../utils/app_colors.dart';
import 'package:dio/dio.dart';

/// Describes how much of the chat the user wants to parse.
class ChatTruncationOption {
  final String id;
  final String label;
  final String subtitle;
  final String emoji;
  final int days;
  final bool isRecommended;

  const ChatTruncationOption({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.emoji,
    required this.days,
    this.isRecommended = false,
  });
}

const List<ChatTruncationOption> kTruncationOptions = [
  ChatTruncationOption(
    id: 'days_1',
    label: 'Last 1 day',
    subtitle: 'From 1 day before the latest message',
    emoji: '⚡',
    days: 1,
  ),
  ChatTruncationOption(
    id: 'days_2',
    label: 'Last 2 days',
    subtitle: 'From 2 days before the latest message',
    emoji: '🕐',
    days: 2,
  ),
  ChatTruncationOption(
    id: 'days_7',
    label: 'Last 7 days',
    subtitle: 'From 7 days before the latest message',
    emoji: '📅',
    days: 7,
  ),
  ChatTruncationOption(
    id: 'days_14',
    label: 'Last 14 days',
    subtitle: 'From 14 days before the latest message',
    emoji: '📆',
    days: 14,
    isRecommended: true,
  ),
  ChatTruncationOption(
    id: 'days_21',
    label: 'Last 21 days',
    subtitle: 'From 21 days before the latest message',
    emoji: '🗓️',
    days: 21,
  ),
];

/// Shows truncation options, uploads raw zip to backend, and polls job status.
/// All processing (truncation + parsing) happens server-side.
class WhatsAppImportOptionsScreen extends StatefulWidget {
  final String filePath;

  const WhatsAppImportOptionsScreen({Key? key, required this.filePath})
      : super(key: key);

  @override
  State<WhatsAppImportOptionsScreen> createState() =>
      _WhatsAppImportOptionsScreenState();
}

class _WhatsAppImportOptionsScreenState
    extends State<WhatsAppImportOptionsScreen> {
  String _selectedId = 'days_14';

  // Processing state
  bool _isUploading = false;
  bool _isPolling = false;
  bool _isDone = false;
  bool _hasError = false;
  String _errorMessage = '';
  String? _errorCode;
  bool _retryable = false;
  String? _jobId;
  CancelToken? _cancelToken;
  Timer? _pollTimer;

  // Status tracking
  String _currentStep = '';
  String _stepLabel = 'Ready to upload';
  double _progress = 0.0;
  double _uploadProgress = 0.0;
  int _saved = 0;
  int _duplicates = 0;
  int _total = 0;
  int _totalLines = 0;
  int _truncatedLines = 0;
  String? _s3Key;
  bool _lineLimitDialogShown = false; // guard: show 30k-limit dialog only once
  int _parseProgress = 0;      // 0–100, real-time during parsing step
  int _parseChunksDone = 0;
  int _parseTotalChunks = 0;
  int _quotaLimited = 0;
  bool _noMessagesInDateRange = false;
  int _savedAvailabilities = 0;
  int _savedRequirements = 0;
  int _ownAvailabilities = 0;
  int _ownRequirements = 0;

  // File info
  late String _fileName;
  late int _fileSize;

  ChatTruncationOption get _selected =>
      kTruncationOptions.firstWhere((o) => o.id == _selectedId);

  @override
  void initState() {
    super.initState();
    _fileName = widget.filePath.split('/').last;
    final file = File(widget.filePath);
    _fileSize = file.existsSync() ? file.lengthSync() : 0;

    // Check file size immediately
    if (_fileSize > 10 * 1024 * 1024) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          _hasError = true;
          _errorMessage =
              'File size (${(_fileSize / (1024 * 1024)).toStringAsFixed(2)}MB) exceeds the 10MB limit. Please select a smaller export.';
          _retryable = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Screen disposed');
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startUpload() async {
    if (_fileSize > 10 * 1024 * 1024) {
      setState(() {
        _hasError = true;
        _errorMessage =
            'File size (${(_fileSize / (1024 * 1024)).toStringAsFixed(2)}MB) exceeds the 10MB limit. Please select a smaller export.';
        _retryable = false;
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _hasError = false;
      _errorMessage = '';
      _stepLabel = 'Uploading file...';
      _progress = 0.0;
      _uploadProgress = 0.0;
    });

    try {
      final storage = SecureStorageService();
      final token = await storage.readToken();
      if (token == null || token.isEmpty) {
        throw Exception('Authentication required. Please login again.');
      }

      _cancelToken = CancelToken();

      final result = await WhatsAppApiService.processWhatsAppZipAsync(
        filePath: widget.filePath,
        token: token,
        truncationDays: _selected.days,
        cancelToken: _cancelToken,
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _uploadProgress = p;
            _stepLabel = 'Uploading... ${(p * 100).toInt()}%';
            _progress = p * 0.1; // Upload is first 10% of total progress
          });
        },
      );

      if (!mounted) return;

      _jobId = result.jobId;
      await storage.saveImportJobId(result.jobId);

      setState(() {
        _isUploading = false;
        _isPolling = true;
        _stepLabel = 'File uploaded. Processing started...';
        _progress = 0.15;
      });

      // Start polling for job status
      _startPolling(token);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _hasError = true;
        _errorMessage = _friendlyUploadError(e);
        _retryable = true;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (msg == 'cancelled') return;
      setState(() {
        _isUploading = false;
        _hasError = true;
        _errorMessage = msg;
        _retryable = true;
      });
    }
  }

  /// Converts a Dio upload exception into a plain-language message.
  String _friendlyUploadError(DioException e) {
    if (e.type == DioExceptionType.cancel) return 'cancelled';
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'The upload timed out. Please check your internet connection and try again.';
    }
    if (e.type == DioExceptionType.receiveTimeout) {
      return 'The server took too long to respond. Please try again in a moment.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Could not connect to the server. Please check your internet connection and try again.';
    }
    final status = e.response?.statusCode;
    final _respData = e.response?.data;
    final serverMsg = _respData is Map ? _respData['message']?.toString() : null;
    if (status == 401) {
      return 'Your session has expired. Please log out and log in again.';
    }
    if (status == 413) {
      return 'The file is too large to upload. Please select a smaller WhatsApp export.';
    }
    if (status == 400 && serverMsg != null && serverMsg.isNotEmpty) {
      // Backend already sends a clean message for 400s
      return serverMsg;
    }
    if (status != null && status >= 500) {
      return 'The server ran into a problem. Please try again in a few minutes.';
    }
    return 'The upload failed. Please check your connection and try again.';
  }

  void _startPolling(String token) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted || _jobId == null) return;
      await _checkJobStatus(token);
    });
    // Immediate first check
    _checkJobStatus(token);
  }

  Future<void> _checkJobStatus(String token) async {
    if (_jobId == null) return;

    final status = await WhatsAppApiService.getJobStatus(
      jobId: _jobId!,
      token: token,
    );

    if (!mounted || status == null) return;

    setState(() {
      _currentStep = status.step;
      _stepLabel = status.stepLabel;
      _progress = status.progress;
      _totalLines = status.totalLines;
      _truncatedLines = status.truncatedLines;
      _saved = status.saved;
      _duplicates = status.duplicates;
      _total = status.total;
      _s3Key = status.s3Key;
      _parseProgress = status.parseProgress;
      _parseChunksDone = status.parseChunksDone;
      _parseTotalChunks = status.parseTotalChunks;
      _quotaLimited = status.quotaLimited;
      _noMessagesInDateRange = status.noMessagesInDateRange;
      _savedAvailabilities = status.savedAvailabilities;
      _savedRequirements = status.savedRequirements;
      _ownAvailabilities = status.ownAvailabilities;
      _ownRequirements = status.ownRequirements;
    });

    // Show the 30 000-line limit dialog once when the backend first reports it
    if (status.lineLimitApplied && !_lineLimitDialogShown && mounted) {
      _lineLimitDialogShown = true;
      _showLineLimitDialog(status.truncatedLines);
    }

    if (status.isDone) {
      _pollTimer?.cancel();
      setState(() {
        _isPolling = false;
        _isDone = true;
      });
    } else if (status.hasError) {
      _pollTimer?.cancel();
      setState(() {
        _isPolling = false;
        _hasError = true;
        _errorMessage = status.error ?? 'Something went wrong. Please try again.';
        _errorCode = status.errorCode;
        _retryable = status.retryable;
      });
    }
  }

  void _showLineLimitDialog(int cappedLines) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Text('⚠️', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Chat Too Large',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Your selected date range contains more than 30,000 lines of chat. '
          'Only the latest 30,000 lines will be parsed.\n\n'
          'To process more listings, choose a shorter time range.',
          style: GoogleFonts.inter(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'OK, Continue',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _retryJob() async {
    if (_jobId == null) {
      // No job ID — just re-upload
      _startUpload();
      return;
    }

    setState(() {
      _hasError = false;
      _errorMessage = '';
      _isPolling = true;
      _stepLabel = 'Retrying...';
    });

    final storage = SecureStorageService();
    final token = await storage.readToken() ?? '';

    final success = await WhatsAppApiService.retryJob(
      jobId: _jobId!,
      token: token,
    );

    if (!mounted) return;

    if (success) {
      _startPolling(token);
    } else {
      // Retry endpoint failed — try re-uploading
      setState(() {
        _isPolling = false;
        _jobId = null;
      });
      _startUpload();
    }
  }

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil('/navigation', (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isProcessing = _isUploading || _isPolling;
    final showOptions = !isProcessing && !_isDone && !_hasError;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            if (isProcessing) {
              _cancelToken?.cancel('User cancelled');
              _pollTimer?.cancel();
            }
            if (_isDone) {
              _goHome();
            } else {
              Navigator.pop(context, false);
            }
          },
        ),
        title: Text(
          'Import WhatsApp Chat',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── File info card ──
            _buildFileInfoCard(),

            if (showOptions) ...[
              // ── Header info card ──
              _buildInfoCard(),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Select time range',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // ── Options list ──
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: kTruncationOptions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final opt = kTruncationOptions[i];
                    final isSelected = opt.id == _selectedId;
                    return _OptionTile(
                      option: opt,
                      isSelected: isSelected,
                      onTap: () => setState(() => _selectedId = opt.id),
                    );
                  },
                ),
              ),
            ],

            // ── Processing status ──
            if (isProcessing) ...[
              const SizedBox(height: 24),
              _buildProcessingStatus(),
              const Spacer(),
            ],

            // ── Done state ──
            if (_isDone) ...[
              const SizedBox(height: 24),
              _buildDoneStatus(),
              const Spacer(),
            ],

            // ── Error state ──
            if (_hasError && !isProcessing && !_isDone) ...[
              const SizedBox(height: 24),
              _buildErrorStatus(),
              const Spacer(),
            ],

            // ── Bottom action bar ──
            _buildBottomBar(showOptions, isProcessing),
          ],
        ),
      ),
    );
  }

  Widget _buildFileInfoCard() {
    final fileSizeMB = (_fileSize / (1024 * 1024)).toStringAsFixed(2);
    final isTooLarge = _fileSize > 10 * 1024 * 1024;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isTooLarge ? Colors.red[50] : const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isTooLarge ? Colors.red[300]! : const Color(0xFFE4E7EC),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.folder_zip,
              size: 36,
              color: isTooLarge ? Colors.red : AppColors.primaryBlue,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _fileName,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${fileSizeMB}MB${isTooLarge ? " (exceeds 10MB limit)" : ""}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: isTooLarge ? Colors.red[700] : Colors.grey[600],
                      fontWeight: isTooLarge ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            if (_s3Key != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_done, size: 14, color: Colors.green[700]),
                    const SizedBox(width: 4),
                    Text(
                      'Stored',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.green[700],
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

  Widget _buildInfoCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F7FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFD9F5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('💡', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'How much of the chat should be parsed?',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1A3A5C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The file will be uploaded as-is and processed on our servers. Only messages from your selected time range will be parsed.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF3A6A9C),
                      height: 1.4,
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

  Widget _buildProcessingStatus() {
    final bool isParsing = _currentStep == 'parsing';
    final double parseBarValue = (_parseTotalChunks > 0)
        ? (_parseChunksDone / _parseTotalChunks).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Current step label ──
          Text(
            _stepLabel,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 16),

          // ── Overall step progress bar (indeterminate while not done) ──
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              minHeight: 10,
              backgroundColor: Colors.grey[200],
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.primaryBlue),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(_progress * 100).toInt()}% overall',
            style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[600]),
          ),

          // ── Real-time AI parsing progress bar ──
          if (isParsing) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'AI parsing progress',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A3A5C),
                  ),
                ),
                Text(
                  _parseTotalChunks > 0
                      ? '$_parseChunksDone / $_parseTotalChunks chunks'
                      : 'Starting...',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _parseTotalChunks > 0 ? parseBarValue : null,
                minHeight: 12,
                backgroundColor: Colors.blue[100],
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Color(0xFF1565C0)),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$_parseProgress% complete',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1565C0),
                  ),
                ),
                if (_parseTotalChunks > 0)
                  Text(
                    '${(_parseTotalChunks - _parseChunksDone).clamp(0, _parseTotalChunks)} chunks remaining',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: Colors.grey[500],
                    ),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 24),

          // ── Step checklist ──
          _buildStepRow('uploading', 'Upload to cloud', _s3Key != null),
          _buildStepRow('truncating', 'Filter by date range (${_selected.label})',
              _currentStep == 'truncated' || _currentStep == 'parsing' || _currentStep == 'saving' || _currentStep == 'done'),
          _buildStepRow('parsing', 'AI extraction',
              _currentStep == 'saving' || _currentStep == 'done'),
          _buildStepRow('saving', 'Save listings',
              _currentStep == 'done'),

          if (_totalLines > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _lineLimitDialogShown ? Colors.orange[50] : Colors.blue[50],
                borderRadius: BorderRadius.circular(10),
                border: _lineLimitDialogShown
                    ? Border.all(color: Colors.orange.shade200)
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    _lineLimitDialogShown ? Icons.warning_amber_rounded : Icons.info_outline,
                    size: 16,
                    color: _lineLimitDialogShown ? Colors.orange[700] : Colors.blue[700],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _lineLimitDialogShown
                          ? 'Total: $_totalLines lines → capped at 30,000 for parsing'
                          : 'Total: $_totalLines lines${_truncatedLines > 0 ? ' → $_truncatedLines after filtering' : ''}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: _lineLimitDialogShown ? Colors.orange[800] : Colors.blue[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepRow(String stepKey, String label, bool completed) {
    final isActive = _currentStep == stepKey;
    final Color color;
    final IconData icon;

    if (completed) {
      color = Colors.green;
      icon = Icons.check_circle;
    } else if (isActive) {
      color = AppColors.primaryBlue;
      icon = Icons.radio_button_checked;
    } else {
      color = Colors.grey[400]!;
      icon = Icons.radio_button_unchecked;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (isActive && !completed)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive ? AppColors.dark : Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  String _getZeroSavedExplanation() {
    if (_total == 0) {
      if (_noMessagesInDateRange) {
        return 'No chat messages were found in the selected date range (${_selected.label}). Since there was no text in this range to analyze, the AI couldn’t extract any listings. Try selecting a wider date range and processing the chat again.';
      } else {
        return 'The AI parsed the chat messages but did not detect any real estate listings. Please verify that this chat contains property details with prices, locations, or configurations.';
      }
    } else {
      if (_duplicates == _total) {
        return 'All $_total extracted listings are already saved in your account. The system skipped them to prevent duplicate entries.';
      } else if (_quotaLimited > 0 && _duplicates + _quotaLimited == _total) {
        return 'All $_total extracted listings were skipped because you have reached your subscription limit. Please upgrade your plan or delete older listings to import new ones.';
      } else if (_quotaLimited > 0) {
        return 'No listings were saved. $_duplicates were duplicates, and the remaining $_quotaLimited listings were skipped because you reached your subscription limit.';
      } else {
        return 'No new listings were saved. All extracted listings were either duplicates or skipped.';
      }
    }
  }

  Widget _buildDoneStatus() {
    final bool hasOwnListings = _ownAvailabilities > 0 || _ownRequirements > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green[200]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green[600], size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Import Complete!',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.green[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatRow('✅', '$_saved Records Imported', ''),
            if (_duplicates > 0) ...[
              const SizedBox(height: 8),
              _buildStatRow('🔄', 'Duplicates skipped', '$_duplicates'),
            ],
            if (_quotaLimited > 0) ...[
              const SizedBox(height: 8),
              _buildStatRow('⚠️', 'Quota limit skipped', '$_quotaLimited'),
            ],
            // ── Classification summary for author's own listings ──
            if (hasOwnListings) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F7FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFD9F5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person, color: Color(0xFF1A3A5C), size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Your Listings',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1A3A5C),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_ownAvailabilities > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            const SizedBox(width: 26),
                            Icon(Icons.home_outlined, size: 16, color: Colors.green[700]),
                            const SizedBox(width: 6),
                            Text(
                              '$_ownAvailabilities Availabilit${_ownAvailabilities == 1 ? 'y' : 'ies'} Created',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.green[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_ownRequirements > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            const SizedBox(width: 26),
                            Icon(Icons.search, size: 16, color: Colors.blue[700]),
                            const SizedBox(width: 6),
                            Text(
                              '$_ownRequirements Requirement${_ownRequirements == 1 ? '' : 's'} Created',
                              style: GoogleFonts.inter(
                                fontSize: 13,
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
            if (_total == 0 || _saved == 0) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED), // Warm orange light
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.info_outline, color: Color(0xFFC2410C), size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Why 0 listings?',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFC2410C),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _getZeroSavedExplanation(),
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF7C2D12),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_s3Key != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.cloud_done, size: 16, color: Colors.green[800]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Original file stored securely in cloud',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.green[800],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String emoji, String label, String value) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[700]),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.dark,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorStatus() {
    // ── Special UI for AI Credits Exhausted ──
    final bool isCreditsError = _errorCode == 'AI_CREDITS_EXHAUSTED';

    if (isCreditsError) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF1F0), Color(0xFFFEE2E2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFCA5A5), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.account_balance_wallet_outlined,
                        color: Color(0xFFDC2626), size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Credits Exhausted',
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Service temporarily unavailable',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFFEF4444),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'The AI processing service has run out of credits. '
                  'This is a server-side issue and not something you can fix.\n\n'
                  'Your file has been safely uploaded and stored. '
                  'Once credits are replenished, you can retry this import without re-uploading.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF7F1D1D),
                    height: 1.5,
                  ),
                ),
              ),
              if (_s3Key != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_done, size: 14, color: Colors.green[700]),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Your file is safely stored — no need to re-upload.',
                          style: GoogleFonts.inter(fontSize: 11, color: Colors.green[800]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // ── Generic error UI ──
    // Pick a contextual title based on the message content
    String title = 'Import Failed';
    if (_errorMessage.contains('internet') || _errorMessage.contains('connect') || _errorMessage.contains('timed out')) {
      title = 'Connection Problem';
    } else if (_errorMessage.contains('ZIP') || _errorMessage.contains('chat file') || _errorMessage.contains('WhatsApp')) {
      title = 'Invalid File';
    } else if (_errorMessage.contains('AI') || _errorMessage.contains('processing')) {
      title = 'AI Processing Failed';
    } else if (_errorMessage.contains('save') || _errorMessage.contains('extracted')) {
      title = 'Could Not Save Listings';
    } else if (_errorMessage.contains('session') || _errorMessage.contains('log')) {
      title = 'Session Expired';
    }

    final hint = _retryable
        ? 'You can tap Retry to try again — your file is still stored.'
        : 'Please go back and upload the file again.';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.red[50],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.red[200]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red[600], size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.red[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage,
              style: GoogleFonts.inter(fontSize: 14, color: Colors.red[900], height: 1.4),
            ),
            const SizedBox(height: 8),
            Text(
              hint,
              style: GoogleFonts.inter(fontSize: 12, color: Colors.red[400]),
            ),
            if (_s3Key != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.cloud_done, size: 14, color: Colors.green[700]),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Your file is safely stored — no need to re-upload.',
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.green[800]),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(bool showOptions, bool isProcessing) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showOptions && !_hasError) ...[
            // Summary chip
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withOpacity(0.07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_selected.emoji,
                      style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    'Parsing: ${_selected.label}',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _startUpload,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Upload & Process →',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          if (_isDone)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _goHome,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'View My listings',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (isProcessing)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  _cancelToken?.cancel('User cancelled');
                  _pollTimer?.cancel();
                  _goHome();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Run in Background',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              ),
            ),
          // ── Error state — always show a clear sticky action ──
          if (_hasError && !isProcessing && !_isDone) ...[
            if (_retryable)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _retryJob,
                  icon: const Icon(Icons.refresh, size: 20),
                  label: Text(
                    'Try Again',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            if (!_retryable) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    // Reset state so the user can pick a date range and re-upload
                    setState(() {
                      _hasError = false;
                      _errorMessage = '';
                      _isUploading = false;
                      _isPolling = false;
                      _isDone = false;
                      _jobId = null;
                      _progress = 0.0;
                      _currentStep = '';
                      _stepLabel = 'Ready to upload';
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Upload Again',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: Colors.grey[400]!),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Go Back',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final ChatTruncationOption option;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionTile({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryBlue.withOpacity(0.06)
              : Colors.grey[50],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? AppColors.primaryBlue
                : const Color(0xFFE4E7EC),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(option.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        option.label,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? AppColors.primaryBlue
                              : AppColors.dark,
                        ),
                      ),
                      if (option.isRecommended) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(6),
                            border:
                                Border.all(color: Colors.green.shade300),
                          ),
                          child: Text(
                            'Recommended',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[700],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    option.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    isSelected ? AppColors.primaryBlue : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? AppColors.primaryBlue
                      : Colors.grey.shade400,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
