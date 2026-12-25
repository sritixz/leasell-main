import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Keys ────────────────────────────────────────────────────────
const _kRecentKey = 'recent_location_searches';
const _kLocationCity = 'saved_location_city';
const _kLocationState = 'saved_location_state';
const _kLocationFull = 'saved_location_full';

// ── Location model ──────────────────────────────────────────────
class LocationData {
  final String city;
  final String state;
  final String fullAddress;

  const LocationData({
    required this.city,
    required this.state,
    required this.fullAddress,
  });

  String get displayLabel => city.isNotEmpty ? city : fullAddress;
}

// ── Persist / load location ──────────────────────────────────────
Future<void> persistLocation(LocationData data) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLocationCity, data.city);
  await prefs.setString(_kLocationState, data.state);
  await prefs.setString(_kLocationFull, data.fullAddress);
}

Future<LocationData?> loadPersistedLocation() async {
  final prefs = await SharedPreferences.getInstance();
  final city = prefs.getString(_kLocationCity);
  if (city == null) return null;
  return LocationData(
    city: city,
    state: prefs.getString(_kLocationState) ?? '',
    fullAddress: prefs.getString(_kLocationFull) ?? city,
  );
}

Future<void> clearPersistedLocation() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_kLocationCity);
  await prefs.remove(_kLocationState);
  await prefs.remove(_kLocationFull);
}

// ── Selected location provider ───────────────────────────────────
class LocationNotifier extends AsyncNotifier<LocationData?> {
  @override
  FutureOr<LocationData?> build() => loadPersistedLocation();

  Future<void> setLocation(LocationData data) async {
    await persistLocation(data);
    state = AsyncData(data);
  }

  Future<void> clear() async {
    await clearPersistedLocation();
    state = const AsyncData(null);
  }
}

final locationProvider =
    AsyncNotifierProvider<LocationNotifier, LocationData?>(
  () => LocationNotifier(),
);

// ── Recent searches ──────────────────────────────────────────────
Future<List<String>> loadRecentSearches() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getStringList(_kRecentKey) ?? [];
}

Future<void> saveRecentSearch(String query) async {
  final prefs = await SharedPreferences.getInstance();
  final list = prefs.getStringList(_kRecentKey) ?? [];
  list.remove(query);
  list.insert(0, query);
  if (list.length > 10) list.removeLast();
  await prefs.setStringList(_kRecentKey, list);
}

class RecentSearchesNotifier extends AsyncNotifier<List<String>> {
  @override
  FutureOr<List<String>> build() => loadRecentSearches();

  Future<void> add(String query) async {
    await saveRecentSearch(query);
    state = AsyncData(await loadRecentSearches());
  }

  Future<void> remove(String query) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_kRecentKey) ?? [];
    list.remove(query);
    await prefs.setStringList(_kRecentKey, list);
    state = AsyncData(List.from(list));
  }
}

final recentSearchesProvider =
    AsyncNotifierProvider<RecentSearchesNotifier, List<String>>(
  () => RecentSearchesNotifier(),
);

// ── Geolocator helper ────────────────────────────────────────────
Future<LocationData> detectCurrentLocation() async {
  // Check if location services are enabled
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    // Prompt user to enable location services
    serviceEnabled = await Geolocator.openLocationSettings();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled. Please enable location in your device settings.');
    }
    // Wait a bit for settings to apply
    await Future.delayed(const Duration(milliseconds: 500));
    // Check again after user returns
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are still disabled. Please enable location in your device settings.');
    }
  }

  // Check and request permission
  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw Exception('Location permission denied. Please allow location access to continue.');
    }
  }
  
  if (permission == LocationPermission.deniedForever) {
    throw Exception('Location permission permanently denied. Please enable it in app settings.');
  }

  // Get current position
  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 15),
    ),
  );

  // Reverse geocode to get address
  final placemarks =
      await placemarkFromCoordinates(position.latitude, position.longitude);
  if (placemarks.isEmpty) throw Exception('Could not resolve address from your location.');

  final p = placemarks.first;
  final city = p.locality ?? p.subAdministrativeArea ?? '';
  final st = p.administrativeArea ?? '';
  final street = p.street ?? '';
  final fullAddress =
      [street, city, st].where((s) => s.isNotEmpty).join(', ');

  return LocationData(city: city, state: st, fullAddress: fullAddress);
}
