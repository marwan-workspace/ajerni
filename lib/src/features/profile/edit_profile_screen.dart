import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';

import '../auth/connected_account_screen.dart';
import '../../core/l10n/localized_numbers.dart';
import '../../data/repositories/connected_api.dart';

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(authControllerProvider.notifier).isConnected;
    final id = connected
        ? ref.watch(connectedAccountProvider)?.profile?.id
        : null;
    if (connected && id == null) {
      return Scaffold(
        appBar: GlassAppBar(title: context.t('editProfile')),
        body: Center(child: Text(context.t('connectedAccountError'))),
      );
    }
    return _Editor(key: ValueKey(id), actor: id);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, this.actor});
  final String? actor;

  @override
  ConsumerState<_Editor> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<_Editor> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  final _city = TextEditingController();
  bool _loading = false, _failed = false;
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await ref
          .read(connectedAccountProvider.notifier)
          .details(widget.actor!);
      if (!mounted) return;
      _nameController.text = result.fullName;
      _phoneController.text = result.mobile;
      _city.text = result.city;
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider);
    _nameController = TextEditingController(text: user.name);
    _phoneController = TextEditingController(text: user.phone);
    if (widget.actor != null) _load();
  }

  @override
  void dispose() {
    _city.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Jordanian mobile numbers only: local `07[789]xxxxxxx` (10 digits) or
  /// the same number with the `+962`/`00962`/`962` country code in place of
  /// the leading 0 — spaces and dashes are ignored.
  static String _localNumber(String raw) {
    var digits = normalizeDigits(raw).replaceAll(RegExp(r'[\s-]'), '');
    if (digits.startsWith('+962')) {
      digits = '0${digits.substring(4)}';
    } else if (digits.startsWith('00962')) {
      digits = '0${digits.substring(5)}';
    } else if (digits.startsWith('962')) {
      digits = '0${digits.substring(3)}';
    }
    return digits;
  }

  String get _local => _localNumber(_phoneController.text);
  bool get _phoneValid =>
      (widget.actor != null && _phoneController.text.trim().isEmpty) ||
      RegExp(r'^07[789]\d{7}$').hasMatch(_local);

  Future<void> _save() async {
    final auth = ref.read(authControllerProvider.notifier);
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (widget.actor != null) {
      setState(() => _saving = true);
      try {
        await ref
            .read(connectedAccountProvider.notifier)
            .details(widget.actor!, (
              fullName: name,
              mobile: phone.isEmpty ? '' : '+962${_local.substring(1)}',
              city: _city.text.trim(),
            ));
      } catch (e) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.t(
                e is ConnectedApiException && e.status == 409
                    ? 'contactConflict'
                    : 'connectedAccountError',
              ),
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
    }
    if (widget.actor == null) auth.updateProfile(name: name, phone: phone);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.t('profileUpdated'))));
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      await Navigator.of(context).maybePop();
    } else if (router.canPop()) {
      router.pop();
    } else {
      router.go('/browse');
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = _nameController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('editProfile')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.t('connectedAccountError')),
                    OutlinedButton(
                      onPressed: _load,
                      child: Text(context.t('retry')),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Center(
                    child: AvatarInitials(
                      initials: initials.isEmpty ? '?' : initials,
                      radius: 36,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    context.t('editProfileSubtitle'),
                    style: context.type.small,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    enabled: !_saving,
                    maxLength: 150,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.t('nameLabel'),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    enabled: !_saving,
                    textDirection: TextDirection.ltr,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.t('phoneLabel'),
                      hintText: context.t('phoneHint'),
                      prefixIcon: const Icon(Icons.phone_outlined),
                      errorText:
                          _phoneController.text.trim().isEmpty || _phoneValid
                          ? null
                          : context.t('phoneInvalid'),
                    ),
                  ),
                  if (widget.actor != null) ...[
                    const SizedBox(height: 16),
                    TextField(
                      enabled: !_saving,
                      controller: _city,
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: context.t('ssCity'),
                        prefixIcon: const Icon(Icons.location_city_outlined),
                      ),
                    ),
                    Text(
                      context.t('contactPrivacy'),
                      style: context.type.small,
                    ),
                  ],
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: context.t('save'),
                    onPressed:
                        _saving ||
                            _nameController.text.trim().isEmpty ||
                            !_phoneValid
                        ? null
                        : _save,
                  ),
                ],
              ),
      ),
    );
  }
}
