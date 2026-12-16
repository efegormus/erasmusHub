import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';

const _reasons = ['Inaccurate', 'Offensive', 'Spam'];

/// The longest optional comment a report can have. firestore.rules checks
/// the same limit.
const int kReportCommentMaxLength = 500;

/// What the user chose in the report dialog. [comment] is trimmed and empty
/// when the user wrote nothing.
typedef PostReport = ({String reason, String comment});

/// "Report this post?" dialog. Returns the chosen reason with the optional
/// comment, or null if cancelled.
Future<PostReport?> showReportDialog(BuildContext context) =>
    showDialog<PostReport>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _comment = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(
      'Report this post?',
      textAlign: TextAlign.center,
      style: AppTextStyles.title,
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Moderators will review it. Choose a reason.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            for (final reason in _reasons)
              ChoiceChip(
                label: Text(reason),
                selected: _reason == reason,
                onSelected: (_) => setState(() => _reason = reason),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _comment,
          minLines: 2,
          maxLines: 4,
          maxLength: kReportCommentMaxLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Comment (optional)',
            hintText: 'Tell moderators what is wrong.',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowDirection: VerticalDirection.down,
    actions: [
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: _reason == null
              ? null
              : () =>
                    Navigator.of(context)
                        .pop((reason: _reason!, comment: _comment.text.trim())),
          child: const Text('Report'),
        ),
      ),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    ],
  );
}
