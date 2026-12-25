import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/models/listing.dart';

/// Approximate centroids for Amman neighborhoods used by mock listings and
/// as a fallback when a backend listing has no mapPin. These are display
/// approximations only, not exact addresses.
const Map<String, (double, double)> _ammanNeighborhoodCentroids = {
  'Al Jubeiha': (32.0186, 35.8734),
  'Khalda': (31.9739, 35.8564),
  'Abdoun': (31.9471, 35.8656),
  'Tla al-Ali': (32.0014, 35.8486),
  'Deir Ghbar': (31.9553, 35.8445),
  'Dabouq': (31.9969, 35.8111),
  'Shmeisani': (31.9736, 35.9033),
};

/// Amman's city center, used when neither coordinates nor a known
/// neighborhood are available, and as the default map/radius center when
/// the device location cannot be read.
const (double, double) ammanFallback = (31.9539, 35.9106);

/// Resolves the device's current position, falling back to Amman's city
/// center if location services/permissions are unavailable.
Future<(double, double)> currentOrFallbackLocation() async {
  try {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return ammanFallback;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return ammanFallback;
    }
    // A recent position is enough for a neighborhood map and needs no wait for GPS.
    final last = await Geolocator.getLastKnownPosition(forceAndroidLocationManager: true);
    if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 10)) {
      return (last.latitude, last.longitude);
    }
    final position = await Geolocator.getCurrentPosition(
      // Read from Android directly, so Google's "Location Accuracy" prompt never appears.
      locationSettings: defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(accuracy: LocationAccuracy.medium, forceLocationManager: true)
          : const LocationSettings(accuracy: LocationAccuracy.medium),
    ).timeout(const Duration(seconds: 8));
    return (position.latitude, position.longitude);
  } catch (_) {
    return ammanFallback;
  }
}

/// Resolves display coordinates for a listing: real coordinates when the
/// backend supplied them, otherwise a neighborhood centroid, otherwise the
/// Amman city-center fallback.
(double, double) listingCoordinates(Listing listing) {
  if (listing.latitude != null && listing.longitude != null) {
    return (listing.latitude!, listing.longitude!);
  }
  final byArea = _ammanNeighborhoodCentroids[listing.areaEn];
  if (byArea != null) return byArea;
  return ammanFallback;
}

/// Distance between a listing and a point, in kilometers.
double listingDistanceKm(Listing listing, double lat, double lng) {
  final (listingLat, listingLng) = listingCoordinates(listing);
  return Geolocator.distanceBetween(listingLat, listingLng, lat, lng) / 1000.0;
}
