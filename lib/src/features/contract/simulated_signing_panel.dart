import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/l10n/localized_numbers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../auth/connected_account_screen.dart';
import 'verify_contract_code_screen.dart';

const simulatedSigningEnabled =
    kDebugMode && bool.fromEnvironment('AJERNI_DEMO_SIGNING');

class SimulatedSigningPanel extends ConsumerStatefulWidget {
  const SimulatedSigningPanel({
    super.key,
    required this.contract,
    required this.version,
    required this.digest,
    required this.actor,
    this.number,
    this.rent,
    this.canSign = true,
    this.onActivated,
  });

  final String contract;
  final String version;
  final String digest;
  final String actor;
  final int? number;
  final String? rent;
  final bool canSign;
  final VoidCallback? onActivated;

  @override
  ConsumerState<SimulatedSigningPanel> createState() => _SimulatedSigningPanelState();
}

class _SimulatedSigningPanelState extends ConsumerState<SimulatedSigningPanel> {
  final _code = TextEditingController();
  SimulatedSigningStatus? _status;
  String? _challenge;
  String? _error;
  bool _consent = false;
  bool _busy = false;

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function(ContractReviewRepository repository) action, {
    String? missingMessage,
  }) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(contractReviewRepositoryProvider);
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => action(repository));
    } catch (error) {
      if (mounted && _sameActor) {
        setState(
          () => _error = switch (error) {
            ConnectedApiException(status: 429) => 'simulatedSigningSlowDown',
            ConnectedApiException(status: 400) => 'simulatedSigningInvalidCode',
            ConnectedApiException(status: 409) => 'simulatedSigningChanged',
            ConnectedApiException(status: 404) =>
              missingMessage ?? 'simulatedSigningError',
            _ => 'simulatedSigningError',
          },
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run((repo) async {
    final status = await repo.simulatedSigningStatus(
      widget.contract,
      widget.version,
    );
    if (mounted && _sameActor) setState(() => _status = status);
  });

  Future<void> _request() => _run((repo) async {
    final challenge = await repo.requestSimulatedCode(
      widget.contract,
      widget.version,
      widget.digest,
    );
    if (mounted && _sameActor) {
      setState(() {
        _challenge = challenge;
        _code.clear();
      });
    }
  });

  Future<void> _confirm() {
    final challenge = _challenge;
    if (!_consent || challenge == null || _code.text.length != 6) {
      return Future.value();
    }
    return _run((repo) async {
      final status = await repo.confirmSimulatedSignature(
        widget.contract,
        widget.version,
        widget.digest,
        challenge,
        _code.text,
      );
      if (mounted && _sameActor) {
        setState(() {
          _status = status;
          _challenge = null;
          _consent = false;
          _code.clear();
        });
      }
    });
  }

  Future<void> _activate() => _run((repo) async {
    try {
      await repo.activateSimulatedTenancy(
        widget.contract,
        widget.version,
        widget.digest,
      );
      if (mounted && _sameActor) widget.onActivated?.call();
    } on ConnectedApiException catch (error) {
      if (error.status != 409) rethrow;
      if (mounted && _sameActor) {
        setState(() => _error = 'simulatedActivateConflict');
      }
    }
  });

  Future<void> _savePdf() => _run((repo) async {
    final issued = widget.canSign
        ? await repo.issueSimulatedPdf(
            widget.contract,
            widget.version,
            widget.digest,
          )
        : null;
    if (!mounted || !_sameActor) return;
    final bytes = await repo.downloadSimulatedPdf(
      widget.contract,
      widget.version,
      expectedPdfSha256: issued?.sha256,
    );
    if (!mounted || !_sameActor) return;
    final result = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        data: bytes,
        fileName: 'ajerni-agreement.pdf',
        mimeTypesFilter: ['application/pdf'],
        localOnly: true,
      ),
    );
    if (result != null && mounted && _sameActor) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.t('simulatedDocumentSaved'))));
    }
  }, missingMessage: 'simulatedDocumentUnavailable');

  Widget _challengeView(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    void back() => setState(() {
      _challenge = null;
      _error = null;
      _code.clear();
    });
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JourneyHeader(
          title: context.t('signContractTitle'),
          eyebrow: context.t('signStep'),
          heroTitle: context.t('confirmCodeTitle'),
          subtitle: context.t('simulatedSigningInbox'),
          totalSteps: 4,
          currentStep: 3,
          onBack: () {
            if (!_busy) back();
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoCard(
                child: Row(
                  children: [
                    Icon(Icons.description_outlined, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('youAreSigning'),
                            style: type.bodySmall,
                          ),
                          Text(
                            widget.number == null
                                ? context.t('signContractTitle')
                                : context.t('signatureSummary', {
                                    'number': '${widget.number}',
                                  }),
                            style: type.titleMedium,
                          ),
                          if (widget.rent case final String rent)
                            Text(
                              "${context.t('monthlyRent')} · ${context.t('listingCompareJod', {'amount': rent})}",
                              style: type.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(context.t('simulatedSigningCode'), style: type.titleMedium),
                    const SizedBox(height: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          TextField(
                            controller: _code,
                            enabled: !_busy,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [
                              TextInputFormatter.withFunction(
                                (old, next) => next.copyWith(
                                  text: normalizeDigits(next.text),
                                ),
                              ),
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onChanged: (_) => setState(() => _error = null),
                            style: const TextStyle(color: Colors.transparent),
                            showCursor: false,
                            decoration:
                                InputDecoration.collapsed(
                                  hintText: null,
                                ).copyWith(
                                  border: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  filled: false,
                                  constraints: const BoxConstraints(
                                    minHeight: 56,
                                  ),
                                ),
                          ),
                          IgnorePointer(
                            child: ExcludeSemantics(
                              child: Row(
                                children: List.generate(
                                  6,
                                  (i) => Expanded(
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 54,
                                      ),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.surface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: i == _code.text.length
                                              ? colors.primary
                                              : colors.outlineVariant,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        i < _code.text.length
                                            ? _code.text[i]
                                            : '',
                                        style: type.titleLarge,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null)
                      Text(
                        context.t(_error!),
                        style: TextStyle(color: colors.error),
                      ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _busy || !_consent ? null : _request,
                        child: Text(context.t('simulatedSigningResend')),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.shield_outlined, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.t('whatSigningDoes'),
                            style: type.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(context.t('signatureEffect')),
                  ],
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(context.t('simulatedSigningConsent')),
                value: _consent,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _consent = v ?? false),
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : back,
                    child: Text(context.t('backToContract')),
                  ),
                  FilledButton(
                    onPressed: !_consent || _busy || _code.text.length != 6
                        ? null
                        : _confirm,
                    child: Text(context.t('simulatedSigningConfirm')),
                  ),
                ],
              ),
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, limits) => limits.hasBoundedHeight
          ? SingleChildScrollView(child: content)
          : content,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_challenge != null && widget.canSign && _status?.yours == false) {
      return _challengeView(context);
    }
    final status = _status;
    final supportsSave =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return ConnectedSurface(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('simulatedSigningTitle'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (status != null && status.yours && status.other) ...[
              const SizedBox(height: 16),
              Icon(
                Icons.check_circle_rounded,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                context.t('allSetTitle'),
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .extension<AppTypography>()
                    ?.styles
                    .hero
                    .copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
              const SizedBox(height: 8),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_error case final String error) Text(context.t(error)),
            if (!_busy && (status == null || (status.yours && !status.other)))
              TextButton(
                onPressed: _load,
                child: Text(context.t('simulatedSigningRefresh')),
              ),
            if (status != null) ...[
              Text(
                context.t(
                  status.yours && status.other
                      ? 'simulatedSigningBoth'
                      : status.yours
                      ? 'simulatedSigningYours'
                      : 'simulatedSigningIntro',
                ),
              ),
              if (status.yours && status.other && supportsSave)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _savePdf,
                  icon: const Icon(Icons.download_outlined),
                  label: Text(context.t('simulatedDocumentSave')),
                ),
              if (status.yours && status.other)
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const VerifyContractCodeScreen(connected: true),
                          ),
                        ),
                  icon: const Icon(Icons.verified_outlined),
                  label: Text(context.t('verifyAContract')),
                ),
              if (status.yours &&
                  status.other &&
                  widget.onActivated != null) ...[
                Text(context.t('simulatedActivateNotice')),
                FilledButton(
                  onPressed: _busy ? null : _activate,
                  child: Text(context.t('simulatedActivate')),
                ),
              ],
              if (!status.yours && widget.canSign) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(context.t('simulatedSigningConsent')),
                  value: _consent,
                  onChanged: _busy
                      ? null
                      : (checked) =>
                            setState(() => _consent = checked ?? false),
                ),
                OutlinedButton(
                  onPressed: !_consent || _busy ? null : _request,
                  child: Text(context.t('simulatedSigningRequest')),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
