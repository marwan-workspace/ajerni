import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';

/// Text typed by someone else, laid out in its own language direction.
class ReportText extends StatelessWidget {
  final String text;
  const ReportText(this.text, {super.key});

  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _arabic = RegExp(r'\p{Script=Arabic}', unicode: true);

  @override
  Widget build(BuildContext context) {
    final first = _letter.firstMatch(text)?.group(0);
    return Text(
      text,
      textDirection: first == null ? null : (_arabic.hasMatch(first) ? TextDirection.rtl : TextDirection.ltr),
      style: context.type.body,
    );
  }
}

/// One report or appeal, with the reviewer's decision when it is still open.
/// Pops true when the queue should reload.
class CaseScreen extends ConsumerStatefulWidget {
  final String title;
  final List<(String, String?)> sections;
  final String? listingId;

  /// Decision values with the words on their buttons; empty when closed.
  final Map<String, String> decisions;
  final Future<void> Function(String decision, String rationale) decide;
  const CaseScreen({
    super.key,
    required this.title,
    required this.sections,
    this.listingId,
    required this.decisions,
    required this.decide,
  });

  @override
  ConsumerState<CaseScreen> createState() => _CaseScreenState();
}

class _CaseScreenState extends ConsumerState<CaseScreen> {
  final _rationale = TextEditingController();
  ({String decision, String rationale})? _attempt;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _rationale.dispose();
    super.dispose();
  }

  Future<void> _decide(String decision) async {
    final text = _rationale.text.trim();
    if (_attempt == null && text.isEmpty) {
      setState(() => _error = 'moderationInvalid');
      return;
    }
    // An unanswered decision is resent exactly as it was.
    final attempt = _attempt ??= (decision: decision, rationale: text);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.connected(() => widget.decide(attempt.decision, attempt.rationale));
      if (!mounted) return;
      showNotice(context, 'moderationSaved');
      Navigator.pop(context, true);
    } on ConnectedApiException catch (error) {
      if (!mounted) return;
      if (const [403, 404, 409].contains(error.status)) {
        showNotice(context, error.status == 403 ? 'moderationDenied' : 'moderationChanged');
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        if (error.status < 500) _attempt = null;
        _error = error.status < 500 ? 'moderationInvalid' : 'moderationRetry';
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'moderationRetry');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listingId;
    final attempt = _attempt;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: widget.title),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 40),
          children: [
            for (final (label, text) in widget.sections)
              if (text != null && text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(context.t(label), style: context.type.small),
                        const SizedBox(height: 4),
                        ReportText(text),
                      ],
                    ),
                  ),
                ),
            if (listing != null)
              LinkCard(
                icon: Icons.apartment_outlined,
                title: context.t('moderationOpenListing'),
                onTap: () => openListing(context, listing),
              ),
            if (widget.decisions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(context.t('moderationDecision'), style: context.type.sectionHeading),
              const SizedBox(height: 10),
              TextField(
                controller: _rationale,
                enabled: !_busy && attempt == null,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(hintText: context.t('moderationRationale')),
              ),
              if (_error != null) ...[ErrorNote(_error!), const SizedBox(height: 10)],
              if (_busy) const BusyBar(),
              for (final MapEntry(key: value, value: label) in widget.decisions.entries)
                if (attempt == null || attempt.decision == value)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: value == 'escalated'
                        ? PrimaryButton(label: context.t(label), onPressed: _busy ? null : () => _decide(value))
                        : SecondaryButton(label: context.t(label), onPressed: _busy ? null : () => _decide(value)),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
