import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_app_bar.dart';

enum QrCameraStatus {
  starting,
  ready,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
  error,
}

enum QrTorchMode { unavailable, off, on }

/// Abstraction over the live camera QR scanner so platform camera behavior and
/// deterministic widget tests share the exact same UI, lifecycle, permission,
/// torch, and duplicate-suppression logic.
abstract class QrScannerSession extends ChangeNotifier {
  QrCameraStatus get status;
  QrTorchMode get torchMode;
  Stream<String> get detections;

  Future<void> start();
  Future<void> pause();
  Future<void> resume();
  Future<void> toggleTorch();
  Widget buildPreview(BuildContext context, Rect? scanWindow);
}

class MobileQrScannerSession extends QrScannerSession {
  MobileQrScannerSession()
    : _controller = MobileScannerController(
        autoStart: false,
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.normal,
        detectionTimeoutMs: 300,
      ) {
    _controller.addListener(_syncFromController);
    _subscription = _controller.barcodes.listen(_handleCapture);
  }

  final MobileScannerController _controller;
  final _detections = StreamController<String>.broadcast();
  StreamSubscription<BarcodeCapture>? _subscription;
  QrCameraStatus _status = QrCameraStatus.starting;
  QrTorchMode _torchMode = QrTorchMode.unavailable;
  int _permissionDenials = 0;
  bool _disposed = false;
  bool _pausedByLifecycle = false;

  @override
  QrCameraStatus get status => _status;

  @override
  QrTorchMode get torchMode => _torchMode;

  @override
  Stream<String> get detections => _detections.stream;

  bool get _platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _handleCapture(BarcodeCapture capture) {
    if (_disposed || _pausedByLifecycle) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        _detections.add(value);
        return;
      }
    }
  }

  void _syncFromController() {
    if (_disposed) return;
    final state = _controller.value;
    final nextTorch = switch (state.torchState) {
      TorchState.on => QrTorchMode.on,
      TorchState.off || TorchState.auto => QrTorchMode.off,
      TorchState.unavailable => QrTorchMode.unavailable,
    };
    QrCameraStatus nextStatus = _status;
    if (state.error case final MobileScannerException error) {
      nextStatus = _mapError(error.errorCode);
    } else if (state.isRunning) {
      nextStatus = QrCameraStatus.ready;
    } else if (state.isStarting) {
      nextStatus = QrCameraStatus.starting;
    }
    if (nextTorch != _torchMode || nextStatus != _status) {
      _torchMode = nextTorch;
      _status = nextStatus;
      notifyListeners();
    }
  }

  QrCameraStatus _mapError(MobileScannerErrorCode code) => switch (code) {
    MobileScannerErrorCode.permissionDenied =>
      _permissionDenials > 1
          ? QrCameraStatus.permissionPermanentlyDenied
          : QrCameraStatus.permissionDenied,
    MobileScannerErrorCode.unsupported => QrCameraStatus.unavailable,
    _ => QrCameraStatus.error,
  };

  @override
  Future<void> start() async {
    if (_disposed) return;
    if (!_platformSupported) {
      _status = QrCameraStatus.unavailable;
      _torchMode = QrTorchMode.unavailable;
      notifyListeners();
      return;
    }
    _pausedByLifecycle = false;
    _status = QrCameraStatus.starting;
    notifyListeners();
    try {
      await _controller.start();
      if (_disposed) return;
      _syncFromController();
      if (_controller.value.availableCameras == 0) {
        _status = QrCameraStatus.unavailable;
        _torchMode = QrTorchMode.unavailable;
        notifyListeners();
      } else if (_controller.value.error == null &&
          _controller.value.isRunning) {
        _permissionDenials = 0;
        _status = QrCameraStatus.ready;
        notifyListeners();
      }
    } on MobileScannerException catch (error) {
      if (_disposed) return;
      if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
        _permissionDenials++;
      }
      _status = _mapError(error.errorCode);
      _torchMode = QrTorchMode.unavailable;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      _status = QrCameraStatus.error;
      _torchMode = QrTorchMode.unavailable;
      notifyListeners();
    }
  }

  @override
  Future<void> pause() async {
    if (_disposed || _pausedByLifecycle) return;
    _pausedByLifecycle = true;
    try {
      await _controller.stop();
    } catch (_) {
      // Camera may already be stopped or uninitialized.
    }
  }

  @override
  Future<void> resume() async {
    if (_disposed || !_pausedByLifecycle) return;
    _pausedByLifecycle = false;
    await start();
  }

  @override
  Future<void> toggleTorch() async {
    if (_disposed ||
        _status != QrCameraStatus.ready ||
        _torchMode == QrTorchMode.unavailable) {
      return;
    }
    try {
      await _controller.toggleTorch();
      _syncFromController();
    } catch (_) {
      if (!_disposed) {
        _torchMode = QrTorchMode.unavailable;
        notifyListeners();
      }
    }
  }

  @override
  Widget buildPreview(BuildContext context, Rect? scanWindow) {
    return MobileScanner(
      controller: _controller,
      scanWindow: scanWindow,
      useAppLifecycleState: false,
      placeholderBuilder: (_) => const ColoredBox(color: Colors.black),
      errorBuilder: (_, _) => const ColoredBox(color: Colors.black),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.removeListener(_syncFromController);
    _subscription?.cancel();
    _detections.close();
    unawaited(_controller.dispose());
    super.dispose();
  }
}

