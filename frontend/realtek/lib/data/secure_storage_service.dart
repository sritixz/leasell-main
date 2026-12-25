import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const String _tokenKey = 'auth_token';
const String _importJobIdKey = 'import_job_id';

class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> writeToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<String?> readToken() async {
    return _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  // Import job ID storage
  Future<void> saveImportJobId(String jobId) async {
    await _storage.write(key: _importJobIdKey, value: jobId);
  }

  Future<String?> readImportJobId() async {
    return _storage.read(key: _importJobIdKey);
  }

  Future<void> deleteImportJobId() async {
    await _storage.delete(key: _importJobIdKey);
  }
}
