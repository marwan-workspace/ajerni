import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/models/listing.dart';
import 'place_names.dart';

/// Approximate centroids for Amman neighborhoods used by mock listings and
/// as a fallback when a backend listing has no mapPin. These are display
/// approximations only, not exact addresses.
const Map<String, (double, double)> _areaCentroids = {
  'Al Jubeiha': (32.0186, 35.8734),
  'Khalda': (31.9960, 35.8400),
  'Abdoun': (31.9471, 35.8850),
  'Tla al-Ali': (32.0014, 35.8486),
  'Deir Ghbar': (31.9553, 35.8445),
  'Dabouq': (31.9969, 35.8111),
  'Shmeisani': (31.9736, 35.9033),
  'Jubeiha': (32.0186, 35.8734),
  "Tla' Ali": (32.0014, 35.8586),
  '7th Circle': (31.9580, 35.8580),
  'Abdali': (31.9620, 35.9150),
  'Al Rabieh': (31.9800, 35.8800),
  'Jabal Al-Weibdeh': (31.9580, 35.9190),
  'Jabal Amman': (31.9520, 35.9220),
  'Marj El Hamam': (31.8950, 35.8380),
  'Mecca Street': (31.9690, 35.8480),
  'Shafa Badran': (32.0550, 35.8880),
  'Sweifieh': (31.9580, 35.8620),
  'Tabarboor': (32.0000, 35.9550),
  'Um Uthaina': (31.9660, 35.8790),
};

/// Centers of the cities outside Amman, for homes without an area.
const Map<String, (double, double)> _cityCentroids = {
  'Irbid': (32.5556, 35.8500),
  'Zarqa': (32.0728, 36.0880),
  'Aqaba': (29.5320, 35.0063),
  'Madaba': (31.7160, 35.7940),
  'Salt': (32.0392, 35.7272),
  'Jerash': (32.2806, 35.8993),
  'Mafraq': (32.3429, 36.2080),
  'Karak': (31.1853, 35.7048),
  'Ajloun': (32.3326, 35.7517),
  'Tafilah': (30.8375, 35.6042),
  'Ma’an': (30.1927, 35.7360),
};

/// The Amman areas an owner can choose for a home.
final ammanAreas = [
  for (final name in placeNamesAr.keys)
    if (_areaCentroids.containsKey(name)) name,
];

/// Rough map pin for a chosen area, or for a city outside Amman. The backend
/// only takes even hundredths of a degree, so no exact address is ever shown.
({int latitudeE2, int longitudeE2})? approximatePin({String? area, required String city}) {
  final center = _areaCentroids[area] ?? _cityCentroids[placeName(city, arabic: false)];
  if (center == null) return null;
  return (latitudeE2: (center.$1 * 50).round() * 2, longitudeE2: (center.$2 * 50).round() * 2);
}

/// Amman's city center, the default map/radius center when the device
/// location cannot be read.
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
          ? AndroidSettings(accuracy: LocationAccuracy.high, forceLocationManager: true)
          : const LocationSettings(accuracy: LocationAccuracy.medium),
    ).timeout(const Duration(seconds: 8));
    return (position.latitude, position.longitude);
  } catch (_) {
    return ammanFallback;
  }
}

/// Resolves display coordinates for a listing: real coordinates when the
/// backend supplied them, otherwise the center of its area or city. Null when
/// the place is unknown: such a home is never put somewhere it may not be.
(double, double)? listingCoordinates(Listing listing) {
  if (listing.latitude != null && listing.longitude != null) {
    return (listing.latitude!, listing.longitude!);
  }
  return _areaCentroids[listing.areaEn] ?? _cityCentroids[listing.cityEn];
}

/// Distance between a listing and a point, in kilometers. Null when the
/// listing's place is unknown.
double? listingDistanceKm(Listing listing, double lat, double lng) {
  final place = listingCoordinates(listing);
  if (place == null) return null;
  final (listingLat, listingLng) = place;
  return Geolocator.distanceBetween(listingLat, listingLng, lat, lng) / 1000.0;
}
