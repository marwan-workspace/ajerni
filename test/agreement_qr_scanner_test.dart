import 'dart:async';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/contract/agreement_qr_scanner_screen.dart';
import 'package:ajerni_app/src/features/contract/verify_contract_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _apiBase = 'https://api.ajerni.test/api/v1';
const _emulatorApiBase = 'http://10.0.2.2:3000/api/v1';
const _docId = 'd69308c8-b999-42c0-a78c-1e9434def844';
// SHA-256('abc')
const _abcDigest =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
const _validHtml = '<body><form data-digest="$_abcDigest"></form></body>';
const _htmlHeaders = {'content-type': 'text/html; charset=utf-8'};

/// Simulated scanner-input session for automated widget tests.
/// Distinct from physical/emulator camera acceptance.
class _FakeQrScannerSession extends QrScannerSession {
  _FakeQrScannerSession({
    this.statusOnStart = QrCameraStatus.ready,
    this.initialTorch = QrTorchMode.off,
  });

  final QrCameraStatus statusOnStart;
  final QrTorchMode initialTorch;
  final _controller = StreamController<String>.broadcast();
  QrCameraStatus _status = QrCameraStatus.starting;
  QrTorchMode _torch = QrTorchMode.unavailable;
  int startCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int torchToggleCalls = 0;
  bool disposed = false;

  @override
  QrCameraStatus get status => _status;

  @override
  QrTorchMode get torchMode => _torch;

  @override
  Stream<String> get detections => _controller.stream;

  void emit(String raw) {
    if (!disposed) _controller.add(raw);
  }

  void setStatus(QrCameraStatus next, {QrTorchMode? torch}) {
    _status = next;
    if (torch != null) _torch = torch;
    notifyListeners();
  }

