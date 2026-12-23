import 'dart:io';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import '../../data/repositories/agreement_verifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/models/deal.dart';
import '../../data/repositories/connected_api.dart';
import 'agreement_qr_scanner_screen.dart';

/// An issued code identifies a record. Only comparing the selected file
/// can establish whether the local PDF matches the issued copy.
class VerifyContractCodeScreen extends ConsumerStatefulWidget {
  const VerifyContractCodeScreen({
    super.key,
    this.connected = false,
    this.initialCode,
    this.client,
    this.pickPdf,
    this.scanQr,
    this.createScannerSession,
  });

  final bool connected;
  final String? initialCode;
  final http.Client? client;
  final Future<List<int>?> Function()? pickPdf;
  final Future<String?> Function()? scanQr;
  final QrScannerSession Function()? createScannerSession;

  @override
  ConsumerState<VerifyContractCodeScreen> createState() =>
      _VerifyContractCodeScreenState();
}

class _VerifyContractCodeScreenState
    extends ConsumerState<VerifyContractCodeScreen> {
  late final TextEditingController _controller;
  bool? _valid;
  bool _busy = false;
  String? _verifiedDigest;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialCode ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  AgreementVerifier get _verifier => widget.client == null
      ? ref.read(agreementVerifierProvider)
      : AgreementVerifier(
          ConnectedApi(ref.read(connectedApiUrlProvider), widget.client!),
        );

  Future<List<int>?> _pickPdf() async {
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(
        fileExtensionsFilter: ['pdf'],
        mimeTypesFilter: ['application/pdf'],
        localOnly: true,
      ),
    );
    if (path == null) return null;
    return File(path)
        .openRead(0, AgreementVerifier.maxBytes + 1)
        .fold<List<int>>([], (bytes, chunk) => bytes..addAll(chunk));
  }

  Future<void> _compare() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _valid = true;
      _statusMessage = context.t('issuedReference');
    });
    try {
      final bytes = await (widget.pickPdf ?? _pickPdf)();
      if (!mounted || bytes == null) return;
      final matches = AgreementVerifier.matchesDigest(bytes, _verifiedDigest!);
      setState(() {
        _valid = matches;
        _statusMessage = context.t(
          matches ? 'issuedPdfMatches' : 'issuedPdfMismatch',
        );
      });
    } on Exception {
      if (mounted) {
        setState(() {
          _valid = false;
          _statusMessage = context.t('issuedPdfError');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanQr() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final verifier = _verifier;
    final navigator = Navigator.of(context);
    final scanned = widget.scanQr != null
        ? await widget.scanQr!()
        : await navigator.push<String>(
            MaterialPageRoute<String>(
              builder: (_) => AgreementQrScannerScreen(
                createSession: widget.createScannerSession,
                isSupportedCode: (raw) => widget.connected
                    ? verifier.documentId(raw) != null
                    : raw.trim().isNotEmpty,
              ),
            ),
          );
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    setState(() {
      _controller.text = scanned.trim();
      _valid = null;
      _verifiedDigest = null;
      _statusMessage = null;
    });
    await _verify();
  }

  Future<void> _verify() async {
    if (_busy) return;
    if (!widget.connected) {
      final deal = ref.read(dealControllerProvider);
      final code = _controller.text.trim();
      setState(() {
        _valid =
            deal != null &&
            deal.stage == DealStage.signed &&
            deal.verificationCode == code;
        _verifiedDigest = null;
        _statusMessage = null;
      });
      return;
    }

    final raw = _controller.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _valid = null;
      _verifiedDigest = null;
      _statusMessage = null;
    });

    try {
      final digest = await _verifier.issuedDigest(raw);
      if (!mounted) return;
      setState(() {
        _valid = digest != null;
        _verifiedDigest = digest;
        _statusMessage = context.t(
          digest == null ? 'unknownReference' : 'issuedReference',
        );
      });
    } on FormatException {
      if (mounted) {
        setState(() {
          _valid = false;
          _statusMessage = context.t('unknownReference');
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _valid = false;
        _verifiedDigest = null;
        _statusMessage = context.t('loginConnectionError');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final badgeBg = dark ? colors.primaryContainer : AppColors.badgeGreenBg;
    final badgeFg = dark ? colors.onPrimaryContainer : AppColors.badgeGreenText;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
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
                  decoration: BoxDecoration(
                    color: badgeBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.verified_outlined,
                    size: 40,
                    color: badgeFg,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                context.t('verifyContractSubtitle'),
                style: context.type.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                key: const ValueKey('verify-scan-qr-button'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppDimens.buttonHeight),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: Text(context.t('verifyScanQrButton')),
                onPressed: _busy ? null : _scanQr,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Divider(color: colors.outlineVariant)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      context.t('verifyOrEnterManually'),
                      style: context.type.small,
                    ),
                  ),
                  Expanded(child: Divider(color: colors.outlineVariant)),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                enabled: !_busy,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: context.t('enterCodeHint'),
                  prefixIcon: const Icon(Icons.qr_code_outlined),
                ),
                onChanged: (_) => setState(() {
                  _valid = null;
                  _verifiedDigest = null;
                  _statusMessage = null;
                }),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: context.t('verifyButton'),
                onPressed: _busy ? null : _verify,
              ),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: LinearProgressIndicator(
                    color: dark ? colors.primary : AppColors.green,
                  ),
                ),
              const SizedBox(height: 20),
              if (_valid != null)
                InfoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _valid! ? Icons.verified : Icons.error_outline,
                            color: _valid! ? badgeFg : colors.error,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _statusMessage ??
                                  (_valid!
                                      ? context.t('contractValid')
                                      : context.t('contractInvalid')),
                              style: context.type.body,
                            ),
                          ),
                        ],
                      ),
                      if (_verifiedDigest case final String sha) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _compare,
                          icon: const Icon(Icons.picture_as_pdf_outlined),
                          label: Text(context.t('compareIssuedPdf')),
                        ),
                        Text(
                          context.t('verifyFingerprintLabel'),
                          style: context.type.eyebrow,
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          sha,
                          textDirection: TextDirection.ltr,
                          style: context.type.small.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.t(
                            widget.connected
                                ? 'issuedCodeHint'
                                : 'verifyContractHint',
                          ),
                          style: context.type.small,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
