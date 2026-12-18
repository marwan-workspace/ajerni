import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

final _arabicRe = RegExp(r'[\u0600-\u06FF]');
final _latinRe = RegExp(r'[A-Za-z]');

/// Splits owner-entered bilingual titles joined by ` · ` so each locale reads
/// cleanly without rewriting single-language titles.
({String primary, String? secondary}) splitBilingualTitle(
  String raw,
  Locale locale,
) {
  if (!raw.contains(' · ')) return (primary: raw, secondary: null);
  final parts = raw
      .split(' · ')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length < 2) return (primary: raw, secondary: null);
  final hasArabic = parts.any(_arabicRe.hasMatch);
  final hasLatin = parts.any(_latinRe.hasMatch);
  if (!hasArabic || !hasLatin) return (primary: raw, secondary: null);

  final wantArabic = locale.languageCode == 'ar';
  final matched = <String>[];
  final other = <String>[];
  for (final part in parts) {
    final isArabic = _arabicRe.hasMatch(part);
    final isLatin = _latinRe.hasMatch(part);
    if (wantArabic) {
      if (isArabic) {
        matched.add(part);
      } else {
        other.add(part);
      }
    } else {
      if (isLatin && !isArabic) {
        matched.add(part);
      } else {
        other.add(part);
      }
    }
  }
  if (matched.isEmpty) return (primary: raw, secondary: null);
  return (
    primary: matched.join(' · '),
    secondary: other.isEmpty ? null : other.join(' · '),
  );
}

/// Warm-sand badge for domain disclosures like approximate location.
class AreaBadge extends StatelessWidget {
  const AreaBadge({
    super.key,
    required this.label,
    this.icon = Icons.location_searching_outlined,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: surfaces.sandTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: surfaces.sandOnTint),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: surfaces.sandOnTint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Persistent warm-sand disclosure banner for simulated flows (signing,
/// identity/ownership checks, and payment ledgers).
class SimulationNotice extends StatelessWidget {
  const SimulationNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: surfaces.sandTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: surfaces.borderSubtle),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: surfaces.sandOnTint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: surfaces.sandOnTint,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quick-filter stadium chip with a 48dp minimum touch target and crisp
/// light/dark contrast.
class QuickFilterChip extends StatelessWidget {
  const QuickFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    return FilterChip(
      selected: selected,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      backgroundColor: surfaces.card,
      selectedColor: colors.primaryContainer,
      side: BorderSide(
        color: selected ? colors.primary : surfaces.borderSubtle,
      ),
      shape: const StadiumBorder(),
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 16,
              color: selected
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant,
            ),
      label: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          color: selected ? colors.onPrimaryContainer : colors.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}
