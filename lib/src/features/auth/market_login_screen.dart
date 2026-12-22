import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../data/repositories/email_codes_repository.dart';
import 'connected_account_screen.dart';
import 'connected_email_codes_screen.dart';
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
class MarketLoginScreen extends ConsumerStatefulWidget {
  final UserRole role;
  const MarketLoginScreen({super.key, required this.role});

  @override
  ConsumerState<MarketLoginScreen> createState() => _MarketLoginScreenState();
}

class _MarketLoginScreenState extends ConsumerState<MarketLoginScreen> with WidgetsBindingObserver {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _busy = false;
  String? _errorKey;

  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if(state != AppLifecycleState.resumed && mounted) setState(()=> _obscurePassword=true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _connected => ref.read(authControllerProvider.notifier).isConnected;

  Future<void> _openCodes(bool recovery) async {
    _passwordController.clear();
    setState(() => _obscurePassword = true);
    TextInput.finishAutofillContext(shouldSave: false);
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => ConnectedEmailCodesScreen(
        recovery: recovery, initialEmail: _identifierController.text.trim(),
      )),
    );
    if (email != null && mounted) {
      _identifierController.text = email;
      _passwordController.clear();
      setState(() => _errorKey = null);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(context.t('emailCodesSignInReady'))),
        );
    }
  }

  Future<void> _continue() => _signIn();

  Future<void> _signIn() async {
    if (_busy || !_connected) return;
    final email = _identifierController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorKey = 'loginFieldsRequired');
      return;
    }
    if (!email.contains('@') || email.length > 254) {
      setState(() => _errorKey = 'emailInvalid');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errorKey = null;
      _obscurePassword = true;
    });
    final account = ref.read(connectedAccountProvider.notifier);
    final auth = ref.read(authControllerProvider.notifier);
    String? errorKey;
    try {
      await account.signIn(email, password);
      final profile = ref.read(connectedAccountProvider)?.profile;
      if (profile == null) {
        final created = await _createProfile();
        if (!created) {
          await account.signOut();
        } else if (mounted) {
          TextInput.finishAutofillContext();
          context.go('/entering');
          return;
        }
      } else {
        // Server-returned role governs permissions. Lessors may choose Tenant
        // view at entry without affecting server privileges.
        if (profile.isLessor && widget.role == UserRole.tenant) {
          auth.switchRole(UserRole.tenant);
        }
        if (mounted) {
          TextInput.finishAutofillContext();
          context.go('/entering');
          return;
        }
      }
    } on ConnectedApiException catch (error) {
      await account.signOut();
      errorKey = switch (error.status) {
        400 || 401 => 'invalidCredentials',
        429 => 'loginTryLater',
        _ => 'loginConnectionError',
      };
    } catch (_) {
      await account.signOut();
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
    await ref.read(connectedAccountProvider.notifier).provision(name);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(canPop: !_busy, child: Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.card,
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
                  onPressed: _busy
                      ? null
                      : () => context.canPop()
                            ? context.pop()
                            : context.go('/welcome'),
                  icon: Icon(
                    Icons.arrow_back,
                    color: dark
                        ? Theme.of(context).colorScheme.onSurface
                        : AppColors.textMain,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenPadding,
          ),
          child: AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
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
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                  ),
                ),
              ),
              if (ref.watch(connectedEmailCodesProvider))
                Align(alignment:AlignmentDirectional.centerEnd,
                  child: TextLinkButton(label:context.t('forgotPassword'),onPressed: _busy ? null : () => _openCodes(true)),
                ),
              if (_errorKey case final String key)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      context.t(key),
                      style: context.type.small.copyWith(
                        color: Theme.of(context).colorScheme.error,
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
              if (ref.watch(connectedEmailCodesProvider)) Center(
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
                      onPressed: _busy ? null : () => _openCodes(false),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
