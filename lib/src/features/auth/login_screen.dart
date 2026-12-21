import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../data/mock/dev_admin_credentials.dart';
import '../../data/models/app_user.dart';

/// Reached from [WelcomeScreen] with the role the person already picked
/// there. Deliberately plain — no background art, no card, no role choice
/// here — just the sign-in form. Mock-only: every path here accepts
/// anything and never touches a backend (handoff section 17).
class LoginScreen extends ConsumerStatefulWidget {
  final UserRole role;
  const LoginScreen({super.key, required this.role});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    await ref.read(authControllerProvider.notifier).continueAsRole(widget.role);
    if (mounted) context.go('/entering');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.card,
      body: SafeArea(
        child: Stack(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(child: _buildContent(context)),
                  ),
                );
              },
            ),
            PositionedDirectional(
              top: 4,
              start: 12,
              child: Semantics(
                button: true,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                child: IconButton(
                  onPressed: () => context.canPop() ? context.pop() : context.go('/welcome'),
                  icon: Icon(
                    Directionality.of(context) == TextDirection.rtl ? Icons.arrow_forward : Icons.arrow_back,
                    color: AppColors.textMain,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: AjerniLogo(width: 96)),
              const SizedBox(height: 32),
              TextField(
                controller: _identifierController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: context.t('emailOrPhoneLabel'),
                  prefixIcon: const Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: context.t('passwordLabel'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextLinkButton(
                  label: context.t('forgotPassword'),
                  onPressed: () =>
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Password reset is a placeholder in this build.',
                          ),
                        ),
                      ),
                ),
              ),
              const SizedBox(height: 6),
              PrimaryButton(
                label: context.t('logInButton'),
                onPressed: _continue,
              ),
              const SizedBox(height: 14),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.t('noAccountPrompt'),
                      style: context.type.small,
                    ),
                    TextLinkButton(
                      label: context.t('signUpLink'),
                      onPressed: _continue,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (kDevAdminEnabled)
                Center(
                  child: TextLinkButton(
                    label: context.t('adminSignIn'),
                    onPressed: () => context.push('/admin-login'),
                  ),
                ),
            ],
          ),
        ),
        const Spacer(),
      ],
    );
  }
}
