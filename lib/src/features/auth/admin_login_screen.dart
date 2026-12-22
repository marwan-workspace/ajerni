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

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen>
    with WidgetsBindingObserver {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _loading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      setState(() => _obscurePassword = true);
    }
  }

  Future<void> _signIn() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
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
      final ok = await auth.signInAdmin(email, password);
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
    _passwordController.clear();
    setState(() {
      _loading = false;
      _error = errorKey == null ? null : context.t(errorKey);
    });
    if (errorKey == null) {
      context.go(auth.isConnected ? '/browse/account/admin' : '/admin');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return PopScope(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: dark ? context.surfaces.page : AppColors.sand,
        appBar: GlassAppBar(title: context.t('adminLoginTitle')),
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
                      color: dark
                          ? colors.primaryContainer
                          : AppColors.badgeAmberBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 40,
                      color: dark
                          ? colors.onPrimaryContainer
                          : AppColors.badgeAmberText,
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
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.t('emailLabel'),
                    prefixIcon: const Icon(Icons.alternate_email),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  enabled: !_loading,
                  obscureText: _obscurePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _signIn(),
                  decoration: InputDecoration(
                    labelText: context.t('passwordLabel'),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: context.t(
                        _obscurePassword
                            ? 'accountRevealPassword'
                            : 'accountMaskPassword',
                      ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: _loading
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: context.type.small.copyWith(color: colors.error),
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
                    onPressed: _loading
                        ? null
                        : () => context.canPop()
                              ? context.pop()
                              : context.go('/welcome'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
