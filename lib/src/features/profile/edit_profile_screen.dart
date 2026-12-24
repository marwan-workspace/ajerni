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

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. A real account saves its private contact details
/// to the backend; mock mode only updates [authControllerProvider].
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _cityController;
  late final bool _connected;
  bool _busy = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider);
    _nameController = TextEditingController(text: user.name);
    _phoneController = TextEditingController(text: user.phone);
    _cityController = TextEditingController();
    _connected = ref.read(authControllerProvider.notifier).isConnected;
    if (_connected) Future.microtask(_load);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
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

  /// With a real account the number is optional.
  bool get _phoneValid {
    final phone = _phoneController.text.trim();
    return (_connected && phone.isEmpty) || _isValidJordanianPhone(phone);
  }

  /// `+9627XXXXXXXX`, the form the backend stores.
  static String _international(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(?:00962|962|0)'), '');
    return digits.isEmpty ? '' : '+962$digits';
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _loadFailed = false;
    });
    try {
      final details = await ref.read(authControllerProvider.notifier).authenticated((account) => account.details());
      if (!mounted) return;
      _nameController.text = details.fullName;
      _phoneController.text = details.mobile;
      _cityController.text = details.city;
    } catch (_) {
      if (mounted) _loadFailed = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final auth = ref.read(authControllerProvider.notifier);
    final name = _nameController.text.trim();
    var phone = _phoneController.text.trim();
    if (auth.isConnected) {
      phone = _international(phone);
      setState(() => _busy = true);
      try {
        await auth.authenticated(
          (account) => account.details((fullName: name, mobile: phone, city: _cityController.text.trim())),
        );
      } catch (_) {
        if (!mounted) return;
        setState(() => _busy = false);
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
    return Scaffold(
      backgroundColor: AppColors.sand,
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
            TextField(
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
            if (_connected) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _cityController,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: context.t('cityLabel'),
                  prefixIcon: const Icon(Icons.location_city_outlined),
                ),
              ),
              Text(context.t('profileDetailsPrivate'), style: context.type.small),
            ],
            if (_loadFailed) ErrorState(message: context.t('connectedAccountError'), onRetry: _load),
            const SizedBox(height: 24),
            PrimaryButton(
              label: context.t('save'),
              onPressed: _busy || _loadFailed || _nameController.text.trim().isEmpty || !_phoneValid ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
