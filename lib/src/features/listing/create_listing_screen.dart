import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/models/listing.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Doubles as the edit-listing screen: pass
/// [listingId] to pre-fill every field from the existing listing and update
/// it in place on submit, instead of publishing a new one.
class CreateListingScreen extends ConsumerStatefulWidget {
  final String? listingId;
  const CreateListingScreen({super.key, this.listingId});

  bool get isEditing => listingId != null;

  @override
  ConsumerState<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends ConsumerState<CreateListingScreen> {
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _priceController = TextEditingController();
  final _minPriceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _bedsController = TextEditingController(text: '2');
  final _bathsController = TextEditingController(text: '1');
  final _areaController = TextEditingController();
  bool _photoAdded = false;
  Listing? _original;
  bool _prefilled = false;

  @override
  void dispose() {
    for (final c in [
      _titleController,
      _locationController,
      _priceController,
      _minPriceController,
      _descriptionController,
      _bedsController,
      _bathsController,
      _areaController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefillFrom(Listing l) {
    _original = l;
    _titleController.text = l.titleEn;
    _locationController.text = l.areaEn;
    _priceController.text = l.priceJod.toString();
    _minPriceController.text = l.minPriceJod.toString();
    _descriptionController.text = l.descriptionEn;
    _bedsController.text = l.beds.toString();
    _bathsController.text = l.baths.toString();
    _areaController.text = l.areaSqm.toString();
    _photoAdded = true;
  }

  Future<void> _publish() async {
    final user = ref.read(authControllerProvider);
    if (widget.isEditing && _original != null) {
      final updated = _original!.copyWith(
        titleEn: _titleController.text,
        titleAr: _titleController.text,
        areaEn: _locationController.text,
        areaAr: _locationController.text,
        priceJod: int.tryParse(_priceController.text) ?? _original!.priceJod,
        minPriceJod: int.tryParse(_minPriceController.text) ?? int.tryParse(_priceController.text) ?? _original!.minPriceJod,
        beds: int.tryParse(_bedsController.text) ?? _original!.beds,
        baths: int.tryParse(_bathsController.text) ?? _original!.baths,
        areaSqm: int.tryParse(_areaController.text) ?? _original!.areaSqm,
        descriptionEn: _descriptionController.text,
        descriptionAr: _descriptionController.text,
      );
      await ref.read(listingRepositoryProvider).updateListing(updated);
      ref.invalidate(listingsProvider);
      ref.invalidate(myListingsProvider(user.id));
      ref.invalidate(listingByIdProvider(updated.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('listingUpdated'))));
      context.pop();
      return;
    }

    final listing = Listing(
      id: 'l${DateTime.now().millisecondsSinceEpoch}',
      ownerId: user.id.isEmpty ? 'owner_demo' : user.id,
      ownerName: user.name.isEmpty ? 'Ahmad Khaled' : user.name,
      ownerInitials: user.initials.isEmpty ? 'AK' : user.initials,
      ownerVerified: true,
      titleEn: _titleController.text.isEmpty ? 'New listing' : _titleController.text,
      titleAr: _titleController.text.isEmpty ? 'إعلان جديد' : _titleController.text,
      areaEn: _locationController.text,
      areaAr: _locationController.text,
      cityEn: 'Amman',
      cityAr: 'عمّان',
      priceJod: int.tryParse(_priceController.text) ?? 0,
      minPriceJod: int.tryParse(_minPriceController.text) ?? int.tryParse(_priceController.text) ?? 0,
      beds: int.tryParse(_bedsController.text) ?? 1,
      baths: int.tryParse(_bathsController.text) ?? 1,
      areaSqm: int.tryParse(_areaController.text) ?? 0,
      verifiedTitle: false,
      descriptionEn: _descriptionController.text,
      descriptionAr: _descriptionController.text,
      amenityKeys: const [],
      leaseDurationMonths: 12,
      paymentScheduleKey: 'monthly',
      utilitiesKey: 'tenant',
    );
    await ref.read(listingRepositoryProvider).createListing(listing);
    ref.invalidate(listingsProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('listingPublished'))));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEditing) return _buildForm(context);

    final listingAsync = ref.watch(listingByIdProvider(widget.listingId!));
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('editListingTitle')),
      body: SafeArea(
        child: listingAsync.when(
          loading: () => const LogoLoadingView(),
          error: (e, _) => ErrorState(onRetry: () => ref.invalidate(listingByIdProvider(widget.listingId!))),
          data: (listing) {
            if (listing == null) {
              return ErrorState(message: context.t('listingNotFound'), onRetry: () => context.pop());
            }
            if (!_prefilled) {
              _prefillFrom(listing);
              _prefilled = true;
            }
            return _buildFields(context);
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('createListingTitle')),
      body: SafeArea(child: _buildFields(context)),
    );
  }

  Widget _buildFields(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppDimens.screenPadding),
      children: [
        Text(context.t('photos'), style: context.type.cardTitleMedium),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
            onTap: () => setState(() => _photoAdded = true),
            child: Row(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
                    border: Border.all(color: AppColors.inputBorder),
                  ),
                  child: Icon(
                    _photoAdded ? Icons.check_circle : Icons.add_a_photo_outlined,
                    color: _photoAdded ? AppColors.green : AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.t('addPhoto'), style: context.type.small)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _Field(label: context.t('titleLabel'), controller: _titleController, icon: Icons.title_outlined),
        _Field(label: context.t('locationFieldLabel'), controller: _locationController, icon: Icons.location_on_outlined),
        // Full width each: side by side, both labels were cut off on a phone.
        _Field(
          label: context.t('priceLabelField'),
          controller: _priceController,
          keyboardType: TextInputType.number,
          icon: Icons.payments_outlined,
        ),
        _Field(
          label: context.t('areaLabelField'),
          controller: _areaController,
          keyboardType: TextInputType.number,
          icon: Icons.square_foot_outlined,
        ),
        _Field(
          label: context.t('hiddenMinPrice'),
          controller: _minPriceController,
          keyboardType: TextInputType.number,
          hint: context.t('hiddenMinPriceHint'),
          icon: Icons.visibility_off_outlined,
        ),
        Row(
          children: [
            Expanded(
              child: _Field(
                label: context.t('bedroomsLabel'),
                controller: _bedsController,
                keyboardType: TextInputType.number,
                icon: Icons.bed_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Field(
                label: context.t('bathroomsLabel'),
                controller: _bathsController,
                keyboardType: TextInputType.number,
                icon: Icons.bathtub_outlined,
              ),
            ),
          ],
        ),
        _Field(
          label: context.t('descriptionLabel'),
          controller: _descriptionController,
          maxLines: 4,
          icon: Icons.notes_outlined,
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: Listenable.merge([_titleController, _priceController]),
          builder: (context, _) => PrimaryButton(
            label: context.t(widget.isEditing ? 'saveChanges' : 'publishListing'),
            onPressed: _titleController.text.trim().isEmpty || _priceController.text.trim().isEmpty ? null : _publish,
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final String? hint;
  final int maxLines;
  final IconData? icon;

  const _Field({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.hint,
    this.maxLines = 1,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textInputAction: maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: maxLines > 1,
          hintText: hint,
          prefixIcon: icon == null
              ? null
              : Padding(
                  padding: EdgeInsets.only(bottom: maxLines > 1 ? (maxLines - 1) * 20.0 : 0),
                  child: Icon(icon),
                ),
        ),
      ),
    );
  }
}
