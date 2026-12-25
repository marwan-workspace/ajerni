import 'package:ajerni_app/src/data/repositories/jod.dart';
import 'package:ajerni_app/src/data/repositories/owner_listing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rents keep their fils and whole dinars stay whole', () {
    expect('${parseJod('350.000')}', '350');
    expect('${parseJod('350.250')}', '350.25');
    expect('${parseJod('350.005')}', '350.005');
    expect('${parseJod('9999999999.999')}', '9999999999.999');
    for (final wrong in ['', '-1', '350.0001', '1,000', 'abc', '99999999999']) {
      expect(parseJod(wrong), isNull, reason: wrong);
    }
  });

  test('differences are exact to the fils', () {
    expect('${jodDifference(350.3, 350.1)}', '0.2');
    expect('${jodDifference(330, 350.5)}', '-20.5');
    expect('${jodDifference(400, 350)}', '50');
  });

  test('an owner draft sends the exact rent', () {
    const draft = OwnerDraft(title: 'Flat', city: 'Amman', addressLine: 'St 1', priceJod: 350.255);
    expect(draft.toJson()['monthlyRentJod'], '350.255');
  });
}
