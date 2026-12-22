import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/email_codes_repository.dart';
import '../../data/repositories/owner_listings_repository.dart' show OwnerDraft;

/// Sign-up (email + code) and Forgot-password share this screen, toggled by
/// [recovery]. Restores Awni's [LoginScreen]-matched layout while keeping real
/// connected email-code registration and recovery intact.
class ConnectedEmailCodesScreen extends ConsumerStatefulWidget {
  const ConnectedEmailCodesScreen({
    super.key,
    required this.recovery,
    this.initialEmail = '',
  });
  final bool recovery;
  final String initialEmail;

  @override
  ConsumerState<ConnectedEmailCodesScreen> createState() => _EmailCodesState();
}

class _EmailCodesState extends ConsumerState<ConnectedEmailCodesScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _email;
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _otp = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _verification = false;
  bool _demoAcknowledged = false;

  bool get _canContinue => !_busy && (widget.recovery || _demoAcknowledged);
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      setState(() {
        _obscurePassword = true;
        _obscureConfirm = true;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (!_canContinue) return;
    final email = _email.text.trim();
    final password = _password.text;
    final confirmPassword = _confirmPassword.text;
    final code = OwnerDraft.normalizePrice(_otp.text);
    final needsPassword = !resend && _verification == widget.recovery;
    if (!email.contains('@') ||
        email.length > 254 ||
        (needsPassword && password.isEmpty) ||
        (_verification && !resend && !RegExp(r'^\d{6,10}$').hasMatch(code))) {
      setState(() => _message = 'emailCodesInvalid');
      return;
    }
    if (needsPassword && !widget.recovery && password.length < 8) {
      setState(() => _message = 'emailCodesPasswordTooShort');
      return;
    }
    if (needsPassword && password != confirmPassword) {
      setState(() => _message = 'emailCodesPasswordMismatch');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
      _obscurePassword = true;
      _obscureConfirm = true;
    });
    try {
      final repo = ref.read(emailCodesRepositoryProvider);
      if (resend || !_verification) {
        if (widget.recovery) {
          await repo.sendRecovery(email);
        } else if (resend) {
          await repo.sendConfirmation(email);
        } else {
          await repo.register(email, password);
        }
        if (mounted) {
          _password.clear();
          _confirmPassword.clear();
          _otp.clear();
          setState(() {
            _verification = true;
            _message = 'emailCodesSent';
          });
        }
      } else {
        if (widget.recovery) {
          await repo.resetPassword(email, code, password);
        } else {
          await repo.confirmRegistration(email, code);
        }
        if (mounted) Navigator.of(context).pop(email);
      }
    } on RecoveryCodeConsumed catch (error) {
      if (mounted) {
        _otp.clear();
        _password.clear();
        _confirmPassword.clear();
        _verification = false;
        _message = error.passwordRejected
            ? 'emailCodesPasswordRejected'
            : 'emailCodesPasswordUncertain';
      }
    } on ConnectedApiException catch (error) {
      if (mounted) {
        _message = error.status == 429
            ? 'connectedTryLater'
            : 'emailCodesRejected';
      }
    } catch (_) {
      if (mounted) _message = 'connectedAccountError';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeEmail() {
    _otp.clear();
    _password.clear();
    _confirmPassword.clear();
    setState(() {
      _verification = false;
      _demoAcknowledged = false;
      _message = null;
      _obscurePassword = true;
      _obscureConfirm = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final title = widget.recovery ? 'emailCodesRecover' : 'emailCodesRegister';
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.card,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenPadding,
                    64,
                    AppDimens.screenPadding,
                    28,
                  ),
                  children: [
                    const Center(child: AjerniLogo(width: 72)),
                    const SizedBox(height: 20),
                    Text(
                      context.t(title),
                      textAlign: TextAlign.center,
                      style: context.type.sectionHeading.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.t(
                        _verification
                            ? 'emailCodesVerifySubtitle'
                            : (widget.recovery
                                  ? 'emailCodesRecoverSubtitle'
                                  : 'emailCodesRegisterSubtitle'),
                      ),
                      textAlign: TextAlign.center,
                      style: context.type.small.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _email,
                      enabled: !_busy && !_verification,
                      onChanged: (_) {
                        if (_demoAcknowledged) {
                          setState(() => _demoAcknowledged = false);
                        }
                      },
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: _verification == widget.recovery
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onSubmitted: (_) {
                        if (widget.recovery && !_verification) _submit();
                      },
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: context.t('connectedEmail'),
                        prefixIcon: const Icon(Icons.mail_outline),
                      ),
                    ),
                    if (_verification) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _otp,
                        enabled: !_busy,
                        inputFormatters: [LengthLimitingTextInputFormatter(10)],
                        keyboardType: TextInputType.number,
                        textInputAction: widget.recovery
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onSubmitted: (_) {
                          if (!widget.recovery) _submit();
                        },
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: InputDecoration(
                          labelText: context.t('emailCodesCode'),
                          prefixIcon: const Icon(Icons.pin_outlined),
                        ),
                      ),
                    ],
                    if (_verification == widget.recovery) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: _obscurePassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: context.t('emailCodesPassword'),
                          helperText: context.t('emailCodesPasswordHint'),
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
                      const SizedBox(height: 14),
                      TextField(
                        controller: _confirmPassword,
                        enabled: !_busy,
                        obscureText: _obscureConfirm,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: context.t('emailCodesConfirmPassword'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: context.t(
                              _obscureConfirm
                                  ? 'accountRevealPassword'
                                  : 'accountMaskPassword',
                            ),
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: _busy
                                ? null
                                : () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                          ),
                        ),
                      ),
                    ],
                    if (!widget.recovery && !_verification) ...[
                      const SizedBox(height: 4),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _demoAcknowledged,
                        onChanged: _busy
                            ? null
                            : (value) => setState(
                                () => _demoAcknowledged = value ?? false,
                              ),
                        title: Text(
                          context.t('emailCodesDemoNotice'),
                          style: context.type.small.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    if (_message case final String key)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            context.t(key),
                            style: context.type.small.copyWith(
                              color: key == 'emailCodesSent'
                                  ? colors.onSurface
                                  : colors.error,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppDimens.buttonRadiusPill,
                          ),
                          boxShadow: !_canContinue
                              ? null
                              : [
                                  BoxShadow(
                                    color: AppColors.rust.withValues(
                                      alpha: 0.38,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                        ),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.rust,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(
                              AppDimens.buttonHeight,
                            ),
                            shape: const StadiumBorder(),
                            textStyle: context.type.buttonLabel,
                          ),
                          onPressed: _canContinue ? () => _submit() : null,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              context.t(
                                _verification
                                    ? (widget.recovery
                                          ? 'emailCodesSavePassword'
                                          : 'emailCodesConfirm')
                                    : (widget.recovery
                                          ? 'emailCodesSend'
                                          : 'emailCodesRegister'),
                              ),
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_verification) ...[
                      Center(
                        child: TextLinkButton(
                          label: context.t('emailCodesResend'),
                          onPressed: _busy ? null : () => _submit(resend: true),
                        ),
                      ),
                      Center(
                        child: TextLinkButton(
                          label: context.t('emailCodesChangeEmail'),
                          onPressed: _busy ? null : _changeEmail,
                        ),
                      ),
                    ] else
                      Center(
                        child: TextLinkButton(
                          label: context.t('emailCodesAlready'),
                          onPressed: !_canContinue
                              ? null
                              : () {
                                  final email = _email.text.trim();
                                  setState(() {
                                    _verification =
                                        email.contains('@') &&
                                        email.length <= 254;
                                    _message = _verification
                                        ? null
                                        : 'emailCodesInvalid';
                                    if (_verification) {
                                      _password.clear();
                                      _confirmPassword.clear();
                                    }
                                  });
                                },
                        ),
                      ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              top: 4,
              start: 12,
              child: Semantics(
                button: true,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    Icons.arrow_back,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
