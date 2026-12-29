import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/student_matches.dart';
import '../../models/student.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/user_avatar.dart';

/// Card for one matched student (wireframe page 13): name, label,
/// "Department · Home university" and term. Contact links are only on the
/// student profile, which opens on tap.
/// The avatar is a network image with an initials fallback.
class StudentCard extends StatelessWidget {
  const StudentCard({
    super.key,
    required this.student,
    required this.label,
    this.onTap,
  });

  final Student student;

  /// "Going", "Returned" or "Home university".
  final String label;

  /// Opens the student's profile.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final secondary = AppTextStyles.label.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w400,
    );
    final name = Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        student.name,
        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
      ),
    );
    final chip = Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    // With large text the label would leave the name only a few letters
    // wide, so it goes under the name.
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 14;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: student.name,
                imageUrl: student.avatarUrl,
                radius: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (largeText) ...[
                      name,
                      chip,
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: name),
                          const SizedBox(width: AppSpacing.xs),
                          chip,
                        ],
                      ),
                    Text(
                      [
                        student.department,
                        student.homeUniversity,
                      ].where((text) => text.isNotEmpty).join(' · '),
                      style: secondary,
                    ),
                    // The term belongs to the exchange, which is at another
                    // university when this is the home university.
                    if (label != kHomeUniversityLabel &&
                        student.term.isNotEmpty)
                      Text(student.term, style: secondary),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
