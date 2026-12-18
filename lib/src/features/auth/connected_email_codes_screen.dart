import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/email_codes_repository.dart';
import '../../data/repositories/owner_listings_repository.dart' show OwnerDraft;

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
  final _otp = TextEditingController();
  bool _verification = false;
  bool _demoAcknowledged = false;

  bool get _canContinue => !_busy && (widget.recovery || _demoAcknowledged);
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (!_canContinue) return;
    final email = _email.text.trim();
    final password = _password.text;
    final code = OwnerDraft.normalizePrice(_otp.text);
    final needsPassword = !resend && _verification == widget.recovery;
    if (!email.contains('@') ||
        email.length > 254 ||
        (needsPassword && password.isEmpty) ||
        (_verification && !resend && !RegExp(r'^\d{6,10}$').hasMatch(code))) {
      setState(() => _message = 'emailCodesInvalid');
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
    setState(() {
      _verification = false;
      _demoAcknowledged = false;
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = widget.recovery ? 'emailCodesRecover' : 'emailCodesRegister';
    return Scaffold(
      appBar: AppBar(title: Text(context.t(title))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _email,
                        enabled: !_busy && !_verification,
                        onChanged: (_) {
                          if (_demoAcknowledged) {
                            setState(() => _demoAcknowledged = false);
                          }
                        },
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.mail_outline),
                          labelText: context.t('connectedEmail'),
                        ),
                      ),
                      if (_verification) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otp,
                          enabled: !_busy,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(10),
                          ],
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.pin_outlined),
                            labelText: context.t('emailCodesCode'),
                          ),
                        ),
                      ],
                      if (_verification == widget.recovery) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: true,
                          enableSuggestions: false,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.lock_outline),
                            labelText: context.t('emailCodesPassword'),
                          ),
                        ),
                      ],
                      if (!widget.recovery && !_verification) ...[
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _demoAcknowledged,
                          onChanged: _busy
                              ? null
                              : (value) {
                                  setState(
                                    () => _demoAcknowledged = value ?? false,
                                  );
                                },
                          title: Text(context.t('emailCodesDemoNotice')),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: _canContinue ? () => _submit() : null,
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
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_verification) ...[
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _busy ? null : () => _submit(resend: true),
                  child: Text(context.t('emailCodesResend')),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _busy ? null : _changeEmail,
                  child: Text(context.t('emailCodesChangeEmail')),
                ),
              ] else
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: !_canContinue
                      ? null
                      : () {
                          final email = _email.text.trim();
                          setState(() {
                            _verification =
                                email.contains('@') && email.length <= 254;
                            _message = _verification
                                ? null
                                : 'emailCodesInvalid';
                            if (_verification) _password.clear();
                          });
                        },
                  child: Text(context.t('emailCodesAlready')),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_message case final String key) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: key == 'emailCodesSent'
                          ? colors.primaryContainer
                          : colors.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            key == 'emailCodesSent'
                                ? Icons.mark_email_read_outlined
                                : Icons.error_outline,
                            color: key == 'emailCodesSent'
                                ? colors.onPrimaryContainer
                                : colors.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.t(key),
                              style: TextStyle(
                                color: key == 'emailCodesSent'
                                    ? colors.onPrimaryContainer
                                    : colors.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