/// Native camera QR scanner for Ajerni agreement verification.
///
/// Validates scanned QR text locally through [isSupportedCode] before returning.
/// Untrusted or external URLs are rejected on-device and never opened.
class AgreementQrScannerScreen extends StatefulWidget {
  const AgreementQrScannerScreen({
    super.key,
    required this.isSupportedCode,
    this.createSession,
    this.openAppSettings,
    this.now,
  });

  final bool Function(String rawValue) isSupportedCode;
  final QrScannerSession Function()? createSession;
  final Future<bool> Function()? openAppSettings;
  final DateTime Function()? now;

  @override
  State<AgreementQrScannerScreen> createState() =>
      _AgreementQrScannerScreenState();
}

class _AgreementQrScannerScreenState extends State<AgreementQrScannerScreen>
    with WidgetsBindingObserver {
  late final QrScannerSession _session;
  StreamSubscription<String>? _detectionSub;
  bool _accepted = false;
  String? _invalidNotice;
  String? _lastRejectedValue;
  DateTime? _lastRejectedAt;
  Timer? _noticeTimer;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = (widget.createSession ?? MobileQrScannerSession.new)();
    _session.addListener(_onSessionChanged);
    _detectionSub = _session.detections.listen(_onDetection);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_session.start());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    _detectionSub?.cancel();
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_accepted) return;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_session.pause());
      case AppLifecycleState.resumed:
        unawaited(_session.resume());
    }
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  void _onDetection(String raw) {
    if (_accepted || !mounted) return;
    final value = raw.trim();
    if (value.isEmpty) return;
    if (widget.isSupportedCode(value)) {
      _accepted = true;
      _noticeTimer?.cancel();
      unawaited(_session.pause());
      Navigator.of(context).pop<String>(value);
      return;
    }
    final currentTime = _now();
    if (_lastRejectedValue == value &&
        _lastRejectedAt != null &&
        currentTime.difference(_lastRejectedAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastRejectedValue = value;
    _lastRejectedAt = currentTime;
    _noticeTimer?.cancel();
    setState(() => _invalidNotice = 'qrScannerInvalidCode');
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _invalidNotice = null);
    });
  }

  Future<void> _openSettings() async {
    try {
      await (widget.openAppSettings ?? Geolocator.openAppSettings)();
    } catch (_) {
      // Platform settings launch is best-effort; manual entry remains available.
    }
  }

  void _cancel() {
    if (_accepted) return;
    unawaited(_session.pause());
    Navigator.of(context).pop<String>(null);
  }

  Widget _stateFallback(
    BuildContext context, {
    required IconData icon,
    required String titleKey,
    required String bodyKey,
    Widget? primaryAction,
  }) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimens.screenPadding),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: dark ? context.surfaces.card : AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: dark ? context.surfaces.borderSubtle : AppColors.border,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: dark
                          ? colors.primaryContainer
                          : AppColors.badgeGreenBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 30,
                      color: dark
                          ? colors.onPrimaryContainer
                          : AppColors.badgeGreenText,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  context.t(titleKey),
                  style: context.type.cardTitle,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  context.t(bodyKey),
                  style: context.type.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                if (primaryAction != null) ...[
                  primaryAction,
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _cancel,
                  icon: const Icon(Icons.keyboard_outlined),
                  label: Text(context.t('qrScannerEnterManually')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cameraBody(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final frameSide = (size.shortestSide * 0.64).clamp(160.0, 280.0);
        final topOffset = ((size.height - frameSide) * 0.36).clamp(
          16.0,
          (size.height - frameSide).clamp(16.0, double.infinity),
        );
        final scanWindow = Rect.fromLTWH(
          (size.width - frameSide) / 2,
          topOffset,
          frameSide,
          frameSide,
        );
        final colors = Theme.of(context).colorScheme;
        return Stack(
          fit: StackFit.expand,
          children: [
            _session.buildPreview(context, scanWindow),
            IgnorePointer(
              child: CustomPaint(
                painter: _ScanFramePainter(
                  window: scanWindow,
                  frameColor: AppColors.greenSoft,
                ),
              ),
            ),
            if (_session.status == QrCameraStatus.starting)
              ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 12),
                      Text(
                        context.t('qrScannerStarting'),
                        style: context.type.body.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_invalidNotice case final String key)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Semantics(
                              liveRegion: true,
                              child: Material(
                                color: colors.errorContainer,
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        color: colors.onErrorContainer,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          context.t(key),
                                          style: context.type.small.copyWith(
                                            color: colors.onErrorContainer,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Material(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  context.t('qrScannerInstruction'),
                                  style: context.type.body.copyWith(
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                          color: Colors.white70,
                                        ),
                                        minimumSize: const Size(0, 48),
                                      ),
                                      onPressed: _cancel,
                                      icon: const Icon(Icons.keyboard_outlined),
                                      label: Text(
                                        context.t('qrScannerEnterManually'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final status = _session.status;
    final torch = _session.torchMode;
    final showCamera =
        status == QrCameraStatus.starting || status == QrCameraStatus.ready;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        backgroundColor: showCamera
            ? Colors.black
            : (dark ? context.surfaces.page : AppColors.sand),
        appBar: GlassAppBar(
          title: context.t('qrScannerTitle'),
          leading: IconButton(
            tooltip: context.t('qrScannerCancel'),
            icon: const Icon(Icons.close),
            onPressed: _cancel,
          ),
          actions: [
            if (showCamera && torch != QrTorchMode.unavailable)
              IconButton(
                key: const ValueKey('qr-torch-toggle'),
                tooltip: context.t(
                  torch == QrTorchMode.on
                      ? 'qrScannerTorchOff'
                      : 'qrScannerTorchOn',
                ),
                icon: Icon(
                  torch == QrTorchMode.on
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                ),
                onPressed: () => unawaited(_session.toggleTorch()),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: switch (status) {
            QrCameraStatus.starting ||
            QrCameraStatus.ready => _cameraBody(context),
            QrCameraStatus.permissionDenied => _stateFallback(
              context,
              icon: Icons.camera_alt_outlined,
              titleKey: 'qrScannerPermissionTitle',
              bodyKey: 'qrScannerPermissionBody',
              primaryAction: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => unawaited(_session.start()),
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(context.t('qrScannerPermissionRetry')),
              ),
            ),
            QrCameraStatus.permissionPermanentlyDenied => _stateFallback(
              context,
              icon: Icons.no_photography_outlined,
              titleKey: 'qrScannerPermissionPermanentTitle',
              bodyKey: 'qrScannerPermissionPermanentBody',
              primaryAction: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_outlined),
                label: Text(context.t('qrScannerOpenSettings')),
              ),
            ),
            QrCameraStatus.unavailable => _stateFallback(
              context,
              icon: Icons.videocam_off_outlined,
              titleKey: 'qrScannerUnavailableTitle',
              bodyKey: 'qrScannerUnavailableBody',
            ),
            QrCameraStatus.error => _stateFallback(
              context,
              icon: Icons.error_outline,
              titleKey: 'qrScannerErrorTitle',
              bodyKey: 'qrScannerErrorBody',
              primaryAction: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => unawaited(_session.start()),
                icon: const Icon(Icons.refresh),
                label: Text(context.t('qrScannerRetry')),
              ),
            ),
          },
        ),
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter({required this.window, required this.frameColor});

  final Rect window;
  final Color frameColor;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(window, const Radius.circular(18)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      overlay,
      Paint()..color = Colors.black.withValues(alpha: 0.56),
    );

    final border = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(window, const Radius.circular(18)),
      border,
    );

    final corner = Paint()
      ..color = frameColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const length = 26.0;
    final l = window.left;
    final t = window.top;
    final r = window.right;
    final b = window.bottom;

    // Top-left
    canvas.drawLine(Offset(l, t + length), Offset(l, t + 10), corner);
    canvas.drawLine(Offset(l + 10, t), Offset(l + length, t), corner);
    // Top-right
    canvas.drawLine(Offset(r - length, t), Offset(r - 10, t), corner);
    canvas.drawLine(Offset(r, t + 10), Offset(r, t + length), corner);
    // Bottom-left
    canvas.drawLine(Offset(l, b - length), Offset(l, b - 10), corner);
    canvas.drawLine(Offset(l + 10, b), Offset(l + length, b), corner);
    // Bottom-right
    canvas.drawLine(Offset(r - length, b), Offset(r - 10, b), corner);
    canvas.drawLine(Offset(r, b - 10), Offset(r, b - length), corner);
  }

  @override
  bool shouldRepaint(_ScanFramePainter old) =>
      old.window != window || old.frameColor != frameColor;
}
