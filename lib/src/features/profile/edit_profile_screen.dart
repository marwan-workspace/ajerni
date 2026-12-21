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

/// Connected profiles store the name. Phone editing is fixture-only.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider);
    _nameController = TextEditingController(text: user.name);
    _phoneController = TextEditingController(text: user.phone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Jordanian mobile numbers only: local `07[789]xxxxxxx` (10 digits) or
  /// the same number with the `+962`/`00962`/`962` country code in place of
  /// the leading 0 — spaces and dashes are ignored.
  static bool _isValidJordanianPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[\s-]'), '');
    if (digits.startsWith('+962')) {
      digits = '0${digits.substring(4)}';
    } else if (digits.startsWith('00962')) {
      digits = '0${digits.substring(5)}';
    } else if (digits.startsWith('962')) {
      digits = '0${digits.substring(3)}';
    }
    return RegExp(r'^07[789]\d{7}$').hasMatch(digits);
  }

  bool get _phoneValid => _isValidJordanianPhone(_phoneController.text.trim());

  Future<void> _save() async {
    final auth = ref.read(authControllerProvider.notifier);
    final name = _nameController.text.trim();
    final phone = auth.isConnected ? "" : _phoneController.text.trim();
    if (auth.isConnected && name != ref.read(authControllerProvider).name) {
      setState(() => _saving = true);
      try {
        await auth.renameProfile(name);
      } catch (_) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('connectedAccountError'))));
        return;
      }
      if (!mounted) return;
    }
    auth.updateProfile(name: name, phone: phone);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('profileUpdated'))));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('editProfile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          children: [
            Center(child: AvatarInitials(initials: user.initials.isEmpty ? '?' : user.initials, radius: 36)),
            const SizedBox(height: 14),
            Text(context.t('editProfileSubtitle'), style: context.type.small, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.t('nameLabel'),
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 16),
            if (!ref.read(authControllerProvider.notifier).isConnected) TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.t('phoneLabel'),
                hintText: context.t('phoneHint'),
                prefixIcon: const Icon(Icons.phone_outlined),
                errorText: _phoneController.text.trim().isEmpty || _phoneValid ? null : context.t('phoneInvalid'),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: context.t('save'),
              onPressed: _saving || _nameController.text.trim().isEmpty || (!ref.read(authControllerProvider.notifier).isConnected && !_phoneValid) ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
