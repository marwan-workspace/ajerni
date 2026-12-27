import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/email_codes_repository.dart';

/// Sign-up (email + code) and Forgot-password share this one screen,
/// toggled by [recovery]. Styled to match [LoginScreen] rather than the
/// plain Material look this was ported from.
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

class _EmailCodesState extends ConsumerState<ConnectedEmailCodesScreen> {
  late final TextEditingController _email;
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _otp = TextEditingController();
  bool _obscurePassword = true;
  bool _verification = false;
  bool _demoAcknowledged = false;
  bool _busy = false;
  String? _message;

  bool get _canContinue => !_busy && (widget.recovery || _demoAcknowledged);

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _repeat.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (!_canContinue) return;
    final email = _email.text.trim();
    final password = _password.text;
    final code = _otp.text.replaceAll(RegExp(r'[^0-9]'), '');
    final needsPassword = !resend && _verification == widget.recovery;
    if (!email.contains('@') ||
        email.length > 254 ||
        (needsPassword && password.isEmpty) ||
        (_verification && !resend && !RegExp(r'^\d{6,10}$').hasMatch(code))) {
      setState(() => _message = 'emailCodesInvalid');
      return;
    }
    if (needsPassword && password != _repeat.text) {
      setState(() => _message = 'passwordsDiffer');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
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
    _repeat.clear();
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
        if (mounted) context.pop(email);
      }
    } on RecoveryCodeConsumed catch (error) {
      if (mounted) {
        _otp.clear();
        _password.clear();
    _repeat.clear();
        _verification = false;
        _message = error.passwordRejected
            ? 'emailCodesPasswordRejected'
            : 'emailCodesPasswordUncertain';
      }
    } on ConnectedApiException catch (error) {
      if (mounted) {
        _message = error.status == 429
            ? 'loginTryLater'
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
    _repeat.clear();
    setState(() {
      _verification = false;
      _demoAcknowledged = false;
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.recovery ? 'emailCodesRecover' : 'emailCodesRegister';
    return Scaffold(
      backgroundColor: AppColors.card,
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
                    Center(child: AjerniLogo(width: 72)),
                    const SizedBox(height: 20),
                    Text(
                      context.t(title),
                      textAlign: TextAlign.center,
                      style: context.type.sectionHeading,
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _email,
                      enabled: !_busy && !_verification,
                      onChanged: (_) {
                        if (_demoAcknowledged) {
                          setState(() => _demoAcknowledged = false);
                        }
                      },
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: widget.recovery
                          ? TextInputAction.done
                          : TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        labelText: context.t('emailLabel'),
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
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: context.t(
                              _obscurePassword ? 'showPassword' : 'hidePassword',
                            ),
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
                    ],
                    if (_verification == widget.recovery) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _repeat,
                        enabled: !_busy,
                        obscureText: _obscurePassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: context.t('passwordRepeat'),
                          prefixIcon: const Icon(Icons.lock_outline),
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
                          style: context.type.small,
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
                                  ? AppColors.textMain
                                  : AppColors.error,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: context.t(
                        _verification
                            ? (widget.recovery
                                  ? 'emailCodesSavePassword'
                                  : 'emailCodesConfirm')
                            : (widget.recovery
                                  ? 'emailCodesSend'
                                  : 'emailCodesRegister'),
                      ),
                      onPressed: _canContinue ? () => _submit() : null,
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
                                    if (_verification) _password.clear();
    _repeat.clear();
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
}
