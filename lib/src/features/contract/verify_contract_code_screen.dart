import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/deal.dart';
import '../../data/repositories/agreement_verifier.dart';
import 'contract_actions.dart' show canSaveFiles;
import 'qr_scanner_screen.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language.
class VerifyContractCodeScreen extends ConsumerStatefulWidget {
  const VerifyContractCodeScreen({super.key});

  @override
  ConsumerState<VerifyContractCodeScreen> createState() => _VerifyContractCodeScreenState();
}

class _VerifyContractCodeScreenState extends ConsumerState<VerifyContractCodeScreen> {
  final _controller = TextEditingController();
  bool? _valid;
  bool _busy = false;
  String? _digest;
  String? _message;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Asks the backend for the issued fingerprint; nothing private is sent.
  Future<void> _verifyIssued() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _valid = null;
      _digest = null;
    });
    try {
      final digest = await ref.read(agreementVerifierProvider).issuedDigest(_controller.text);
      if (!mounted) return;
      setState(() {
        _digest = digest;
        _valid = digest != null;
        _message = digest != null ? 'issuedReference' : 'contractInvalid';
      });
    } on FormatException {
      if (mounted) _fail('contractInvalid');
    } catch (_) {
      if (mounted) _fail('connectedAccountError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fail(String message) => setState(() {
    _valid = false;
    _message = message;
  });

  Future<void> _scan() async {
    final verifier = ref.read(agreementVerifierProvider);
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => QrScannerScreen(accepts: (text) => verifier.documentId(text) != null)),
    );
    if (code == null || !mounted) return;
    _controller.text = code;
    await _verifyIssued();
  }

  /// Compares a PDF on this phone with the issued fingerprint, locally.
  Future<void> _comparePdf() async {
    final digest = _digest;
    if (digest == null) return;
    try {
      final path = await FlutterFileDialog.pickFile(
        params: const OpenFileDialogParams(
          fileExtensionsFilter: ['pdf'],
          mimeTypesFilter: ['application/pdf'],
          localOnly: true,
        ),
      );
      if (path == null) return;
      final file = File(path);
      if (await file.length() > AgreementVerifier.maxBytes) throw const FormatException('PDF too large');
      final matches = AgreementVerifier.matchesDigest(await file.readAsBytes(), digest);
      if (!mounted) return;
      setState(() {
        _valid = matches;
        _message = matches ? 'issuedPdfMatches' : 'issuedPdfMismatch';
      });
    } catch (_) {
      if (mounted) _fail('issuedPdfError');
    }
  }

  void _verify() {
    if (ref.isConnected) {
      _verifyIssued();
      return;
    }
    final deal = ref.read(dealControllerProvider);
    final code = _controller.text.trim();
    setState(() {
      _valid = deal != null && deal.stage == DealStage.signed && deal.verificationCode == code;
    });
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.isConnected;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('verifyContractTitle')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(color: AppColors.badgeGreenBg, shape: BoxShape.circle),
                  child: const Icon(Icons.verified_outlined, size: 40, color: AppColors.badgeGreenText),
                ),
              ),
              const SizedBox(height: 20),
              Text(context.t('verifyContractSubtitle'), style: context.type.body, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              TextField(
                controller: _controller,
                decoration: InputDecoration(
                  labelText: context.t('enterCodeHint'),
                  prefixIcon: const Icon(Icons.qr_code_outlined),
                ),
                onChanged: (_) => setState(() {
                  _valid = null;
                  _digest = null;
                }),
              ),
              const SizedBox(height: 18),
              PrimaryButton(label: context.t('verifyButton'), onPressed: _busy ? null : _verify),
              if (connected && canSaveFiles) ...[
                const SizedBox(height: 12),
                SecondaryButton(label: context.t('verifyScanQrButton'), onPressed: _busy ? null : _scan),
              ],
              const SizedBox(height: 20),
              if (_valid != null)
                InfoCard(
                  child: Row(
                    children: [
                      Icon(_valid! ? Icons.verified : Icons.error_outline, color: _valid! ? AppColors.badgeGreenText : AppColors.error),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.t(connected ? _message! : (_valid! ? 'contractValid' : 'contractInvalid')),
                          style: context.type.body,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18, color: AppColors.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.t(connected ? 'issuedCodeHint' : 'verifyContractHint'),
                          style: context.type.small,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_digest != null && canSaveFiles) ...[
                const SizedBox(height: 14),
                SecondaryButton(label: context.t('verifyChoosePdf'), onPressed: _comparePdf),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
