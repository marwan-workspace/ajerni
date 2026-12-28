import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/localized_numbers.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/lease_terms_fields.dart';
import '../../data/repositories/contract_review_repository.dart';
import 'contract_actions.dart';

/// Signs one approved contract version with a six-digit code. The signature
/// is simulated and never legally binding.
class ConnectedSignScreen extends ConsumerStatefulWidget {
  final String contractId;
  final String versionId;
  final String digest;
  const ConnectedSignScreen({super.key, required this.contractId, required this.versionId, required this.digest});

  @override
  ConsumerState<ConnectedSignScreen> createState() => _ConnectedSignScreenState();
}

class _ConnectedSignScreenState extends ConsumerState<ConnectedSignScreen> {
  final _code = TextEditingController();
  String? _challenge;
  String? _error;
  bool _consent = false;
  bool _busy = false;

  ContractReviewRepository get _repository => ref.read(contractReviewRepositoryProvider);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !_consent) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.connected(action);
    } catch (error) {
      if (mounted) setState(() => _error = signingErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() => _run(() async {
    final challenge = await _repository.requestSimulatedCode(widget.contractId, widget.versionId, widget.digest);
    if (!mounted) return;
    setState(() {
      _challenge = challenge;
      _code.clear();
    });
  });

  Future<void> _confirm() => _run(() async {
    await _repository.confirmSimulatedSignature(
      widget.contractId,
      widget.versionId,
      widget.digest,
      _challenge!,
      _code.text,
    );
    ref.invalidate(signingStatusProvider);
    if (mounted) context.pop();
  });

  @override
  Widget build(BuildContext context) {
    final contract = ref.watch(rentalContractProvider(widget.contractId)).valueOrNull;
    final version = contract?.versions.where((item) => item.id == widget.versionId).firstOrNull;
    final asked = _challenge != null;
    return JourneyPage(
      header: JourneyHeader(
        title: context.t('signContractTitle'),
        eyebrow: context.t('signStep'),
        heroTitle: context.t(asked ? 'confirmCodeTitle' : 'simulatedSigningTitle'),
        subtitle: context.t(asked ? 'simulatedSigningInbox' : 'simulatedSigningIntro'),
        totalSteps: 4,
        currentStep: 3,
      ),
      // Errors sit with the buttons, in view however far the page is scrolled.
      action: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) ...[ErrorNote(_error!), const SizedBox(height: 12)],
        if (_busy) const BusyBar(),
        Row(
        children: [
          Expanded(
            child: SecondaryButton(label: context.t('backToContract'), onPressed: _busy ? null : () => context.pop()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: asked
                ? PrimaryButton(
                    label: context.t('signContractButton'),
                    onPressed: _busy || !_consent || _code.text.length != 6 ? null : _confirm,
                  )
                : PrimaryButton(
                    label: context.t('simulatedSigningRequest'),
                    onPressed: _busy || !_consent ? null : _request,
                  ),
          ),
        ],
      )]),
      children: [
        if (version != null)
          InfoCard(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.badgeGreenBg, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.description_outlined, color: AppColors.badgeGreenText),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('youAreSigning'), style: context.type.small),
                      Text(
                        context.t('contractVersion', {'version': version.number}),
                        style: context.type.cardTitleMedium,
                      ),
                      Text(
                        '${formatJod(context, version.monthlyRent)} ${context.t('perMonth')} · '
                        '${leaseLength(context, version.startsOn, version.endsOn)}',
                        style: context.type.small,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 22),
        if (asked) ...[
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('enterYourCode'), style: context.type.cardTitleMedium),
                const SizedBox(height: 14),
                CodeBoxes(controller: _code, enabled: !_busy, onChanged: () => setState(() => _error = null)),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextLinkButton(
                    label: context.t('simulatedSigningResend'),
                    onPressed: _busy || !_consent ? null : _request,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 18, color: AppColors.green),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('whatSigningDoes'), style: context.type.cardTitleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(context.t('signatureEffect'), style: context.type.small),
            ],
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _busy ? null : () => setState(() => _consent = !_consent),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(value: _consent, onChanged: _busy ? null : (v) => setState(() => _consent = v ?? false)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(context.t('simulatedSigningConsent'), style: context.type.body),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Six boxes drawn over one text field, so pasting and keyboard code
/// suggestions fill every digit. Always left to right.
class CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;
  const CodeBoxes({super.key, required this.controller, required this.onChanged, this.enabled = true});

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      alignment: Alignment.center,
      children: [
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            TextInputFormatter.withFunction((_, next) => next.copyWith(text: normalizeDigits(next.text))),
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) => onChanged(),
          showCursor: false,
          enableInteractiveSelection: false,
          style: const TextStyle(color: Colors.transparent),
          decoration: const InputDecoration(
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            constraints: BoxConstraints(minHeight: 56),
          ),
        ),
        IgnorePointer(
          child: ExcludeSemantics(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 6; i++)
                    Flexible(child: Container(
                      width: AppDimens.iconButtonSize,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
                        border: Border.all(
                          color: i == controller.text.length ? AppColors.green : AppColors.border,
                          width: i == controller.text.length ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        i < controller.text.length ? controller.text[i] : '',
                        style: context.type.cardTitle.copyWith(fontSize: 22),
                      ),
                    )),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
