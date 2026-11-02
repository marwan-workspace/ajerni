import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/deal.dart';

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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _verify() {
    final deal = ref.read(dealControllerProvider);
    final code = _controller.text.trim();
    setState(() {
      _valid = deal != null && deal.stage == DealStage.signed && deal.verificationCode == code;
    });
  }

  @override
  Widget build(BuildContext context) {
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
                onChanged: (_) => setState(() => _valid = null),
              ),
              const SizedBox(height: 18),
              PrimaryButton(label: context.t('verifyButton'), onPressed: _verify),
              const SizedBox(height: 20),
              if (_valid != null)
                InfoCard(
                  child: Row(
                    children: [
                      Icon(_valid! ? Icons.verified : Icons.error_outline, color: _valid! ? AppColors.badgeGreenText : AppColors.error),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _valid! ? context.t('contractValid') : context.t('contractInvalid'),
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
                      Expanded(child: Text(context.t('verifyContractHint'), style: context.type.small)),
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
