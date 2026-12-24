import 'package:flutter/material.dart';

import '../../data/repositories/rental_offers_repository.dart' show RentalOfferTerms;
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'journey_widgets.dart';

DateTime _addMonths(DateTime day, int months) {
  final lastDay = DateTime(day.year, day.month + months + 1, 0).day;
  return DateTime(day.year, day.month + months, day.day > lastDay ? lastDay : day.day);
}

/// Last day of a lease that starts on [start] and runs [months] months.
DateTime leaseEnd(DateTime start, int months) {
  final next = _addMonths(start, months);
  return DateTime(next.year, next.month, next.day - 1);
}

/// Whole months between two lease dates, or null when it isn't a round term.
int? leaseMonths(DateTime start, DateTime? end) {
  if (end == null) return null;
  for (var months = 1; months <= 120; months++) {
    if (DateUtils.isSameDay(leaseEnd(start, months), end) || DateUtils.isSameDay(_addMonths(start, months), end)) {
      return months;
    }
  }
  return null;
}

/// "12 months", or the end date when the term isn't a whole number of months.
String leaseLength(BuildContext context, DateTime start, DateTime? end) {
  final months = leaseMonths(start, end);
  if (months != null) return context.t('monthsUnit', {'n': months});
  return end == null ? context.t('leaseOpenEnded') : context.t('leaseUntil', {'date': formatDay(context, end)});
}

/// First day of next month: a move-in date that is always in the future.
DateTime defaultMoveIn() {
  final now = DateTime.now();
  return DateTime(now.year, now.month + 1, 1);
}

/// The rent and dates being edited in a counter-offer, revision or renewal.
class LeaseTermsController extends ChangeNotifier {
  LeaseTermsController({required String rent, required DateTime start, DateTime? end, DateTime? firstStart})
    : rent = TextEditingController(text: rent.contains('.') ? rent.replaceFirst(RegExp(r'\.?0+$'), '') : rent),
      _start = start,
      _end = end,
      _firstStart = firstStart,
      _months = end == null ? 0 : (leaseMonths(start, end) ?? 0);

  final TextEditingController rent;
  final DateTime? _firstStart;
  DateTime _start;
  DateTime? _end;
  int _months;

  DateTime get start => _start;
  DateTime? get end => _end;

  /// Zero means "keep the dates as they are", for terms that aren't whole months.
  int get months => _months;

  void setStart(DateTime value) {
    _start = value;
    if (_months > 0) _end = leaseEnd(value, _months);
    notifyListeners();
  }

  void setMonths(int value) {
    _months = value;
    if (value > 0) _end = leaseEnd(_start, value);
    notifyListeners();
  }

  RentalOfferTerms terms({String notes = ''}) =>
      RentalOfferTerms(monthlyRent: rent.text, startsOn: _start, endsOn: _end, notes: notes);

  @override
  void dispose() {
    rent.dispose();
    super.dispose();
  }
}

class LeaseTermsFields extends StatelessWidget {
  final LeaseTermsController controller;
  final bool enabled;
  const LeaseTermsFields({super.key, required this.controller, this.enabled = true});

  Future<void> _pickDate(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = controller._firstStart ?? (controller.start.isBefore(today) ? controller.start : today);
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.start,
      firstDate: first,
      lastDate: DateTime(first.year + 5, 12, 31),
    );
    if (picked != null) controller.setStart(picked);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final options = {if (controller.months == 0) 0, 6, 12, 24, controller.months}.toList()..sort();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('monthlyRent'), style: context.type.cardTitleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: controller.rent,
            enabled: enabled,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.payments_outlined),
              suffixText: '${context.t('unitJod')} ${context.t('perMonth')}',
            ),
          ),
          const SizedBox(height: 18),
          Text(context.t('leaseDuration'), style: context.type.cardTitleMedium),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: controller.months,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.calendar_month_outlined)),
            items: [
              for (final n in options)
                DropdownMenuItem(
                  value: n,
                  child: Text(
                    n == 0 ? leaseLength(context, controller.start, controller.end) : context.t('monthsUnit', {'n': n}),
                  ),
                ),
            ],
            onChanged: enabled ? (value) => controller.setMonths(value ?? controller.months) : null,
          ),
          const SizedBox(height: 18),
          Text(context.t('moveInDate'), style: context.type.cardTitleMedium),
          const SizedBox(height: 8),
          PickerField(
            icon: Icons.event_outlined,
            value: formatDay(context, controller.start),
            hint: context.t('moveInDate'),
            onTap: enabled ? () => _pickDate(context) : null,
          ),
        ],
      );
    },
  );
}
