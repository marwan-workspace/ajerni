import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Gallery reuse and cross-city matches have different reasons', () {
    const item = {'id': 'a', 'city': 'Amman', 'title': 'Apartment'};
    for (final reason in ['shared_gallery', 'same_photo_different_city']) {
      final signal = FalseListingSignal.fromJson({
        'first': item,
        'second': {...item, 'id': 'b'},
        'reason': reason,
      });
      expect(signal.sharedGallery, reason == 'shared_gallery');
    }
  });
}
