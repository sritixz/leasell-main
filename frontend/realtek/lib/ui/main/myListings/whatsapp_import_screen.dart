import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../data/secure_storage_service.dart';
import '../../../data/whatsapp_api_service.dart';
import '../../../utils/app_colors.dart';

/// Legacy import screen — kept for backward compatibility.
/// Now delegates to the same raw-upload + poll flow as the options screen.
/// If [truncatedChatText] is provided, it's ignored (backend handles truncation).
class WhatsAppImportScreen extends StatefulWidget {
  final String filePath;

  /// No longer used — truncation happens server-side.
  @Deprecated('Truncation is now handled server-side. Pass truncationDays instead.')
  final String? truncatedChatText;

  /// Human-readable label for the truncation choice, e.g. "Last 14 days".
  final String? truncationLabel;

  /// Number of days to truncate (sent to backend).
  final int truncationDays;

  const WhatsAppImportScreen({
    Key? key,
    required this.filePath,
    this.truncatedChatText,
    this.truncationLabel,
    this.truncationDays = 14,
  }) : super(key: key);

  @override
  State<WhatsAppImportScreen> createState() => _WhatsAppImportScreenState();
}

class _WhatsAppImportScreenState extends State<WhatsAppImportScreen> {
  bool _isUploading = true;
  bool _isPolling = false;
  bool _isDone = false;
  bool _hasError = false;
  String _statusMessage = 'Uploading file...';
  String _stepLabel = 'Uploading...';
  String? _fileName;
  double _uploadProgress = 0.0;
  double _progress = 0.0;
  int _saved = 0;
  int _total = 0;
  int _duplicates = 0;
  int _quotaLimited = 0;
  bool _noMessagesInDateRange = false;
  String? _jobId;
  bool _retryable = false;
  CancelToken? _cancelToken;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fileName = widget.filePath.split('/').last;
    _startUpload();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Screen disposed');
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startUpload() async {
    try {
      // Check file size (10MB limit)
      final file = File(widget.filePath);
      if (!await file.exists()) throw Exception('File not found');
      final size = await file.length();
      if (size > 10 * 1024 * 1024) {
        throw Exception(
            'File size (${(size / (1024 * 1024)).toStringAsFixed(2)}MB) exceeds the 10MB limit.');
      }

      final storage = SecureStorageService();
      final token = await storage.readToken();
      if (token == null || token.isEmpty) {
        throw Exception('Authentication required. Please login again.');
      }

      _cancelToken = CancelToken();

      // Upload raw zip to backend with truncation days
      final result = await WhatsAppApiService.processWhatsAppZipAsync(
        filePath: widget.filePath,
        token: token,
        truncationDays: widget.truncationDays,
        cancelToken: _cancelToken,
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _uploadProgress = p;
            _statusMessage = 'Uploading... ${(p * 100).toInt()}%';
            _progress = p * 0.1;
          });
        },
      );

      if (!mounted) return;

      _jobId = result.jobId;
      await storage.saveImportJobId(result.jobId);

      setState(() {
        _isUploading = false;
        _isPolling = true;
        _statusMessage = 'Processing started...';
        _stepLabel = 'File uploaded. Processing...';
        _progress = 0.15;
      });

      _startPolling(token);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _hasError = true;
        _statusMessage = _friendlyUploadError(e);
        _retryable = true;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (msg == 'cancelled') return;
      setState(() {
        _isUploading = false;
        _hasError = true;
        _statusMessage = msg;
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
    if (status == 401) return 'Your session has expired. Please log out and log in again.';
    if (status == 413) return 'The file is too large to upload. Please select a smaller WhatsApp export.';
    if (status == 400 && serverMsg != null && serverMsg.isNotEmpty) return serverMsg;
    if (status != null && status >= 500) return 'The server ran into a problem. Please try again in a few minutes.';
    return 'The upload failed. Please check your connection and try again.';
  }

  void _startPolling(String token) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted || _jobId == null) return;
      await _checkStatus(token);
    });
    _checkStatus(token);
  }

  Future<void> _checkStatus(String token) async {
    if (_jobId == null) return;

    final status = await WhatsAppApiService.getJobStatus(
      jobId: _jobId!,
      token: token,
    );

    if (!mounted || status == null) return;

    setState(() {
      _stepLabel = status.stepLabel;
      _progress = status.progress;
      _saved = status.saved;
      _total = status.total;
      _duplicates = status.duplicates;
      _statusMessage = status.stepLabel;
      _quotaLimited = status.quotaLimited;
      _noMessagesInDateRange = status.noMessagesInDateRange;
    });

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
        _statusMessage = status.error ?? 'Something went wrong. Please try again.';
        _retryable = status.retryable;
      });
    }
  }

  Future<void> _retry() async {
    if (_jobId == null) {
      // Re-upload
      setState(() {
        _isUploading = true;
        _hasError = false;
        _statusMessage = 'Uploading file...';
      });
      _startUpload();
      return;
    }

    final storage = SecureStorageService();
    final token = await storage.readToken() ?? '';

    setState(() {
      _hasError = false;
      _isPolling = true;
      _statusMessage = 'Retrying...';
    });

    final success = await WhatsAppApiService.retryJob(
      jobId: _jobId!,
      token: token,
    );

    if (!mounted) return;

    if (success) {
      _startPolling(token);
    } else {
      setState(() {
        _isPolling = false;
        _jobId = null;
        _isUploading = true;
        _statusMessage = 'Re-uploading...';
      });
      _startUpload();
    }
  }

  String _getZeroSavedExplanation() {
    if (_total == 0) {
      if (_noMessagesInDateRange) {
        final label = widget.truncationLabel ?? 'selected date range';
        return 'No chat messages were found in the $label. Since there was no text in this range to analyze, the AI couldn’t extract any listings. Try selecting a wider date range and processing the chat again.';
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

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil('/navigation', (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isProcessing = _isUploading || _isPolling;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black),
          onPressed: isProcessing
              ? () {
                  _cancelToken?.cancel('User cancelled');
                  _pollTimer?.cancel();
                  _goHome();
                }
              : _goHome,
        ),
        title: Text(
          'WhatsApp Import',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // File card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.extraLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.folder_zip,
                        size: 40, color: AppColors.primaryBlue),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fileName ?? 'WhatsApp Export',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            widget.truncationLabel != null
                                ? 'Parsing: ${widget.truncationLabel}'
                                : 'WhatsApp Chat Export',
                            style: GoogleFonts.poppins(
                                fontSize: 13, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Progress state
              if (isProcessing) ...[
                Text(
                  _statusMessage,
                  style: GoogleFonts.poppins(
                      fontSize: 15, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    minHeight: 10,
                    backgroundColor: Colors.grey[200],
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primaryBlue),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(_progress * 100).toInt()}% complete',
                  style:
                      GoogleFonts.inter(fontSize: 12, color: Colors.grey[500]),
                ),
              ],

              // Success state
              if (_isDone) ...[
                Container(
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
                          Icon(Icons.check_circle,
                              color: Colors.green[600], size: 28),
                          const SizedBox(width: 10),
                          Text(
                            'Import Complete!',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.green[700],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '$_saved Records Imported${_duplicates > 0 ? ', $_duplicates duplicates skipped' : ''}',
                        style: GoogleFonts.poppins(
                            fontSize: 14, color: Colors.grey[800]),
                      ),
                      if (_quotaLimited > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '$_quotaLimited listings skipped due to subscription limit',
                          style: GoogleFonts.poppins(
                              fontSize: 14, color: Colors.orange[800], fontWeight: FontWeight.w500),
                        ),
                      ],
                      if (_total == 0 || _saved == 0) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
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
                                  const Icon(Icons.info_outline, color: Color(0xFFC2410C), size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Why 0 listings?',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFC2410C),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _getZeroSavedExplanation(),
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF7C2D12),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // Error state
              if (_hasError && !isProcessing) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error, color: Colors.red[600]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusMessage,
                              style: GoogleFonts.poppins(
                                  fontSize: 14, color: Colors.red[700]),
                            ),
                          ),
                        ],
                      ),
                      if (_retryable) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: Text('Retry',
                                style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: isProcessing
            ? OutlinedButton(
                onPressed: () {
                  _cancelToken?.cancel('User cancelled');
                  _pollTimer?.cancel();
                  _goHome();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  'Run in Background',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              )
            : _hasError
            ? ElevatedButton.icon(
                onPressed: _retryable ? _retry : _goHome,
                icon: Icon(_retryable ? Icons.refresh : Icons.home_outlined, size: 20),
                label: Text(
                  _retryable ? 'Try Again' : 'View My listings',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _retryable ? Colors.orange[700] : Colors.grey[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              )
            : ElevatedButton(
                onPressed: _goHome,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isDone ? Colors.green : AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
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
    );
  }
}
