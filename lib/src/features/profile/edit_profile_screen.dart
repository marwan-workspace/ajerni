import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/geo/place_names.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/person_avatar.dart';
import '../../data/repositories/connected_accounts.dart' show PrivateDetails;
import '../../data/repositories/profile_pictures.dart';
import '../rentals/photo_evidence_card.dart' show photoContentType;
import 'jordan_mobile.dart';

/// The cities people can pick, as stored by the backend.
const _cities = [
  'Amman', 'Zarqa', 'Irbid', 'Aqaba', 'Salt', 'Madaba', //
  'Jerash', 'Ajloun', 'Mafraq', 'Karak', 'Tafilah', 'Ma’an',
];

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. A real account saves its private contact details
/// to the backend; mock mode only updates [authControllerProvider].
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  late final bool _connected;
  String _city = '';
  PrivateDetails? _saved; // null until loaded
  bool _saving = false;
  bool _loadFailed = false;
  bool _pictureBusy = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider);
    _connected = ref.read(authControllerProvider.notifier).isConnected;
    if (_connected) {
      _name.text = user.name;
      _load();
    } else {
      _show((fullName: user.name, mobile: user.phone, city: ''));
    }
    // The number's own listener waits until the person leaves the field before
    // calling it wrong.
    for (final source in <Listenable>[_name, _phone, _phoneFocus]) {
      source.addListener(_changed);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _show(PrivateDetails details) {
    _name.text = details.fullName;
    _phone.text = formatJordanMobile(details.mobile);
    _city = details.city;
    _saved = details;
  }

  PrivateDetails get _edited => (fullName: _name.text.trim(), mobile: internationalMobile(_phone.text), city: _city);

  bool get _dirty {
    final saved = _saved;
    if (saved == null) return false;
    final edited = _edited;
    return edited.fullName != saved.fullName ||
        edited.mobile != internationalMobile(saved.mobile) ||
        edited.city != saved.city;
  }

  /// With a real account the number is optional.
  bool get _phoneValid => (_connected && _phone.text.isEmpty) || isJordanMobile(_phone.text);

  bool get _canSave => !_saving && _dirty && _edited.fullName.isNotEmpty && _phoneValid;

  Future<void> _load() async {
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final details = await ref.read(authControllerProvider.notifier).authenticated((account) => account.details());
      if (mounted) setState(() => _show(details));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _save() async {
    final auth = ref.read(authControllerProvider.notifier);
    FocusScope.of(context).unfocus();
    var details = _edited;
    if (_connected) {
      setState(() => _saving = true);
      try {
        details = await auth.authenticated((account) => account.details(details));
      } catch (_) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('profileSaveFailed'))));
        return;
      }
      if (!mounted) return;
    }
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('profileUpdated'))));
    auth.updateProfile(name: details.fullName, phone: formatJordanMobile(details.mobile));
    context.pop();
  }

  Future<void> _leave() async {
    final discard = await confirmAction(
      context,
      title: context.t('discardChangesTitle'),
      body: context.t('discardChangesBody'),
      confirm: context.t('discardChanges'),
      destructive: true,
    );
    if (discard && mounted) context.pop();
  }

  /// The picture saves at once, separately from the fields below it.
  Future<void> _changePicture() async {
    FocusScope.of(context).unfocus();
    final hasPicture = ref.read(authControllerProvider).picture != null;
    final choice = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.green),
              title: Text(sheet.t('pictureGallery')),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: AppColors.green),
              title: Text(sheet.t('pictureCamera')),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            if (hasPicture)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: Text(sheet.t('pictureRemove'), style: const TextStyle(color: AppColors.error)),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final auth = ref.read(authControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    var message = context.t(choice == 'remove' ? 'pictureRemoved' : 'pictureUpdated');
    final failed = context.t('pictureFailed');
    try {
      Uint8List? bytes;
      if (choice is ImageSource) {
        final file = await ImagePicker().pickImage(
          source: choice,
          preferredCameraDevice: CameraDevice.front,
          requestFullMetadata: false,
          maxWidth: 640,
          maxHeight: 640,
          imageQuality: 85,
        );
        if (file == null) return;
        bytes = await file.readAsBytes();
      }
      if (mounted) setState(() => _pictureBusy = true);
      final type = bytes == null ? null : photoContentType(bytes);
      if (bytes != null && (type == null || bytes.length > profilePictureSourceLimit)) {
        throw const FormatException('Unsupported picture');
      }
      final profile = await auth.authenticated((account) {
        final pictures = ProfilePicturesRepository(account);
        return bytes == null ? pictures.remove() : pictures.save(bytes, type!);
      });
      auth.updatePicture(profile.avatarUrl);
    } catch (error) {
      debugPrint('Picture not changed: ${error.runtimeType}');
      message = failed;
    } finally {
      if (mounted) setState(() => _pictureBusy = false);
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickCity(bool arabic) async {
    FocusScope.of(context).unfocus();
    final current = placeName(_city, arabic: false);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(sheet.t('cityLabel'), style: sheet.type.sectionHeading),
              ),
              // Older profiles could hold any typed city; keep it on offer.
              for (final city in {if (_city.isNotEmpty) current, ..._cities})
                ListTile(
                  title: Text(placeName(city, arabic: arabic)),
                  selected: city == current,
                  selectedColor: AppColors.green,
                  trailing: city == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(sheet, city),
                ),
              if (_city.isNotEmpty)
                ListTile(
                  title: Text(sheet.t('cityClear'), style: sheet.type.bodyMuted),
                  onTap: () => Navigator.pop(sheet, ''),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != current && mounted) setState(() => _city = picked);
  }

  @override
  Widget build(BuildContext context) {
    final arabic = ref.watch(localeControllerProvider).languageCode == 'ar';
    final me = ref.watch(authControllerProvider);
    final loading = _saved == null;
    final enabled = !loading && !_saving;
    final phoneWrong = _phone.text.isNotEmpty && !_phoneFocus.hasFocus && !_phoneValid;

    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.sand,
        appBar: GlassAppBar(title: context.t('editProfile')),
        body: SafeArea(
          child: _loadFailed
              ? ErrorState(onRetry: _load)
              : ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(AppDimens.screenPadding),
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: _connected && !_pictureBusy ? _changePicture : null,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PersonAvatar(id: me.id, name: _name.text, picture: me.picture, radius: 48),
                            if (_pictureBusy) const CircularProgressIndicator(color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                    if (_connected) ...[
                      Center(
                        child: TextButton.icon(
                          onPressed: _pictureBusy ? null : _changePicture,
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: Text(context.t(me.picture == null ? 'pictureAdd' : 'pictureChange')),
                        ),
                      ),
                      Text(
                        context.t('pictureVisibility'),
                        style: context.type.small,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 24),
                    TextField(
                      controller: _name,
                      enabled: enabled,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      inputFormatters: [LengthLimitingTextInputFormatter(150)],
                      decoration: InputDecoration(
                        labelText: context.t('nameLabel'),
                        prefixIcon: const Icon(Icons.person_outline),
                        errorText: !loading && _edited.fullName.isEmpty ? context.t('nameRequired') : null,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(context.t('contactDetailsTitle'), style: context.type.sectionHeading),
                    if (_connected) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
                          const SizedBox(width: 6),
                          Expanded(child: Text(context.t('profileDetailsPrivate'), style: context.type.small)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      controller: _phone,
                      focusNode: _phoneFocus,
                      enabled: enabled,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      textDirection: TextDirection.ltr,
                      textAlign: arabic ? TextAlign.right : TextAlign.left,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      inputFormatters: const [JordanMobileFormatter()],
                      decoration: InputDecoration(
                        labelText: context.t(_connected ? 'phoneOptionalLabel' : 'phoneLabel'),
                        hintText: context.t('phoneHint'),
                        prefixIcon: const Icon(Icons.phone_outlined),
                        errorText: phoneWrong ? context.t('phoneInvalid') : null,
                        errorMaxLines: 3,
                      ),
                    ),
                    if (_connected) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        button: true,
                        label: context.t('cityLabel'),
                        child: PickerField(
                          icon: Icons.location_city_outlined,
                          value: _city.isEmpty ? null : placeName(_city, arabic: arabic),
                          hint: context.t('cityOptionalHint'),
                          onTap: enabled ? () => _pickCity(arabic) : null,
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    if (loading || _saving) const BusyBar(),
                    PrimaryButton(
                      label: context.t(_saving ? 'savingChanges' : 'saveChanges'),
                      onPressed: _canSave ? _save : null,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
