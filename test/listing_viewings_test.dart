import 'package:ajerni_app/src/data/repositories/listing_viewings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appointment actions reflect participant role, state and time', () {
    PrivateViewing viewing(ViewingStatus status) => PrivateViewing.fromJson({
      'id': 'fixture',
      'ownerId': 'owner',
      'inquirerId': 'inquirer',
      'startsAt': '2026-12-07T17:00:00+03:00',
      'durationMinutes': 35,
      'status': status.name,
    });

    final now = DateTime.utc(2026, 12, 7, 13);
    final before = viewing(ViewingStatus.requested);
    expect(before.startsAt.toUtc(), DateTime.utc(2026, 12, 7, 14));
    expect(before.availableActions('owner', now), [
      ViewingAction.confirm,
      ViewingAction.decline,
      ViewingAction.cancel,
    ]);
    expect(before.availableActions('inquirer', now), [ViewingAction.cancel]);
    expect(before.availableActions('outsider', now), isEmpty);
    expect(before.availableActions('owner', before.startsAt), isEmpty);
    expect(viewing(ViewingStatus.confirmed).availableActions('owner', now), [
      ViewingAction.cancel,
    ]);
    expect(
      viewing(ViewingStatus.cancelled).availableActions('owner', now),
      isEmpty,
    );
  });
}
