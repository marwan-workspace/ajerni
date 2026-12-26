import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/features/contract/qr_scanner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

// Exercise the real screen and controller without pretending to test optics.
class _Camera extends MobileScannerPlatform {
  final scans = StreamController<BarcodeCapture>.broadcast();
  bool denied = false;
  int starts = 0, toggles = 0, disposals = 0;
  @override
  Stream<BarcodeCapture> get barcodesStream => scans.stream;
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() => const SizedBox.expand();
  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    starts++;
    if (denied) throw const MobileScannerException(errorCode: MobileScannerErrorCode.permissionDenied);
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(640, 480),
    );
  }

  @override
  Future<void> toggleTorch() async {
    toggles++;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Future<void> dispose() async {
    disposals++;
  }

  void scan(String code) => scans.add(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
}

void main() {
  late _Camera camera;
  late MobileScannerPlatform original;
  setUp(() {
    original = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = camera = _Camera();
  });
  tearDown(() async {
    MobileScannerPlatform.instance = original;
    await camera.scans.close();
  });

  Future<void> open(WidgetTester tester, List<String?> replies) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(const Locale('en')),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              replies.add(
                await Navigator.push<String>(
                  context,
                  MaterialPageRoute(builder: (_) => QrScannerScreen(accepts: (s) => s == 'fixture-code')),
                ),
              );
            },
            child: const Text('Scan'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
  }

  testWidgets('refuses external links and consumes one valid scan per route', (tester) async {
    final replies = <String?>[];
    await open(tester, replies);
    await tester.tap(find.byTooltip('Turn flashlight on'));
    expect(camera.toggles, 1);
    camera.scan('https://unrelated.example/path');
    await tester.pumpAndSettle();
    expect(find.textContaining('External links are never opened'), findsOneWidget);
    expect(replies, isEmpty);
    camera.scan(' fixture-code ');
    camera.scan('fixture-code');
    await tester.pumpAndSettle();
    expect(replies, ['fixture-code']);
    expect(camera.disposals, 1);
  });

  testWidgets('a denied camera can retry or return to manual entry', (tester) async {
    camera.denied = true;
    final replies = <String?>[];
    await open(tester, replies);
    expect(camera.starts, 1);
    camera.denied = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(camera.starts, 2);
    await tester.tap(find.text('Enter code manually'));
    await tester.pumpAndSettle();
    expect(replies, [null]);
    expect(camera.disposals, 1);
  });
}
