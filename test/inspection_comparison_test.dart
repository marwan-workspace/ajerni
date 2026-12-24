import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:ajerni_app/src/features/rentals/inspection_comparison_card.dart';
import 'package:ajerni_app/src/features/rentals/photo_evidence_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

InspectionFinding _finding(String room, String item, String condition) => InspectionFinding(room, item, condition, null);

void main() {
  test('findings are matched by room and item, never guessed', () {
    final rows = compareInspectionFindings(
      [
        _finding('Kitchen', 'Sink', 'good'),
        _finding('Hall', 'Door', 'good'),
        _finding('Bath', 'Tap', 'good'),
        _finding('Room', 'Wall', 'good'),
        _finding('room ', 'wall', 'wear'),
      ],
      [
        _finding(' kitchen', 'SINK', 'damage'),
        _finding('Hall', 'Door', 'good'),
        _finding('Balcony', 'Rail', 'wear'),
        _finding('Room', 'Wall', 'good'),
      ],
    );
    expect({for (final row in rows) row.label.item: row.change}, {
      'Sink': FindingChange.changed,
      'Door': FindingChange.unchanged,
      'Tap': FindingChange.checkInOnly,
      'Wall': FindingChange.ambiguous,
      'Rail': FindingChange.checkOutOnly,
    });
  });

  test('a photo is recognised by its bytes, not its name', () {
    expect(photoContentType(Uint8List.fromList([255, 216, 255, 0])), 'image/jpeg');
    expect(photoContentType(Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10])), 'image/png');
    expect(photoContentType(Uint8List.fromList([60, 104, 116, 109, 108])), isNull);
  });
}
