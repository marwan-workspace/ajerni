import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _loading = false;
  bool _obscurePassword = true;

  Future<void> _signIn() async {
    if (_loading) return;
    if (_emailController.text.trim().isEmpty || _passwordController.text.isEmpty) {
      setState(() => _error = context.t('loginFieldsRequired'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = ref.read(authControllerProvider.notifier);
    String? errorKey;
    try {
      final ok = await auth.signInAdmin(
        _emailController.text,
        _passwordController.text,
      );
      if (!ok) {
        errorKey = auth.isConnected ? 'loginNotStaff' : 'invalidCredentials';
      }
    } on ConnectedApiException catch (error) {
      errorKey = switch (error.status) {
        400 || 401 => 'invalidCredentials',
        429 => 'loginTryLater',
        _ => 'loginConnectionError',
      };
    } catch (_) {
      errorKey = 'loginConnectionError';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = errorKey == null ? null : context.t(errorKey);
    });
    if (errorKey == null) context.go('/admin');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('adminLoginTitle')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          child: AutofillGroup(child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                    color: AppColors.badgeAmberBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 40,
                    color: AppColors.badgeAmberText,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                context.t('adminLoginSubtitle'),
                style: context.type.small,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: InputDecoration(
                  labelText: context.t('emailLabel'),
                  prefixIcon: const Icon(Icons.alternate_email),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _signIn(),
                decoration: InputDecoration(
                  labelText: context.t('passwordLabel'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: context.t(_obscurePassword ? 'showPassword' : 'hidePassword'),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: context.type.small.copyWith(color: AppColors.error),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                label: _loading
                    ? context.t('signingIn')
                    : context.t('signInButton'),
                onPressed: _loading ? null : _signIn,
              ),
              const SizedBox(height: 12),
              Center(
                child: TextLinkButton(
                  label: context.t('backToLogin'),
                  onPressed: () => context.pop(),
                ),
              ),
            ],
          )),
        ),
      ),
    );
  }
}
