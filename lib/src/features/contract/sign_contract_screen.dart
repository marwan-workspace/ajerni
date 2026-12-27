import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/sticky_action_bar.dart';

class SignContractScreen extends ConsumerStatefulWidget {
  const SignContractScreen({super.key});

  @override
  ConsumerState<SignContractScreen> createState() => _SignContractScreenState();
}

class _SignContractScreenState extends ConsumerState<SignContractScreen> {
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  int _secondsLeft = 42;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 42);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _submit() {
    if (_code.length != 6) {
      setState(() => _error = context.t('incorrectCode'));
      return;
    }
    ref.read(dealControllerProvider.notifier).signContract();
    context.push('/signed');
  }

  @override
  Widget build(BuildContext context) {
    final deal = ref.watch(dealControllerProvider);
    if (deal == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: EmptyState(icon: Icons.description_outlined, title: context.t('noOffers'))),
      );
    }
    final listing = deal.listing;
    final isAr = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 150),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JourneyHeader(
                  title: context.t('signContractTitle'),
                  eyebrow: context.t('signStep'),
                  heroTitle: context.t('confirmCodeTitle'),
                  subtitle: context.t('codeSentTo', {'phone': ltr('+962 7•• ••• 482')}),
                  totalSteps: 4,
                  currentStep: 3,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                                  Text(listing.title(isAr), style: context.type.cardTitleMedium),
                                  Text(
                                    '${deal.agreedRent} ${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')} · ${context.count('months', deal.leaseDurationMonths)}',
                                    style: context.type.small,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      InfoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('enterYourCode'), style: context.type.cardTitleMedium),
                            const SizedBox(height: 14),
                            // Digits read left to right in Arabic too; without
                            // this the code would fill in backwards.
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: List.generate(6, (i) => Flexible(child: _CodeBox(
                                      index: i,
                                      controller: _controllers[i],
                                      focusNode: _focusNodes[i],
                                      onChanged: (value) {
                                        setState(() => _error = null);
                                        if (value.isNotEmpty && i < 5) {
                                          _focusNodes[i + 1].requestFocus();
                                        }
                                        if (value.isEmpty && i > 0) {
                                          _focusNodes[i - 1].requestFocus();
                                        }
                                      },
                                    ))),
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 10),
                              Semantics(
                                liveRegion: true,
                                child: Text(_error!, style: context.type.small.copyWith(color: AppColors.error)),
                              ),
                            ],
                            const SizedBox(height: 14),
                            SpacedLine(
                              children: [
                                Text(
                                  _secondsLeft > 0
                                      ? context.t('resendIn', {'time': ltr('0:${_secondsLeft.toString().padLeft(2, '0')}')})
                                      : '',
                                  style: context.type.small,
                                ),
                                TextLinkButton(
                                  label: context.t('changeNumber'),
                                  onPressed: _secondsLeft == 0 ? _startTimer : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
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
                            Text(context.t('whatSigningDoesBody'), style: context.type.small),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Expanded(child: Text(context.t('wrongCodeNote'), style: context.type.small)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const StatusBarCover(),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: StickyActionBar(
              child: Row(
                children: [
                  Expanded(child: SecondaryButton(label: context.t('backToContract'), onPressed: () => context.pop())),
                  const SizedBox(width: 12),
                  Expanded(child: PrimaryButton(label: context.t('signContractButton'), onPressed: _submit)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  final int index;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  const _CodeBox({required this.index, required this.controller, required this.focusNode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: SizedBox(
        width: AppDimens.iconButtonSize,
        height: 56,
        child: MergeSemantics(
          child: Semantics(
            label: '${context.t('enterYourCode')} ${index + 1}/6',
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              textInputAction: index < 5 ? TextInputAction.next : TextInputAction.done,
              // Clears the floating action bar when the keyboard is open.
              scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 150),
              maxLength: 1,
              style: context.type.cardTitle.copyWith(fontSize: 22),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                counterText: '',
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
