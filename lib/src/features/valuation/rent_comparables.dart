import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';

/// Credit required by the licence of the sale training data.
const saleDataCredit =
    'JResi-Jordan 2025–2026, N. Thalji · CC BY 4.0 · adapted\nhttps://doi.org/10.17632/jc37zs34f5.2';

/// The API groups matching ads by billing period. All amounts are monthly.
class RentComparables extends StatelessWidget {
  const RentComparables({super.key, required this.rows});

  final Object? rows;

  @override
  Widget build(BuildContext context) {
    final data = rows;
    if (data is! List) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final groups = <Widget>[];
    for (final row in data) {
      if (row
          case {
            'billing': final String billing,
            'count': final int count,
            'asOf': final String date,
            'lowerJod': final num lower,
            'medianJod': final num median,
            'upperJod': final num upper,
          }
          when (billing == 'yearly' || billing == 'monthly') &&
              count >= 8 &&
              lower > 0 &&
              lower <= median &&
              median <= upper &&
              upper.isFinite) {
        final parsed = DateTime.tryParse(date);
        if (parsed == null ||
            parsed.toIso8601String().split('T').first != date) {
          continue;
        }
        groups.addAll([
          const SizedBox(height: 12),
          Text(
            context.t(
              billing == 'yearly' ? 'marketYearlyAds' : 'marketMonthlyAds',
            ),
            style: theme.textTheme.titleSmall,
          ),
          Text(
            "${context.t('marketMedianRent')}: ${ltr('$median')} ${context.t('marketMonthly')}",
          ),
          Text(
            "${context.t('marketMiddleHalf')}: ${ltr('$lower – $upper')} ${context.t('unitJod')}",
          ),
          Text(
            "${context.t('marketObservations')}: ${ltr('$count')} · ${ltr(date)}",
            style: theme.textTheme.bodySmall,
          ),
        ]);
      }
    }
    if (groups.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.t('marketComparableTitle'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                context.t('marketComparableNote'),
                style: theme.textTheme.bodySmall,
              ),
              ...groups,
            ],
          ),
        ),
      ),
    );
  }
}
