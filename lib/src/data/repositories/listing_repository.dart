import '../models/listing.dart';
import '../mock/mock_listings.dart';

/// Abstract so a Supabase-backed implementation can replace the mock one
/// later without screens changing (see handoff section 15, Phase A).
abstract class ListingRepository {
  Future<List<Listing>> getListings();
  Future<Listing?> getListingById(String id);
  Future<List<Listing>> getListingsByOwner(String ownerId);
  Future<Listing> createListing(Listing listing);
  Future<Listing> updateListing(Listing listing);
  Future<void> removeListing(String id);
}

class MockListingRepository implements ListingRepository {
  final List<Listing> _listings = List.of(mockListings);

  // A deliberate, short simulated network delay — without it the skeleton
  // and loading-animation states never get a chance to render, since mock
  // data resolves on the same frame.
  static Future<void> _latency() => Future.delayed(const Duration(milliseconds: 650));

  @override
  Future<List<Listing>> getListings() async {
    await _latency();
    return List.unmodifiable(_listings);
  }

  @override
  Future<Listing?> getListingById(String id) async {
    await _latency();
    for (final l in _listings) {
      if (l.id == id) return l;
    }
    return null;
  }

  @override
  Future<List<Listing>> getListingsByOwner(String ownerId) async {
    await _latency();
    return _listings.where((l) => l.ownerId == ownerId).toList();
  }

  @override
  Future<Listing> createListing(Listing listing) async {
    _listings.insert(0, listing);
    return listing;
  }

  @override
  Future<Listing> updateListing(Listing listing) async {
    final i = _listings.indexWhere((l) => l.id == listing.id);
    if (i != -1) _listings[i] = listing;
    return listing;
  }

  @override
  Future<void> removeListing(String id) async {
    _listings.removeWhere((l) => l.id == id);
  }
}
