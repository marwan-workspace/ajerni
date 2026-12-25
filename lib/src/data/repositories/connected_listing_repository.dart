import '../../core/geo/place_names.dart';
import '../models/listing.dart';
import 'connected_api.dart';
import 'listing_repository.dart';
import 'jod.dart';

final _arabic = RegExp(r'[؀-ۿ]');
const _bedroomWords = {'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5};
const _cityAr = {'Amman': 'عمّان', 'Irbid': 'إربد', 'Zarqa': 'الزرقاء', 'Aqaba': 'العقبة', 'Salt': 'السلط'};

/// Splits copy like "Two bedrooms · Shmeisani · غرفتا نوم" into its English and
/// Arabic parts. The backend stores both languages in a single text field.
({String en, String ar}) _bilingual(String? text) {
  final parts = (text ?? '')
      .replaceFirst(RegExp(r'^\[Demo\]\s*'), '')
      .split('·')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final latin = parts.where((p) => !_arabic.hasMatch(p)).toList();
  final arabic = parts.where(_arabic.hasMatch).toList();
  return (en: latin.join(' · '), ar: arabic.join(' · '));
}

/// One language of a stored title such as "English title · area · Arabic title".
String bilingualTitle(String stored, {required bool arabic}) {
  final title = _bilingual(stored);
  final wanted = arabic ? title.ar : title.en;
  final other = arabic ? title.en : title.ar;
  return (wanted.isEmpty ? other : wanted).split(' · ').first;
}

/// Bundled stock photo for a listing id, used when the listing has no
/// uploaded cover. Deterministic so a listing keeps the same image.
String fallbackListingPhotoAsset(String id) {
  final index = id.codeUnits.fold<int>(0, (a, b) => a + b) % 8 + 1;
  return 'assets/images/listings/l$index.jpg';
}

/// Turns a backend listing into the app's [Listing]. Values the backend does
/// not hold (owner, ratings) are left empty rather than invented, and the cards
/// hide them. A home offered for rent and sale is shown as a rental.
Listing? listingFromBackend(
  Map<String, dynamic> json, {
  String Function(String propertyId, String photoId)? photoUrlBuilder,
}) {
  final rent = json['monthlyRent'];
  final forSale = rent is! Map<String, dynamic>;
  final money = forSale ? json['salePrice'] : rent;
  if (money is! Map<String, dynamic> || money['currency'] != 'JOD') return null;
  final price = parseJod(money['amount'] as String? ?? '');
  if (price == null) return null;

  final id = json['id'] as String;
  final rawTitle = json['title'] as String? ?? '';
  final titleEn = bilingualTitle(rawTitle, arabic: false);
  final titleAr = bilingualTitle(rawTitle, arabic: true);
  final description = _bilingual(json['description'] as String?);
  final neighborhood = (json['neighborhood'] as String?) ?? '';
  final city = (json['city'] as String?) ?? '';

  final beds = json['bedrooms'] as int? ??
      (() {
        final match = RegExp(r'\b(one|two|three|four|five)\s+bed', caseSensitive: false).firstMatch(rawTitle);
        return match == null ? 0 : _bedroomWords[match.group(1)!.toLowerCase()]!;
      })();
  final area = json['areaSqm'] as int? ??
      int.tryParse(RegExp(r'(\d+)\s*m²').firstMatch(json['description'] as String? ?? '')?.group(1) ?? '') ??
      0;
  final mapPin = json['mapPin'] as Map<String, dynamic>?;
  final latitudeE2 = mapPin?['latitudeE2'] as int?;
  final longitudeE2 = mapPin?['longitudeE2'] as int?;
  final coverPhotoId = json['coverPhotoId'] as String?;
  final photoUrl = (coverPhotoId != null && coverPhotoId.isNotEmpty && photoUrlBuilder != null)
      ? photoUrlBuilder(id, coverPhotoId)
      : null;

  return Listing(
    id: id,
    ownerId: '',
    ownerName: 'Ajerni owner',
    ownerInitials: 'AO',
    ownerVerified: false,
    titleEn: titleEn,
    titleAr: titleAr,
    areaEn: placeName(neighborhood, arabic: false),
    areaAr: placeName(neighborhood, arabic: true),
    cityEn: city,
    cityAr: _cityAr[city] ?? city,
    forSale: forSale,
    priceJod: price,
    minPriceJod: price,
    beds: beds,
    baths: json['bathrooms'] as int? ?? 0,
    areaSqm: area,
    verifiedTitle: false,
    descriptionEn: description.en,
    descriptionAr: description.ar.isEmpty ? description.en : description.ar,
    amenityKeys: (json['amenities'] as List<dynamic>?)?.cast<String>() ?? const [],
    statesLeaseTerms: false,
    leaseDurationMonths: 12,
    paymentScheduleKey: 'monthly',
    utilitiesKey: 'tenant',
    archVariant: id.codeUnits.fold<int>(0, (a, b) => a + b),
    rating: 0,
    photoUrl: photoUrl,
    // Listings without an uploaded cover still show a real photo: a stable
    // pick from the bundled stock set (same listing -> same image on every
    // screen). An uploaded cover in [photoUrl] always takes precedence.
    photoAsset: fallbackListingPhotoAsset(id),
    latitude: latitudeE2 == null ? null : latitudeE2 / 100.0,
    longitude: longitudeE2 == null ? null : longitudeE2 / 100.0,
    propertyType: json['propertyType'] as String?,
  );
}

/// Reads listings from the backend's public `/properties` endpoints.
/// Creating, editing and removing listings stays on the local fallback until
/// the owner side is connected.
class ConnectedListingRepository implements ListingRepository {
  ConnectedListingRepository(this._api, this._ownerSide);

  final ConnectedApi _api;
  final ListingRepository _ownerSide;

  String _photoContentUrl(String propertyId, String photoId) =>
      _api.resolve(['properties', propertyId, 'photos', photoId, 'content']).toString();

  @override
  Future<List<Listing>> getListings() async {
    final listings = <Listing>[];
    String? cursor;
    for (var page = 0; page < 10; page++) {
      final data = readApiObject(
        await _api.send('GET', ['properties'], query: {'limit': '50', 'cursor': ?cursor}),
      );
      for (final row in data['items'] as List<dynamic>) {
        final listing = listingFromBackend(
          row as Map<String, dynamic>,
          photoUrlBuilder: _photoContentUrl,
        );
        if (listing != null) listings.add(listing);
      }
      cursor = data['nextCursor'] as String?;
      if (cursor == null) break;
    }
    return listings;
  }

  @override
  Future<Listing?> getListingById(String id) async {
    final response = await _api.send('GET', ['properties', id]);
    if (response.statusCode == 404) return null;
    return listingFromBackend(readApiObject(response), photoUrlBuilder: _photoContentUrl);
  }

  /// Fetches the ordered public gallery photo URLs for a listing.
  Future<List<String>> getListingPhotoUrls(String id) async {
    final response = await _api.send('GET', ['properties', id, 'photos']);
    if (response.statusCode == 404) return const [];
    final data = readApiObject(response);
    final rawItems = (data['items'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList()
      ..sort((a, b) => ((a['position'] as int?) ?? 0).compareTo((b['position'] as int?) ?? 0));
    return [
      for (final item in rawItems)
        if (item['id'] is String && (item['id'] as String).isNotEmpty)
          _photoContentUrl(id, item['id'] as String),
    ];
  }

  @override
  Future<List<Listing>> getListingsByOwner(String ownerId) => _ownerSide.getListingsByOwner(ownerId);

  @override
  Future<Listing> createListing(Listing listing) => _ownerSide.createListing(listing);

  @override
  Future<Listing> updateListing(Listing listing) => _ownerSide.updateListing(listing);

  @override
  Future<void> removeListing(String id) => _ownerSide.removeListing(id);
}
