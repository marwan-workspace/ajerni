import '../models/report.dart';
import 'listing_repository.dart';

abstract class AdminRepository {
  Future<List<Report>> getReports();
  Future<void> resolveReport(String id);
  Future<void> removeListing(String id);
}

class MockAdminRepository implements AdminRepository {
  final ListingRepository listingRepository;
  MockAdminRepository(this.listingRepository);

  final List<Report> _reports = [
    const Report(
      id: 'r1',
      listingTitleEn: 'Spacious apartment in Khalda',
      listingTitleAr: 'شقة واسعة في خلدا',
      reporterName: 'Yousef Barakat',
      reasonEn: 'Listing photos do not match the property.',
      reasonAr: 'صور الإعلان لا تطابق العقار.',
    ),
    const Report(
      id: 'r2',
      listingTitleEn: 'Modern studio in Abdoun',
      listingTitleAr: 'استديو حديث في عبدون',
      reporterName: 'Dana Qasem',
      reasonEn: 'Owner asked for a cash deposit outside the app.',
      reasonAr: 'طلب المالك عربوناً نقدياً خارج التطبيق.',
    ),
  ];

  @override
  Future<List<Report>> getReports() async => List.unmodifiable(_reports);

  @override
  Future<void> resolveReport(String id) async {
    final idx = _reports.indexWhere((r) => r.id == id);
    if (idx != -1) _reports[idx] = _reports[idx].copyWith(resolved: true);
  }

  @override
  Future<void> removeListing(String id) async => listingRepository.removeListing(id);
}
