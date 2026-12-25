import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';

/// Reads the QR code printed on an Ajerni agreement and returns its text.
/// Codes that aren't an Ajerni reference are refused and links never open.
class QrScannerScreen extends StatefulWidget {
  final bool Function(String code) accepts;
  const QrScannerScreen({super.key, required this.accepts});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;
  bool _refused = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture capture) {
    if (_done || !mounted) return;
    final code = capture.barcodes.map((item) => item.rawValue?.trim() ?? '').where((v) => v.isNotEmpty).firstOrNull;
    if (code == null) return;
    if (!widget.accepts(code)) {
      if (!_refused) setState(() => _refused = true);
      return;
    }
    _done = true;
    Navigator.pop(context, code);
  }

  Widget _problem(BuildContext context, MobileScannerException error) {
    final kind = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => 'Permission',
      MobileScannerErrorCode.unsupported => 'Unavailable',
      _ => 'Error',
    };
    return ColoredBox(
      color: AppColors.sand,
      child: Center(
        child: EmptyState(
          icon: Icons.no_photography_outlined,
          title: context.t('qrScanner${kind}Title'),
          body: context.t('qrScanner${kind}Body'),
          action: kind == 'Unavailable'
              ? null
              : SecondaryButton(label: context.t('qrScannerRetry'), expand: false, onPressed: () => _camera.start()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(
      title: context.t('qrScannerTitle'),
      actions: [
        ValueListenableBuilder(
          valueListenable: _camera,
          builder: (context, state, _) {
            if (state.torchState == TorchState.unavailable) return const SizedBox.shrink();
            final on = state.torchState == TorchState.on;
            return IconButton(
              tooltip: context.t(on ? 'qrScannerTorchOff' : 'qrScannerTorchOn'),
              onPressed: _camera.toggleTorch,
              icon: Icon(on ? Icons.flash_on : Icons.flash_off),
            );
          },
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(controller: _camera, onDetect: _found, errorBuilder: _problem),
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 230,
                          height: 230,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 3),
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 12),
            child: Text(
              context.t(_refused ? 'qrScannerInvalidCode' : 'qrScannerInstruction'),
              textAlign: TextAlign.center,
              style: TextStyle(color: _refused ? AppColors.error : AppColors.textBody),
            ),
          ),
          TextLinkButton(label: context.t('qrScannerEnterManually'), onPressed: () => Navigator.pop(context)),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}
