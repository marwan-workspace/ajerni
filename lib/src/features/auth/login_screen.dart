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
import '../../data/models/app_user.dart';
import '../../data/repositories/connected_api.dart';

/// Reached from [WelcomeScreen] with the role the person already picked
/// there. Deliberately plain — no background art, no card, no role choice
/// here — just the sign-in form. With a backend configured it signs in with
/// email + password and only accepts an account of the chosen role; without
/// one it keeps the original mock behaviour.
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
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _connected => ref.read(authControllerProvider.notifier).isConnected;

  Future<void> _openSignUp() async {
    final email = await context.push<String>(
      '/signup',
      extra: _identifierController.text.trim(),
    );
    if (email != null && mounted) {
      _identifierController.text = email;
      _passwordController.clear();
    }
  }

  Future<void> _openForgotPassword() async {
    final email = await context.push<String>(
      '/forgot-password',
      extra: _identifierController.text.trim(),
    );
    if (email != null && mounted) {
      _identifierController.text = email;
      _passwordController.clear();
    }
  }

  Future<void> _continue() async {
    if (_connected) return _signIn();
    await ref.read(authControllerProvider.notifier).continueAsRole(widget.role);
    if (mounted) context.go('/entering');
  }

  Future<void> _signIn() async {
    if (_busy) return;
    final email = _identifierController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorKey = 'loginFieldsRequired');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    final auth = ref.read(authControllerProvider.notifier);
    String? errorKey;
    try {
      final outcome = await auth.signIn(email, password, role: widget.role);
      if (outcome == SignInOutcome.needsProfile && !await _createProfile()) {
        await auth.cancelSignIn();
      } else if (mounted) {
        final staff = ref.read(authControllerProvider).role == UserRole.admin;
        // Someone who was looking around goes on from the same page.
        final cameFromBrowsing = ref.read(guestBrowsingProvider) && context.canPop();
        if (!staff && cameFromBrowsing) {
          // Signing in refreshes the router; closing before that would reopen this page.
          await WidgetsBinding.instance.endOfFrame;
          if (mounted) context.pop();
        } else {
          context.go(staff ? '/admin' : '/entering');
        }
        return;
      }
    } on WrongAccountType {
      errorKey = 'loginWrongAccountStaff';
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
      _busy = false;
      _errorKey = errorKey;
    });
  }

  /// First sign-in of a new account: ask for the name the backend profile
  /// needs. Returns false if the person backs out.
  Future<bool> _createProfile() async {
    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CreateProfileDialog(),
    );
    if (name == null || !mounted) return false;
    try {
      await ref.read(authControllerProvider.notifier).provision(name);
      return true;
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'loginConnectionError');
      return false;
    }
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
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(child: AutofillGroup(child: _buildContent(context))),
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
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/welcome'),
                  icon: Icon(
                    Icons.arrow_back,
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: AjerniLogo(width: 96)),
              const SizedBox(height: 32),
              TextField(
                controller: _identifierController,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                decoration: InputDecoration(
                  labelText: context.t(
                    _connected ? 'emailLabel' : 'emailOrPhoneLabel',
                  ),
                  prefixIcon: const Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                enabled: !_busy,
                obscureText: _obscurePassword,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _continue(),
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
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextLinkButton(
                  label: context.t('forgotPassword'),
                  onPressed: !_connected
                      ? () => ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.t('signUpNotConnected'))),
                        )
                      : _openForgotPassword,
                ),
              ),
              if (_errorKey case final String key)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      context.t(key),
                      style: context.type.small.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              PrimaryButton(
                label: context.t(_busy ? 'signingIn' : 'logInButton'),
                onPressed: _busy ? null : _continue,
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
                      onPressed: _connected ? _openSignUp : _continue,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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

class _CreateProfileDialog extends StatefulWidget {
  const _CreateProfileDialog();

  @override
  State<_CreateProfileDialog> createState() => _CreateProfileDialogState();
}

class _CreateProfileDialogState extends State<_CreateProfileDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('createProfileTitle')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('createProfileBody'), style: context.type.small),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 150,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: context.t('fullNameLabel'),
              prefixIcon: const Icon(Icons.person_outline),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(context.t('createProfileButton')),
        ),
      ],
    );
  }
}
