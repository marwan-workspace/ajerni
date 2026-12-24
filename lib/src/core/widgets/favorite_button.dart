import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';
import '../providers/favorites_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'glass_surface.dart';
import 'members_only.dart';

/// The heart on listing cards and the details screen.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider.select((ids) => ids.contains(listingId)));
    return Semantics(
      button: true,
      toggled: saved,
      label: context.t('save'),
      child: GlassCircle(
        size: AppDimens.iconButtonSize,
        tint: Colors.white,
        tintOpacity: 0.45,
        onTap: () async {
          if (askGuestToLogIn(context, ref)) return;
          HapticFeedback.selectionClick();
          final ok = await ref.read(favoritesProvider.notifier).toggle(listingId);
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(context.t('favoriteFailed'))));
          }
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Icon(
            saved ? Icons.favorite : Icons.favorite_border,
            key: ValueKey(saved),
            color: saved ? AppColors.rust : AppColors.green,
            size: 20,
          ),
        ),
      ),
    );
  }
}
