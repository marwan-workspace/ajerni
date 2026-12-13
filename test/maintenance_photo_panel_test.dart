import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/maintenance_photos_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/rentals/connected_maintenance_photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tenant extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('tenant', 'GP1 tenant', 'tenant', false),
  );
}

class _Photos extends Fake implements MaintenancePhotosRepository {
  int requests = 0;
  final slowResponse = Completer<MaintenancePhotos>();

  @override
  Future<MaintenancePhotos> list(String requestId) async {
    expect(requestId, 'ticket');
    requests++;
    if (requests == 1) throw Exception('Temporary connection failure');
    if (requests == 2) return (canUpload: true, items: <MaintenancePhoto>[]);
    if (requests == 3) return slowResponse.future;
    return (canUpload: false, items: [(id: 'processed', position: 1)]);
  }
}

void main() {
  testWidgets('maintenance photos retry and refresh when reopening the panel', (
    tester,
  ) async {
    final photos = _Photos();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedAccountProvider.overrideWith(_Tenant.new),
          maintenancePhotosRepositoryProvider.overrideWithValue(photos),
        ],
        child: const MaterialApp(
          localizationsDelegates: [AppLocalizations.delegate],
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConnectedMaintenancePhotos(
                requestId: 'ticket',
                actor: 'tenant',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final header = find.text('Maintenance photos');
    expect(photos.requests, 0);
    await tester.tap(header);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No maintenance photos yet'), findsOneWidget);
    expect(find.text('Add photo'), findsOneWidget);
    await tester.tap(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(photos.requests, 3);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Reopen before the previous request returns. Only the latest permissions apply.
    await tester.tap(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(photos.requests, 4);
    photos.slowResponse.complete((
      canUpload: true,
      items: <MaintenancePhoto>[],
    ));
    await tester.pumpAndSettle();
    expect(find.text('Photo 1'), findsOneWidget);
    expect(find.text('Add photo'), findsNothing);
  });
}
