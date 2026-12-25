import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../user_api_service.dart';
import '../secure_storage_service.dart';

// ─────────────────────────── Model ───────────────────────────

class UserProfile {
  final String id; // MongoDB _id of the current user
  final String fullName;
  final String email;
  final String phone;
  final String rera;
  final String secondaryPhone;
  final String address;
  final String website;
  final String avatarUrl;
  final bool isProfileComplete;

  const UserProfile({
    this.id = '',
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.rera = '',
    this.secondaryPhone = '',
    this.address = '',
    this.website = '',
    this.avatarUrl = '',
    this.isProfileComplete = false,
  });

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? email,
    String? phone,
    String? rera,
    String? secondaryPhone,
    String? address,
    String? website,
    String? avatarUrl,
    bool? isProfileComplete,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      rera: rera ?? this.rera,
      secondaryPhone: secondaryPhone ?? this.secondaryPhone,
      address: address ?? this.address,
      website: website ?? this.website,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isProfileComplete: isProfileComplete ?? this.isProfileComplete,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      rera: json['rera'] as String? ?? '',
      secondaryPhone: json['secondaryPhone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      website: json['website'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      isProfileComplete: json['isProfileComplete'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'rera': rera,
        'secondaryPhone': secondaryPhone,
        'address': address,
        'website': website,
        'avatarUrl': avatarUrl,
      };
}

// ─────────────────────────── Notifier ───────────────────────────

class UserProfileNotifier extends AsyncNotifier<UserProfile> {
  late final SecureStorageService _secureStorage;

  @override
  FutureOr<UserProfile> build() async {
    _secureStorage = SecureStorageService();
    return _fetchProfile();
  }

  Future<UserProfile> _fetchProfile() async {
    final token = await _secureStorage.readToken();
    if (token == null) {
      return const UserProfile();
    }
    final json = await UserApiService.getProfile(token);
    return UserProfile.fromJson(json);
  }

  /// Loads profile from backend. Call this after signing in.
  Future<void> loadProfile() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchProfile());
  }

  /// Saves profile data to backend and updates local state.
  /// Rethrows on failure so callers can catch and show errors.
  Future<void> saveProfile(Map<String, dynamic> data) async {
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(() async {
      final token = await _secureStorage.readToken();
      if (token == null) throw Exception('Not authenticated');
      final json = await UserApiService.updateProfile(token, data);
      return UserProfile.fromJson(json);
    });
    state = result;
    if (result.hasError) {
      // ignore: only_throw_errors
      throw result.error!;
    }
  }

  /// Clears local profile (use on logout).
  void clear() {
    state = const AsyncValue.data(UserProfile());
  }
}

// ─────────────────────────── Provider ───────────────────────────

final userProfileProvider =
    AsyncNotifierProvider<UserProfileNotifier, UserProfile>(
  () => UserProfileNotifier(),
);