  @override
  Future<void> start() async {
    startCalls++;
    _status = statusOnStart;
    _torch = statusOnStart == QrCameraStatus.ready
        ? initialTorch
        : QrTorchMode.unavailable;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> toggleTorch() async {
    torchToggleCalls++;
    if (_torch == QrTorchMode.off) {
      _torch = QrTorchMode.on;
    } else if (_torch == QrTorchMode.on) {
      _torch = QrTorchMode.off;
    }
    notifyListeners();
  }

  @override
  Widget buildPreview(BuildContext context, Rect? scanWindow) =>
      const ColoredBox(key: ValueKey('fake-camera-preview'), color: Colors.black);

  @override
  void dispose() {
    disposed = true;
    _controller.close();
    super.dispose();
  }
}

Widget _app(
  Widget home, {
  String apiUrl = _apiBase,
  Locale locale = const Locale('en'),
  bool dark = false,
}) => ProviderScope(
  overrides: [connectedApiUrlProvider.overrideWithValue(apiUrl)],
  child: MaterialApp(
    locale: locale,
    theme: dark ? AppTheme.dark(locale) : AppTheme.build(locale),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  ),
);

void main() {
  group('AgreementQrScannerScreen (simulated scanner-input tests)', () {
    testWidgets(
      'rejects malformed data and unrelated URLs locally, suppresses duplicates, then accepts valid code once',
      (tester) async {
        final session = _FakeQrScannerSession();
        String? popped = 'UNSET';
        int popCount = 0;

        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () async {
                      popped = await Navigator.of(context).push<String>(
                        MaterialPageRoute(
                          builder: (_) => AgreementQrScannerScreen(
                            createSession: () => session,
                            isSupportedCode: (raw) => raw == _docId,
                          ),
                        ),
                      );
                      popCount++;
                    },
                    child: const Text('Open scanner'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        await tester.tap(find.text('Open scanner'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('fake-camera-preview')), findsOneWidget);
        expect(session.startCalls, 1);

        // Malformed & untrusted external URLs must never pop or execute.
        session.emit('https://evil.example/agreement-verification/$_docId');
        session.emit('https://evil.example/agreement-verification/$_docId');
        session.emit('javascript:alert(1)');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.textContaining('not a recognized Ajerni agreement code'),
          findsOneWidget,
        );
        expect(popCount, 0);

        // Rapid duplicate valid scans must only pop once.
        session.emit(_docId);
        session.emit(_docId);
        session.emit(_docId);
        await tester.pumpAndSettle();

        expect(popCount, 1);
        expect(popped, _docId);
        expect(session.pauseCalls, greaterThanOrEqualTo(1));
        expect(session.disposed, isTrue);
      },
    );

    testWidgets('flashlight toggles when supported and hides when unavailable', (
      tester,
    ) async {
      final session = _FakeQrScannerSession(initialTorch: QrTorchMode.off);
      await tester.pumpWidget(
        _app(
          AgreementQrScannerScreen(
            createSession: () => session,
            isSupportedCode: (_) => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final torchBtn = find.byKey(const ValueKey('qr-torch-toggle'));
      expect(torchBtn, findsOneWidget);
      expect(find.byTooltip('Turn flashlight on'), findsOneWidget);

      await tester.tap(torchBtn);
      await tester.pump();
      expect(session.torchToggleCalls, 1);
      expect(find.byTooltip('Turn flashlight off'), findsOneWidget);

      await tester.tap(torchBtn);
      await tester.pump();
      expect(session.torchToggleCalls, 2);
      expect(find.byTooltip('Turn flashlight on'), findsOneWidget);

      session.setStatus(QrCameraStatus.ready, torch: QrTorchMode.unavailable);
      await tester.pump();
      expect(torchBtn, findsNothing);
    });

    testWidgets('handles background pause and foreground resume cleanly', (
      tester,
    ) async {
      final session = _FakeQrScannerSession();
      await tester.pumpWidget(
        _app(
          AgreementQrScannerScreen(
            createSession: () => session,
            isSupportedCode: (_) => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(session.pauseCalls, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(session.resumeCalls, 1);
    });

    testWidgets(
      'handles permission denied, permanently denied settings action, and camera unavailable states',
      (tester) async {
        final session = _FakeQrScannerSession(
          statusOnStart: QrCameraStatus.permissionDenied,
        );
        var settingsOpened = 0;

        await tester.pumpWidget(
          _app(
            AgreementQrScannerScreen(
              createSession: () => session,
              isSupportedCode: (_) => true,
              openAppSettings: () async {
                settingsOpened++;
                return true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Camera access is needed'), findsOneWidget);
        expect(find.text('Allow camera access'), findsOneWidget);
        expect(find.text('Enter code manually'), findsOneWidget);

        await tester.tap(find.text('Allow camera access'));
        await tester.pump();
        expect(session.startCalls, 2);

        session.setStatus(QrCameraStatus.permissionPermanentlyDenied);
        await tester.pumpAndSettle();
        expect(find.text('Camera access is turned off'), findsOneWidget);
        await tester.tap(find.text('Open app settings'));
        await tester.pump();
        expect(settingsOpened, 1);

        session.setStatus(QrCameraStatus.unavailable);
        await tester.pumpAndSettle();
        expect(find.text('Camera is unavailable'), findsOneWidget);
        expect(find.text('Enter code manually'), findsOneWidget);
      },
    );

    testWidgets('cancellation returns null without modifying verification state', (
      tester,
    ) async {
      final session = _FakeQrScannerSession();
      String? result = 'UNCHANGED';
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => AgreementQrScannerScreen(
                        createSession: () => session,
                        isSupportedCode: (_) => true,
                      ),
                    ),
                  );
                },
                child: const Text('Launch'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('renders Arabic RTL at 320px and 200% text without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final session = _FakeQrScannerSession();
      await tester.pumpWidget(
        _app(
          AgreementQrScannerScreen(
            createSession: () => session,
            isSupportedCode: (_) => false,
          ),
          locale: const Locale('ar'),
          dark: true,
        ),
      );
      await tester.pumpAndSettle();
      session.emit('https://untrusted.example/x');
      await tester.pump();
      expect(find.text('مسح رمز QR للعقد'), findsOneWidget);
      expect(find.text('إدخال الرمز يدوياً'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('VerifyContractCodeScreen QR verification flow (simulated input)', () {
    testWidgets(
      'scans legacy & canonical QR links, verifies digest, and compares matching & modified PDFs on-device',
      (tester) async {
        final requests = <Uri>[];
        final client = MockClient((request) async {
          requests.add(request.url);
          return http.Response(_validHtml, 200, headers: _htmlHeaders);
        });
        addTearDown(client.close);

        List<int>? pdfBytes = 'abc'.codeUnits;
        final session = _FakeQrScannerSession();

        await tester.pumpWidget(
          _app(
            VerifyContractCodeScreen(
              connected: true,
              client: client,
              pickPdf: () async => pdfBytes,
              createScannerSession: () => session,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('verify-scan-qr-button')));
        await tester.pumpAndSettle();

        // Untrusted link rejected without any HTTP call.
        session.emit('https://evil.test/api/v1/agreement-verification/$_docId');
        await tester.pump();
        expect(requests, isEmpty);

        // Existing legacy issued QR link accepted and verified via canonical route.
        session.emit('$_apiBase/demo-agreement-verification/$_docId');
        await tester.pumpAndSettle();

        expect(requests, [Uri.parse('$_apiBase/agreement-verification/$_docId')]);
        expect(find.text(_abcDigest), findsOneWidget);

        // Matching PDF bytes pass on-device SHA-256 comparison.
        await tester.ensureVisible(find.text('Compare PDF'));
        await tester.tap(find.text('Compare PDF'));
        await tester.pumpAndSettle();
        expect(
          find.text('This PDF matches the issued copy.'),
          findsOneWidget,
        );

        // Modified PDF bytes fail comparison without uploading the PDF.
        pdfBytes = 'abd'.codeUnits;
        await tester.tap(find.text('Compare PDF'));
        await tester.pumpAndSettle();
        expect(
          find.text('This PDF differs from the issued copy.'),
          findsOneWidget,
        );
        // Only the initial public digest GET was made; PDF never left the device.
        expect(requests, hasLength(1));
      },
    );

    testWidgets(
      'emulator accepts loopback QR URL and reports not-found (404) cleanly',
      (tester) async {
        final client = MockClient((request) async {
          expect(request.url.host, '10.0.2.2');
          return http.Response('', 404);
        });
        addTearDown(client.close);

        await tester.pumpWidget(
          _app(
            VerifyContractCodeScreen(
              connected: true,
              client: client,
              scanQr: () async =>
                  'http://127.0.0.1:3000/api/v1/agreement-verification/$_docId',
            ),
            apiUrl: _emulatorApiBase,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('verify-scan-qr-button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('not found'), findsOneWidget);
      },
    );
  });
}
