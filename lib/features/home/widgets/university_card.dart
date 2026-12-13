import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../models/university.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/star_rating.dart';
import 'university_image.dart';

/// Home list card: photo, name, location, average stars and post count.
class UniversityCard extends StatelessWidget {
  const UniversityCard({
    super.key,
    required this.university,
    required this.average,
    required this.postCount,
    this.onTap,
  });

  final University university;
  final double? average;
  final int? postCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final average = this.average;
    final postLabel = postCount == 1 ? '1 post' : '$postCount posts';
    final secondary = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 64,
            child: UniversityImage(imageUrl: university.imageUrl),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  university.name,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(university.location, style: secondary),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (average != null) StarRating(value: average, size: 16),
                    Text(
                      postCount == null
                          ? 'Ratings unavailable'
                          : average == null
                          ? 'No reviews yet'
                          : '${average.toStringAsFixed(1)} · $postLabel',
                      style: secondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
