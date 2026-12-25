/// A rental listing. Bilingual copy is carried on the model (not through the
/// translation files) because it is content data, not UI chrome.
class Listing {
  final String id;
  final String ownerId;
  final String ownerName;
  final String ownerInitials;
  final bool ownerVerified;
  final String titleEn;
  final String titleAr;
  final String areaEn;
  final String areaAr;
  final String cityEn;
  final String cityAr;
  /// False when the source holds no lease terms; the values below are then only
  /// starting points for a contract and must not be shown as the owner's terms.
  final bool statesLeaseTerms;

  /// A home for sale: [priceJod] is the full price, not a monthly rent.
  final bool forSale;
  final num priceJod;

  /// [priceJod] for display: sale prices are large enough to need separators.
  String get priceText => forSale ? '$priceJod'.replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), ',') : '$priceJod';
  final num minPriceJod;
  final int beds;
  final int baths;
  final int areaSqm;
  final bool verifiedTitle;
  final String descriptionEn;
  final String descriptionAr;
  final List<String> amenityKeys;
  final int leaseDurationMonths;
  final String paymentScheduleKey;
  final String utilitiesKey;
  final int archVariant;
  final double rating;
  final int reviewCount;
  final bool featured;
  final bool isNew;

  /// Asset path for a real photo (e.g. 'assets/images/listings/l1.jpg').
  /// Null falls back to the painted [ListingImagePlaceholder] illustration.
  final String? photoAsset;

  /// Network URL for a backend-served cover photo (e.g.
  /// `/api/v1/properties/{id}/photos/{photoId}/content`). Takes precedence over
  /// [photoAsset] when present; falls back cleanly on error.
  final String? photoUrl;

  /// Coarse coordinates (backend sends a privacy-snapped mapPin). Null when
  /// the source listing has none; map/radius code falls back to a
  /// neighborhood centroid lookup in that case.
  final double? latitude;
  final double? longitude;

  final String? propertyType;

  const Listing({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.ownerInitials,
    required this.ownerVerified,
    required this.titleEn,
    required this.titleAr,
    required this.areaEn,
    required this.areaAr,
    required this.cityEn,
    required this.cityAr,
    required this.priceJod,
    required this.minPriceJod,
    required this.beds,
    required this.baths,
    required this.areaSqm,
    required this.verifiedTitle,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.amenityKeys,
    required this.leaseDurationMonths,
    required this.paymentScheduleKey,
    required this.utilitiesKey,
    this.archVariant = 0,
    this.rating = 4.6,
    this.reviewCount = 0,
    this.featured = false,
    this.isNew = false,
    this.photoAsset,
    this.photoUrl,
    this.latitude,
    this.longitude,
    this.propertyType,
    this.forSale = false,
    this.statesLeaseTerms = true,
  });

  Listing copyWith({
    String? titleEn,
    String? titleAr,
    String? areaEn,
    String? areaAr,
    num? priceJod,
    num? minPriceJod,
    int? beds,
    int? baths,
    int? areaSqm,
    String? descriptionEn,
    String? descriptionAr,
    bool? forSale,
  }) =>
      Listing(
        id: id,
        ownerId: ownerId,
        ownerName: ownerName,
        ownerInitials: ownerInitials,
        ownerVerified: ownerVerified,
        titleEn: titleEn ?? this.titleEn,
        titleAr: titleAr ?? this.titleAr,
        areaEn: areaEn ?? this.areaEn,
        areaAr: areaAr ?? this.areaAr,
        cityEn: cityEn,
        cityAr: cityAr,
        priceJod: priceJod ?? this.priceJod,
        minPriceJod: minPriceJod ?? this.minPriceJod,
        beds: beds ?? this.beds,
        baths: baths ?? this.baths,
        areaSqm: areaSqm ?? this.areaSqm,
        verifiedTitle: verifiedTitle,
        descriptionEn: descriptionEn ?? this.descriptionEn,
        descriptionAr: descriptionAr ?? this.descriptionAr,
        amenityKeys: amenityKeys,
        leaseDurationMonths: leaseDurationMonths,
        paymentScheduleKey: paymentScheduleKey,
        utilitiesKey: utilitiesKey,
        archVariant: archVariant,
        rating: rating,
        reviewCount: reviewCount,
        featured: featured,
        forSale: forSale ?? this.forSale,
        statesLeaseTerms: statesLeaseTerms,
        isNew: isNew,
        photoAsset: photoAsset,
        photoUrl: photoUrl,
        latitude: latitude,
        longitude: longitude,
        propertyType: propertyType,
      );

  String title(bool isAr) => isAr ? titleAr : titleEn;
  String area(bool isAr) => isAr ? areaAr : areaEn;
  String city(bool isAr) => isAr ? cityAr : cityEn;
  String description(bool isAr) => isAr ? descriptionAr : descriptionEn;
  String locationLineFor(bool isAr) {
    final a = area(isAr).trim();
    final c = city(isAr).trim();
    if (a.isEmpty) return c;
    if (c.isEmpty) return a;
    return isAr ? '$a، $c' : '$a, $c';
  }
}
