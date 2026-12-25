import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'secure_storage_service.dart';
import 'user_api_service.dart';

class AvatarUploadService {
  /// Uploads [imageFile] to S3 via presigned URL, saves the public URL to
  /// the user profile, and returns the new avatar URL.
  static Future<String> uploadAvatar(File imageFile) async {
    final token = await SecureStorageService().readToken();
    if (token == null) throw const UserApiException('Not authenticated');

    final ext = imageFile.path.split('.').last.toLowerCase();
    final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';

    // 1. Get presigned PUT URL
    final presignRes = await http.post(
      Uri.parse('$kBaseUrl/api/upload/avatar-presign'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'contentType': contentType}),
    );

    if (presignRes.statusCode != 200) {
      throw const UserApiException('Failed to get upload URL');
    }

    final resBody = jsonDecode(presignRes.body) as Map<String, dynamic>;
    final data = resBody['data'] as Map<String, dynamic>;
    final presignedUrl = data['url'] as String;
    final publicUrl = data['publicUrl'] as String;

    // 2. PUT file bytes directly to S3
    final bytes = await imageFile.readAsBytes();
    final putRes = await http.put(
      Uri.parse(presignedUrl),
      headers: {'Content-Type': contentType},
      body: bytes,
    );

    if (putRes.statusCode != 200) {
      throw const UserApiException('Failed to upload image to storage');
    }

    // 3. Persist the URL on the user profile
    await UserApiService.updateProfile(token, {'avatarUrl': publicUrl});

    return publicUrl;
  }
}
