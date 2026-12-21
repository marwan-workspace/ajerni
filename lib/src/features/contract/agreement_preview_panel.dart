import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/contract_review_repository.dart';

class AgreementPreviewPanel extends StatefulWidget {
  const AgreementPreviewPanel({super.key, required this.preview});

  final AgreementPreview preview;

  @override
  State<AgreementPreviewPanel> createState() => _AgreementPreviewPanelState();
}

class _AgreementPreviewPanelState extends State<AgreementPreviewPanel> {
  bool? _arabic;

  @override
  Widget build(BuildContext context) {
    final arabic = _arabic ?? context.l10n.locale.languageCode == 'ar';
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(context.t('agreementPreviewTitle')),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(context.t('agreementPreviewNotice')),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('English', textDirection: TextDirection.ltr),
            ),
            ButtonSegment(
              value: true,
              label: Text('العربية', textDirection: TextDirection.rtl),
            ),
          ],
          showSelectedIcon: false,
          selected: {arabic},
          onSelectionChanged: (selected) =>
              setState(() => _arabic = selected.single),
        ),
        const SizedBox(height: 12),
        Directionality(
          textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final section in widget.preview.sections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        arabic ? section.ar.title : section.en.title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        arabic ? section.ar.body : section.en.body,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
