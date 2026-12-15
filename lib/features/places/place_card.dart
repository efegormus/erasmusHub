import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/place.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/star_rating.dart';

/// Compact card for one place, as on wireframe page 11: category icon,
/// name, "Category · City", the average star rating with the number of
/// reviews, and at most two lines of the creator's comment. Tapping the
/// card opens the place with every review in full.
class PlaceCard extends StatelessWidget {
  const PlaceCard({
    super.key,
    required this.place,
    this.onTap,
    this.onRemove,
    this.onEdit,
    this.onOpenMap,
  });

  final Place place;

  /// Opens the place detail screen.
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  /// Shown only to the student who added the place.
  final VoidCallback? onEdit;

  /// Shown when the place has a Google Maps link.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.label.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlaceCategoryIcon(category: place.category),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text('${place.category.label} · ${place.city}', style: muted),
                const SizedBox(height: AppSpacing.xs),
                PlaceRatingSummary(place: place, style: muted),
                if (place.comment.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  // The full comment is on the detail screen.
                  Text(
                    '“${place.comment}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
                if (onOpenMap != null)
                  TextButton.icon(
                    onPressed: onOpenMap,
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Open in Google Maps'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
          if (onEdit != null || onRemove != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Edit ${place.name}',
                    icon: const Icon(Icons.edit_outlined),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    onPressed: onEdit,
                  ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Remove ${place.name}',
                    icon: const Icon(Icons.delete_outline),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    onPressed: onRemove,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Stars, the average ("4" for one review, "4.3" for several) and the
/// number of reviews. Used on the card and the detail screen.
class PlaceRatingSummary extends StatelessWidget {
  const PlaceRatingSummary({
    super.key,
    required this.place,
    this.style,
    this.starSize = 18,
  });

  final Place place;
  final TextStyle? style;
  final double starSize;

  @override
  Widget build(BuildContext context) {
    if (!place.hasRatings) return Text('No ratings yet', style: style);
    final count = place.ratingCount;
    return Wrap(
      spacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StarRating(value: place.rating, size: starSize),
        Text(
          '${place.ratingLabel} · $count ${count == 1 ? 'review' : 'reviews'}',
          style: style,
        ),
      ],
    );
  }
}

/// 56×56 square with the category's icon. Students do not add photos.
class PlaceCategoryIcon extends StatelessWidget {
  const PlaceCategoryIcon({super.key, required this.category});
  final PlaceCategory category;

  static IconData iconFor(PlaceCategory category) => switch (category) {
    PlaceCategory.cafe => Icons.local_cafe_outlined,
    PlaceCategory.food => Icons.restaurant_outlined,
    PlaceCategory.sights => Icons.museum_outlined,
    PlaceCategory.nightlife => Icons.nightlife_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          iconFor(category),
          size: 28,
          color: colors.onPrimaryContainer,
        ),
      ),
    );
  }
}
