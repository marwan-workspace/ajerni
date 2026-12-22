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

/// Awni's Verify-a-contract screen.
///
/// In connected mode (`connected: true`), checks the entered verification UUID
/// or QR verification link directly against the live backend
/// `GET /demo-agreement-verification/:id` endpoint and ONLY displays a verified
/// outcome when the server confirms HTTP 200 with a real 64-character SHA-256
/// integrity digest. Never fabricates a valid result client-side.
class VerifyContractCodeScreen extends ConsumerStatefulWidget {
  const VerifyContractCodeScreen({
    super.key,
    this.connected = false,
    this.initialCode,
    this.client,
  });

  final bool connected;
  final String? initialCode;
  final http.Client? client;

  @override
  ConsumerState<VerifyContractCodeScreen> createState() =>
      _VerifyContractCodeScreenState();
}

class _VerifyContractCodeScreenState
    extends ConsumerState<VerifyContractCodeScreen> {
  static final _uuidPattern = RegExp(
    r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
  );
  static final _sha256Pattern = RegExp(r'\b([0-9a-fA-F]{64})\b');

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

  String? _extractVerificationId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return _uuidPattern.firstMatch(trimmed)?.group(0);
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
    final id = _extractVerificationId(raw);
    final apiBase = ref.read(connectedApiUrlProvider).replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    if (id == null || apiBase.isEmpty) {
      setState(() {
        _valid = false;
        _verifiedDigest = null;
        _statusMessage = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _valid = null;
      _verifiedDigest = null;
      _statusMessage = null;
    });

    try {
      final uri = Uri.parse(
        '$apiBase/demo-agreement-verification/${Uri.encodeComponent(id)}',
      );
      final response = await (widget.client != null
              ? widget.client!.get(uri)
              : http.get(uri))
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (response.statusCode == 200) {
        final digest = _sha256Pattern.firstMatch(response.body)?.group(1);
        setState(() {
          _valid = digest != null;
          _verifiedDigest = digest;
          _statusMessage = null;
        });
      } else {
        setState(() {
          _valid = false;
          _verifiedDigest = null;
          _statusMessage = null;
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
                        Text('SHA-256', style: context.type.eyebrow),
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
                          context.t('verifyContractHint'),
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
