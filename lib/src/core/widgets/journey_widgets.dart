import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';
import '../providers/rental_journey_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import 'badges.dart';
import 'common_widgets.dart';
import 'sticky_action_bar.dart';

const _monthsEn = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _monthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

bool _isAr(BuildContext context) => context.l10n.locale.languageCode == 'ar';

/// "12 January 2027" / "12 يناير 2027".
String formatDay(BuildContext context, DateTime day) =>
    '${day.day} ${(_isAr(context) ? _monthsAr : _monthsEn)[day.month - 1]} ${day.year}';

/// A moment in the phone's own time zone, with the clock time.
String formatMoment(BuildContext context, DateTime moment) {
  final local = moment.toLocal();
  final clock = MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(local));
  return '${formatDay(context, local)} · $clock';
}

/// `123456.5` as `123,456.5`.
String groupDigits(String number) {
  final parts = number.split('.');
  return [parts.first.replaceAll(RegExp(r'\B(?=(\d{3})+$)'), ','), ...parts.skip(1)].join('.');
}

/// Backend money is a decimal string in fils. Whole dinars drop the ".000".
String formatJod(BuildContext context, String amount) {
  final short = amount.contains('.') ? amount.replaceFirst(RegExp(r'\.?0+$'), '') : amount;
  return '${ltr(groupDigits(short))} ${context.t('unitJod')}';
}

/// Opens a public listing, from any screen.
void openListing(BuildContext context, String id) => context.push('/details/$id');

void showNotice(BuildContext context, String key) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(context.t(key))));
}

enum StatusTone { good, info, waiting, bad }

class StatusBadge extends StatelessWidget {
  final String label;
  final StatusTone tone;
  const StatusBadge(this.label, {super.key, this.tone = StatusTone.waiting});

  @override
  Widget build(BuildContext context) => switch (tone) {
    StatusTone.good => AppBadge(label: label, background: AppColors.badgeGreenBg, foreground: AppColors.badgeGreenText),
    StatusTone.info => AppBadge(label: label, background: AppColors.badgeBlueBg, foreground: AppColors.badgeBlueText),
    StatusTone.waiting => AppBadge(label: label, background: AppColors.badgeAmberBg, foreground: AppColors.badgeAmberText),
    StatusTone.bad => AppBadge(label: label, background: AppColors.tan, foreground: AppColors.error),
  };
}

/// Quiet icon + sentence used for privacy and "how this works" notes.
class NoteRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const NoteRow(this.text, {super.key, this.icon = Icons.info_outline, this.color = AppColors.textMuted});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: context.type.small.copyWith(color: color))),
    ],
  );
}

class ErrorNote extends StatelessWidget {
  final String messageKey;
  const ErrorNote(this.messageKey, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: NoteRow(context.t(messageKey), icon: Icons.error_outline, color: AppColors.error),
  );
}

/// The rental journey layout: header, padded body and an optional floating
/// action bar, exactly like the offer and contract screens.
class JourneyPage extends StatelessWidget {
  final Widget header;
  final List<Widget> children;
  final Widget? action;
  final Future<void> Function()? onRefresh;
  const JourneyPage({super.key, required this.header, required this.children, this.action, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final body = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: action == null ? 40 : 200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          Positioned.fill(
            child: onRefresh == null
                ? body
                : RefreshIndicator(
                    onRefresh: onRefresh!,
                    color: AppColors.green,
                    backgroundColor: AppColors.card,
                    child: body,
                  ),
          ),
          const StatusBarCover(),
          if (action != null)
            PositionedDirectional(start: 0, end: 0, bottom: 0, child: StickyActionBar(child: action!)),
        ],
      ),
    );
  }
}

/// Which home an offer, viewing or contract is about.
class HomeSummaryCard extends ConsumerWidget {
  final String propertyId;
  final List<Widget> rows;
  const HomeSummaryCard({super.key, required this.propertyId, this.rows = const []});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = _isAr(context);
    final home = ref.watch(journeyHomeProvider(propertyId)).valueOrNull;
    return InfoCard(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(home?.title(isAr) ?? context.t('journeyHomeFallback'), style: context.type.cardTitle),
                if (home != null)
                  Text(
                    home.locationLineFor(isAr),
                    style: context.type.small.copyWith(color: AppColors.rustText),
                  ),
              ],
            ),
          ),
          if (rows.isNotEmpty) const Divider(height: 1),
          ...rows,
        ],
      ),
    );
  }
}

/// A card that opens to show more, loading its content on first open.
class ExpandableCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final ValueChanged<bool>? onExpansionChanged;
  final bool initiallyExpanded;
  const ExpandableCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.onExpansionChanged,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InfoCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.green,
          collapsedIconColor: AppColors.textMuted,
          leading: Icon(icon, color: AppColors.green),
          title: Text(title, style: context.type.cardTitleMedium),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          onExpansionChanged: onExpansionChanged,
          children: children,
        ),
      ),
    ),
  );
}

/// A tappable card with an icon, title and quiet second line.
class LinkCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const LinkCard({super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: InfoCard(
        child: Row(
          children: [
            Icon(icon, color: AppColors.green),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.cardTitleMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: context.type.small),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              const DirectionalIcon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    ),
  );
}

/// A field that opens a picker, drawn like the text fields next to it.
class PickerField extends StatelessWidget {
  final IconData icon;
  final String? value;
  final String hint;
  final VoidCallback? onTap;
  const PickerField({super.key, required this.icon, required this.value, required this.hint, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(prefixIcon: Icon(icon), suffixIcon: const Icon(Icons.expand_more)),
      child: Text(value ?? hint, style: value == null ? context.type.bodyMuted : null),
    ),
  );
}

class BusyBar extends StatelessWidget {
  const BusyBar({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: LinearProgressIndicator(color: AppColors.green, backgroundColor: AppColors.segmentBg),
  );
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  String? confirm,
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.t('cancel'))),
          FilledButton(
            style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.error) : null,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirm ?? title),
          ),
        ],
      ),
    ) ==
    true;

/// Asks for a short note. Returns null when cancelled and an empty string when
/// an optional note was left out.
Future<String?> askForNote(
  BuildContext context, {
  required String title,
  required String label,
  String? body,
  bool required = false,
  int maxLength = 1000,
  String? confirm,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(
    title: title,
    label: label,
    body: body,
    required: required,
    maxLength: maxLength,
    confirm: confirm,
  ),
);

class _NoteDialog extends StatefulWidget {
  final String title;
  final String label;
  final String? body;
  final bool required;
  final int maxLength;
  final String? confirm;
  const _NoteDialog({
    required this.title,
    required this.label,
    required this.body,
    required this.required,
    required this.maxLength,
    required this.confirm,
  });

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.body != null) ...[Text(widget.body!), const SizedBox(height: 14)],
        TextField(
          controller: _note,
          maxLength: widget.maxLength,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: widget.label),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
      FilledButton(
        onPressed: widget.required && _note.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _note.text.trim()),
        child: Text(widget.confirm ?? context.t('save')),
      ),
    ],
  );
}

/// Small labelled figure inside a rental card.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  const StatTile({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.segmentBg, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.type.small),
        Text(value, style: context.type.cardTitleMedium),
      ],
    ),
  );
}

/// Selectable pill, the same shape as the filter chips.
class PillChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;
  const PillChip({super.key, required this.label, this.selected = false, this.onTap, this.onLongPress, this.icon});

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : (onTap == null ? AppColors.textMuted : AppColors.textMain);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : AppColors.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? AppColors.green : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.chip.copyWith(fontSize: 13, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
