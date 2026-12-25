import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/listing_model.dart';
import 'api_config.dart';

class WhatsAppApiService {
  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: kBaseUrl,
      connectTimeout: const Duration(minutes: 5),
      receiveTimeout: const Duration(minutes: 60), // 60 min for very large files (15k+ lines)
      sendTimeout: const Duration(minutes: 10),
      validateStatus: (status) {
        return status != null && status < 500;
      },
    ),
  );

  /// Upload and process WhatsApp chat export zip file
  static Future<WhatsAppImportResult> processWhatsAppZip({
    required String filePath,
    required String token,
    bool save = false,
    Function(double)? onProgress,
    CancelToken? cancelToken,
  }) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('File not found');
      }

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: file.path.split('/').last,
        ),
        'save': save.toString(),
      });

      print('🌐 Making request to: $kBaseUrl/api/listings/parse-whatsapp-zip');
      print('📁 File path: $filePath');
      print('💾 Save mode: $save');
      
      final response = await _dio.post(
        '/api/listings/parse-whatsapp-zip',
        data: formData,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
        onSendProgress: (sent, total) {
          if (onProgress != null && total > 0) {
            // Upload is only first 10% of total progress
            final uploadProgress = (sent / total) * 0.1;
            onProgress(uploadProgress);
          }
        },
      );

      print('📡 Response status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          return WhatsAppImportResult.fromJson(response.data);
        } catch (e) {
          print('❌ Fatal parse error in fromJson: $e');
          throw Exception('Failed to parse server response: $e');
        }
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Please login again.');
      } else if (response.statusCode == 404) {
        throw Exception('API endpoint not found. Please check if the backend server is running.');
      } else {
        final data = response.data;
        final errorMessage = data is Map ? (data['message']?.toString() ?? 'Server error') : 'Server error';
        throw Exception('Server error (${response.statusCode}): $errorMessage');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) {
        throw Exception('cancelled');
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw Exception('Processing timed out. Your file is very large - please try a smaller file or try again.');
      } else if (e.response?.statusCode == 413) {
        throw Exception('File is too large. Maximum size is 100MB.');
      } else if (e.response?.statusCode == 401) {
        throw Exception('Authentication failed. Please login again.');
      } else if (e.response?.statusCode == 400) {
        final respData = e.response?.data;
        final errorMessage = respData is Map ? (respData['message']?.toString() ?? 'Invalid file format') : 'Invalid file format';
        throw Exception(errorMessage);
      } else if (e.response != null) {
        final respData = e.response?.data;
        final errorMessage = respData is Map ? (respData['message']?.toString() ?? 'Server error') : 'Server error';
        throw Exception('Server error (${e.response?.statusCode}): $errorMessage');
      } else {
        throw Exception('Network error: ${e.message}');
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Unexpected error: $e');
    }
  }

  /// Upload and process WhatsApp chat export zip file - ASYNC background mode
  /// Now sends the raw zip + truncationDays; backend handles truncation.
  static Future<WhatsAppAsyncResult> processWhatsAppZipAsync({
    required String filePath,
    required String token,
    int truncationDays = 14,
    Function(double)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) throw Exception('File not found');

    // Enforce 10MB limit on the client side as well
    final fileSize = await file.length();
    if (fileSize > 10 * 1024 * 1024) {
      throw Exception('File size exceeds 10MB limit (${(fileSize / (1024 * 1024)).toStringAsFixed(2)}MB). Please select a smaller file.');
    }

    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: file.path.split('/').last),
      'truncationDays': truncationDays.toString(),
    });

    final response = await _dio.post(
      '/api/listings/parse-whatsapp-zip-async',
      data: formData,
      cancelToken: cancelToken,
      options: Options(headers: {'Authorization': 'Bearer $token'}),
      onSendProgress: (sent, total) {
        if (onProgress != null && total > 0) onProgress(sent / total);
      },
    );

    if (response.statusCode == 202) {
      // Safely parse the response — data may be a Map or a raw String if the
      // server returned non-JSON (e.g. an HTML error page from a gateway).
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return WhatsAppAsyncResult.fromJson(data);
      }
      throw Exception('Unexpected response format from server');
    } else if (response.statusCode == 400) {
      final data = response.data;
      final msg = data is Map ? (data['message']?.toString() ?? 'Bad request') : 'Bad request';
      throw Exception(msg);
    } else if (response.statusCode == 401) {
      throw Exception('Authentication failed. Please login again.');
    } else if (response.statusCode == 413) {
      throw Exception('The file is too large to upload. Please select a smaller WhatsApp export (max 10MB).');
    } else {
      final data = response.data;
      final msg = data is Map ? (data['message']?.toString() ?? 'Server error') : 'Server error';
      throw Exception('Server error (${response.statusCode}): $msg');
    }
  }

  /// Get job status for background import
  static Future<ImportJobStatus?> getJobStatus({
    required String jobId,
    required String token,
  }) async {
    try {
      final response = await _dio.get(
        '/api/listings/import-job/$jobId',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (response.statusCode == 200) {
        return ImportJobStatus.fromJson(response.data);
      } else if (response.statusCode == 404) {
        return null; // Job not found
      }
    } catch (e) {
      print('❌ Error getting job status: $e');
    }
    return null;
  }

  /// Retry a failed import job
  static Future<bool> retryJob({
    required String jobId,
    required String token,
  }) async {
    try {
      final response = await _dio.post(
        '/api/listings/import-job/$jobId/retry',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print('❌ Error retrying job: $e');
      return false;
    }
  }

  /// Test authentication by making a simple API call
  static Future<bool> testAuthentication(String token) async {
    try {
      final response = await _dio.get(
        '/api/listings',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print('   ❌ Authentication test error: $e');
      return false;
    }
  }
}

class ImportJobStatus {
  final String status; // 'processing', 'done', 'error'
  final String step; // 'uploading', 'uploaded_to_s3', 'truncating', 'truncated', 'parsing', 'saving', 'done'
  final String userId;
  final int totalLines;
  final int truncatedLines;
  final int truncationDays;
  final bool lineLimitApplied; // true when chat was capped at 30 000 lines
  final int parseProgress;     // 0–100, real-time chunk progress during 'parsing' step
  final int parseChunksDone;
  final int parseTotalChunks;
  final int saved;
  final int duplicates;
  final int total;
  final String? error;
  final String? errorCode;
  final String? s3Key;
  final bool retryable;
  final DateTime startedAt;
  final DateTime? completedAt;
  final int quotaLimited;
  final bool noMessagesInDateRange;
  final int savedAvailabilities;
  final int savedRequirements;
  final int ownAvailabilities;
  final int ownRequirements;

  ImportJobStatus({
    required this.status,
    required this.step,
    required this.userId,
    required this.totalLines,
    required this.truncatedLines,
    required this.truncationDays,
    this.lineLimitApplied = false,
    this.parseProgress = 0,
    this.parseChunksDone = 0,
    this.parseTotalChunks = 0,
    required this.saved,
    required this.duplicates,
    required this.total,
    this.error,
    this.errorCode,
    this.s3Key,
    required this.retryable,
    required this.startedAt,
    this.completedAt,
    this.quotaLimited = 0,
    this.noMessagesInDateRange = false,
    this.savedAvailabilities = 0,
    this.savedRequirements = 0,
    this.ownAvailabilities = 0,
    this.ownRequirements = 0,
  });

  bool get isProcessing => status == 'processing';
  bool get isDone => status == 'done';
  bool get hasError => status == 'error';

  /// Human-readable step label
  String get stepLabel {
    switch (step) {
      case 'uploading':
        return 'Uploading to cloud storage...';
      case 'uploaded_to_s3':
        return 'File stored in cloud ✓';
      case 'truncating':
        return 'Filtering messages by date range...';
      case 'truncated':
        return 'Messages filtered ✓';
      case 'parsing':
        return 'AI is extracting listings...';
      case 'saving':
        return 'Saving listings to your account...';
      case 'done':
        return 'Complete ✓';
      default:
        return 'Processing...';
    }
  }

  /// Progress value 0.0–1.0 based on current step
  double get progress {
    switch (step) {
      case 'uploading':
        return 0.1;
      case 'uploaded_to_s3':
        return 0.25;
      case 'truncating':
        return 0.35;
      case 'truncated':
        return 0.45;
      case 'parsing':
        return 0.65;
      case 'saving':
        return 0.85;
      case 'done':
        return 1.0;
      default:
        return 0.0;
    }
  }

  factory ImportJobStatus.fromJson(Map<String, dynamic> json) {
    // Safely parse any numeric value to int (handles int, double, num, String)
    int _safeInt(dynamic v, [int fallback = 0]) {
      if (v == null) return fallback;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
      return fallback;
    }

    return ImportJobStatus(
      status: json['status']?.toString() ?? 'unknown',
      step: json['step']?.toString() ?? 'uploading',
      userId: json['userId']?.toString() ?? '',
      totalLines: _safeInt(json['totalLines']),
      truncatedLines: _safeInt(json['truncatedLines']),
      truncationDays: _safeInt(json['truncationDays'], 14),
      lineLimitApplied: json['lineLimitApplied'] == true,
      parseProgress: _safeInt(json['parseProgress']),
      parseChunksDone: _safeInt(json['parseChunksDone']),
      parseTotalChunks: _safeInt(json['parseTotalChunks']),
      saved: _safeInt(json['saved']),
      duplicates: _safeInt(json['duplicates']),
      total: _safeInt(json['total']),
      error: json['error']?.toString(),
      errorCode: json['errorCode']?.toString(),
      s3Key: json['s3Key']?.toString(),
      retryable: json['retryable'] == true,
      startedAt: json['startedAt'] != null
          ? DateTime.tryParse(json['startedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'].toString())
          : null,
      quotaLimited: _safeInt(json['quotaLimited']),
      noMessagesInDateRange: json['noMessagesInDateRange'] == true,
      savedAvailabilities: _safeInt(json['savedAvailabilities']),
      savedRequirements: _safeInt(json['savedRequirements']),
      ownAvailabilities: _safeInt(json['ownAvailabilities']),
      ownRequirements: _safeInt(json['ownRequirements']),
    );
  }
}

class WhatsAppAsyncResult {
  final String jobId;
  final String message;
  final int estimatedMinutes;
  final int totalLines;

  WhatsAppAsyncResult({
    required this.jobId,
    required this.message,
    required this.estimatedMinutes,
    required this.totalLines,
  });

  factory WhatsAppAsyncResult.fromJson(Map<String, dynamic> json) {
    int _safeInt(dynamic v, [int fallback = 0]) {
      if (v == null) return fallback;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }
    return WhatsAppAsyncResult(
      jobId: json['jobId']?.toString() ?? '',
      message: json['message']?.toString() ?? 'Import started',
      estimatedMinutes: _safeInt(json['estimatedMinutes'], 10),
      totalLines: _safeInt(json['totalLines']),
    );
  }
}

class WhatsAppImportResult {
  final String status;
  final List<ListingModel> listings;
  final int saved;
  final int total;
  final int duplicates;
  final String? fileName;
  final int? fileSize;
  final String? message;

  WhatsAppImportResult({
    required this.status,
    required this.listings,
    required this.saved,
    required this.total,
    required this.duplicates,
    this.fileName,
    this.fileSize,
    this.message,
  });

  factory WhatsAppImportResult.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse int - MUST BE DECLARED FIRST
    int _safeInt(dynamic value, int defaultValue) {
      try {
        if (value == null) return defaultValue;
        if (value is int) return value;
        if (value is String) return int.tryParse(value) ?? defaultValue;
        if (value is double) return value.toInt();
        return defaultValue;
      } catch (e) {
        return defaultValue;
      }
    }

    // Helper to safely parse nullable int - MUST BE DECLARED FIRST
    int? _safeNullableInt(dynamic value) {
      try {
        if (value == null) return null;
        if (value is int) return value;
        if (value is String) return int.tryParse(value);
        if (value is double) return value.toInt();
        return null;
      } catch (e) {
        return null;
      }
    }
    
    // Normalize a value - converts Map<"0","1",...> style maps to Lists
    dynamic _normalizeValue(dynamic value) {
      if (value is Map) {
        // Check if all keys are numeric strings - if so, convert to List
        final keys = value.keys.toList();
        final allNumeric = keys.every((k) => int.tryParse(k.toString()) != null);
        if (allNumeric && keys.isNotEmpty) {
          // Sort by numeric key and return as list
          keys.sort((a, b) => int.parse(a.toString()).compareTo(int.parse(b.toString())));
          return keys.map((k) => _normalizeValue(value[k])).toList();
        }
        // Regular map - normalize values recursively
        final result = <String, dynamic>{};
        value.forEach((k, v) {
          result[k.toString()] = _normalizeValue(v);
        });
        return result;
      }
      if (value is List) {
        return value.map((e) => _normalizeValue(e)).toList();
      }
      return value;
    }

    final List<ListingModel> listings = [];
    
    try {
      print('🔍 Parsing WhatsApp result from JSON');
      
      // Safely get json keys
      try {
        print('   JSON keys: ${json.keys.toList()}');
      } catch (e) {
        print('   Could not get JSON keys: $e');
      }
      
      // Safely get status
      try {
        print('   Status: ${json['status']}');
      } catch (e) {
        print('   Could not get status: $e');
      }
      
      // Safely get the data field
      dynamic dataField;
      try {
        dataField = json['data'];
        print('   Data field retrieved successfully');
        print('   Data field type: ${dataField.runtimeType}');
      } catch (e) {
        print('   ❌ Error getting data field: $e');
        dataField = null;
      }
      
      // Check data field type
      if (dataField == null) {
        print('   ⚠️  Data field is null');
      } else {
        try {
          print('   Data is List: ${dataField is List}');
          print('   Data is Map: ${dataField is Map}');
        } catch (e) {
          print('   Could not check data type: $e');
        }
      }
      
      // Process data if it's a List
      if (dataField != null && dataField is List) {
        try {
          // Get length safely
          int listLength = 0;
          try {
            listLength = dataField.length;
            print('   Found $listLength items in data array');
          } catch (e) {
            print('   ❌ Error getting list length: $e');
            return WhatsAppImportResult(
              status: json['status']?.toString() ?? 'error',
              listings: [],
              saved: _safeInt(json['saved'], 0),
              total: _safeInt(json['total'], 0),
              duplicates: _safeInt(json['duplicates'], 0),
              fileName: json['fileName']?.toString(),
              fileSize: _safeNullableInt(json['fileSize']),
              message: 'Error getting list length',
            );
          }
          
          // Process each item using a for-in loop to avoid index issues
          int idx = 0;
          for (var item in dataField) {
            try {
              print('   Processing item $idx');
              
              if (item == null) {
                print('   ⚠️  Item $idx is null, skipping');
                idx++;
                continue;
              }
              
              print('   Item $idx type: ${item.runtimeType}');
              
              if (item is! Map) {
                print('   ⚠️  Item $idx is not a Map, skipping');
                idx++;
                continue;
              }
              
              // Convert to Map<String, dynamic> safely, normalizing any nested structures
              final Map<String, dynamic> itemMap = {};
              
              try {
                final Map rawMap = item as Map;
                rawMap.forEach((key, value) {
                  try {
                    if (key != null) {
                      final keyStr = key.toString();
                      // If value is a Map with numeric string keys, convert to List
                      itemMap[keyStr] = _normalizeValue(value);
                    }
                  } catch (e) {
                    print('   ⚠️  Error processing key in item $idx: $e');
                  }
                });
              } catch (e) {
                print('   ❌ Error converting item $idx to Map: $e');
                idx++;
                continue;
              }
              
              // Normalize MongoDB _id to id
              try {
                if (itemMap.containsKey('_id') && !itemMap.containsKey('id')) {
                  if (itemMap['_id'] is Map) {
                    final idMap = itemMap['_id'] as Map;
                    if (idMap.containsKey('\$oid')) {
                      itemMap['id'] = idMap['\$oid'].toString();
                    } else {
                      itemMap['id'] = itemMap['_id'].toString();
                    }
                  } else {
                    itemMap['id'] = itemMap['_id'].toString();
                  }
                }
              } catch (e) {
                print('   ⚠️  Error normalizing _id for item $idx: $e');
              }
              
              // Ensure id exists
              try {
                if (!itemMap.containsKey('id') || itemMap['id'] == null || itemMap['id'].toString().isEmpty) {
                  itemMap['id'] = 'temp_${DateTime.now().millisecondsSinceEpoch}_$idx';
                }
              } catch (e) {
                print('   ⚠️  Error ensuring id for item $idx: $e');
                itemMap['id'] = 'temp_${DateTime.now().millisecondsSinceEpoch}_$idx';
              }
              
              // Parse listing - wrap in broad catch so one bad item never crashes the whole import
              try {
                final listing = ListingModel.fromJson(itemMap);
                listings.add(listing);
              } catch (e) {
                // Skip this listing silently - don't crash the whole import
                print('   ⚠️  Skipped item $idx due to parse error: $e');
              }
              
              idx++;
            } catch (e, stackTrace) {
              print('   ❌ Error processing item $idx: $e');
              print('   Stack trace: $stackTrace');
              idx++;
            }
          }
        } catch (e, stackTrace) {
          print('   ❌ Error iterating through data list: $e');
          print('   Stack trace: $stackTrace');
        }
      } else if (dataField is Map) {
        print('   ⚠️  Data is a Map, not a List - unexpected format');
      }
    } catch (e, stackTrace) {
      print('❌ Fatal error in fromJson: $e');
      print('Stack trace: $stackTrace');
    }

    // Build and return result
    try {
      final result = WhatsAppImportResult(
        status: json['status']?.toString() ?? 'error',
        listings: listings,
        saved: _safeInt(json['saved'], 0),
        total: _safeInt(json['total'], 0),
        duplicates: _safeInt(json['duplicates'], 0),
        fileName: json['fileName']?.toString(),
        fileSize: _safeNullableInt(json['fileSize']),
        message: json['message']?.toString(),
      );
      
      print('✅ Final parsed result: ${result.listings.length} listings, total: ${result.total}');
      return result;
    } catch (e, stackTrace) {
      print('❌ Error creating result object: $e');
      print('Stack trace: $stackTrace');
      
      // Return a minimal safe result
      return WhatsAppImportResult(
        status: 'error',
        listings: [],
        saved: 0,
        total: 0,
        duplicates: 0,
        message: 'Error parsing response: $e',
      );
    }
  }
}