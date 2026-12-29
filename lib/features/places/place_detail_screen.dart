import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/place.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/places_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/link_launcher.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/star_rating.dart';
import 'place_card.dart';
import 'place_error_message.dart';
import 'place_links.dart';

/// One place with its average rating and every review in full. Any signed-in
/// student can add a rating and comment here, or change or remove their own,
/// so nobody has to add the same place again to review it.
class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({super.key, required this.place});

  /// The place as it was on the list. The screen follows the live list
  /// afterwards, so a new review updates the average at once.
  final Place place;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  late final Stream<List<PlaceReview>> _reviews;
  late Place _place = widget.place;
  bool _saving = false;

  /// A review that could not be saved; the sheet opens with it again.
  _ReviewResult? _unsaved;

  /// The last reviews that arrived. They stay on screen when a later read
  /// fails, for example because the connection was lost.
  List<PlaceReview>? _loaded;

  @override
  void initState() {
    super.initState();
    _reviews = context.read<PlacesProvider>().watchReviews(widget.place.id);
  }

  Future<void> _openMap(Uri uri) async {
    final opened = await context.read<LinkLauncher>().open(uri);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        message: 'Could not open Google Maps.',
        isError: true,
      );
    }
  }

  Future<void> _editReview(PlaceReview? mine) async {
    final result = await showModalBottomSheet<_ReviewResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(
        placeName: _place.name,
        initial: mine,
        unsaved: _unsaved,
        // An old rating saved before reviews has no review to delete yet.
        canDelete: mine != null && !_place.hasLegacyReview,
      ),
    );
    if (result == null || !mounted) return;
    final places = context.read<PlacesProvider>();
    setState(() => _saving = true);
    try {
      if (result.delete) {
        await places.deleteReview(_place);
      } else {
        await places.saveReview(
          _place,
          rating: result.rating,
          comment: result.comment,
          authorName: context.read<ProfileProvider>().profile?.name ?? '',
        );
      }
      if (mounted) {
        _unsaved = null;
        showAppSnackBar(
          context,
          message: result.delete
              ? 'Your review was removed'
              : mine == null
              ? 'Thanks! Your review was added'
              : 'Your review was updated',
        );
      }
    } catch (error) {
      if (mounted) {
        // Keep what was typed, so trying again does not start over.
        if (!result.delete) _unsaved = result;
        showAppSnackBar(
          context,
          message: placeErrorMessage(
            error,
            fallback: 'Could not save your review. Please try again.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PlacesProvider>();
    for (final p in provider.places) {
      if (p.id == _place.id) _place = p;
    }
    final place = _place;
    final uid = provider.currentUid;
    final isOnline = context.watch<ConnectivityProvider>().isOnline;
    final mapsUri = googleMapsUri(place.mapsUrl);
    final muted = AppTextStyles.label.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: Text(place.name)),
      body: SafeArea(
        child: StreamBuilder<List<PlaceReview>>(
          stream: _reviews,
          builder: (context, snapshot) {
            final loaded = _loaded = snapshot.data ?? _loaded;
            final legacy = place.legacyReview;
            final reviews = [
              ...?loaded,
              // A place saved before reviews keeps the creator's rating and
              // comment on the place itself; show them as their review.
              if (legacy != null &&
                  loaded != null &&
                  !loaded.any((r) => r.uid == legacy.uid))
                legacy,
            ];
            PlaceReview? mine;
            for (final r in reviews) {
              if (r.uid == uid) mine = r;
            }
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PlaceCategoryIcon(category: place.category),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(place.name, style: AppTextStyles.title),
                              Text(
                                '${place.category.label} · ${place.city}',
                                style: muted,
                              ),
                              if (place.addedBy.isNotEmpty)
                                Text('Added by ${place.addedBy}', style: muted),
                              const SizedBox(height: AppSpacing.xs),
                              PlaceRatingSummary(
                                place: place,
                                style: muted,
                                starSize: 22,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (mapsUri != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _openMap(mapsUri),
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Open in Google Maps'),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      onPressed: _saving || loaded == null
                          ? null
                          : () => _editReview(mine),
                      icon: Icon(
                        mine == null ? Icons.star_outline : Icons.edit_outlined,
                      ),
                      label: Text(
                        mine == null ? 'Rate this place' : 'Edit your review',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      reviews.isEmpty
                          ? 'Reviews'
                          : 'Reviews (${reviews.length})',
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (loaded == null && snapshot.hasError)
                      const ErrorView(
                        title: 'Could not load reviews',
                        message: 'Check your connection and try again.',
                      )
                    else if (loaded == null)
                      const LoadingView(message: 'Loading reviews…')
                    else if (reviews.isEmpty)
                      Text(
                        // Offline only reviews opened before are available.
                        !isOnline && place.hasRatings
                            ? 'The reviews are not saved on this device. '
                                  'Connect to the internet to load them.'
                            : 'No reviews yet. Be the first!',
                        style: muted,
                      )
                    else
                      for (final review in reviews)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _ReviewTile(
                            review: review,
                            isCreator: review.uid == place.ownerId,
                            isMine: review.uid == uid,
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.review,
    required this.isCreator,
    required this.isMine,
  });

  final PlaceReview review;
  final bool isCreator;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.label.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final tags = [if (isMine) 'You', if (isCreator) 'added this place'];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            review.authorName,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (tags.isNotEmpty) Text(tags.join(' · '), style: muted),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StarRating(value: review.rating.toDouble(), size: 16),
              Text('${review.rating}', style: muted),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(review.comment, style: AppTextStyles.body),
          ],
        ],
      ),
    );
  }
}

class _ReviewResult {
  const _ReviewResult({
    this.rating = 0,
    this.comment = '',
    this.delete = false,
  });
  final int rating;
  final String comment;
  final bool delete;
}

/// Stars (whole numbers 1–5) and an optional comment. Returns what the
/// student chose; the detail screen saves it.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({
    required this.placeName,
    this.initial,
    this.unsaved,
    this.canDelete = false,
  });
  final String placeName;
  final PlaceReview? initial;
  final _ReviewResult? unsaved;
  final bool canDelete;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late int _rating = widget.unsaved?.rating ?? widget.initial?.rating ?? 0;
  late final _comment = TextEditingController(
    text: widget.unsaved?.comment ?? widget.initial?.comment ?? '',
  );
  bool _showError = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _save() {
    if (_rating == 0) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(
      context,
      _ReviewResult(rating: _rating, comment: _comment.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.initial == null
                  ? 'Rate ${widget.placeName}'
                  : 'Edit your review',
              style: AppTextStyles.title,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Your rating', style: AppTextStyles.label),
            StarRating(
              value: _rating.toDouble(),
              size: 28,
              onChanged: (value) => setState(() {
                _rating = value;
                _showError = false;
              }),
            ),
            if (_showError)
              Text(
                'Give 1 to 5 stars.',
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _comment,
              maxLines: 4,
              maxLength: PlaceReview.maxCommentLength,
              decoration: InputDecoration(
                labelText: 'Comment (optional)',
                hintText: 'What did you like?',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: _save, child: const Text('Save review')),
            if (widget.canDelete)
              TextButton(
                onPressed: () =>
                    Navigator.pop(context, const _ReviewResult(delete: true)),
                child: const Text('Delete my review'),
              ),
          ],
        ),
      ),
    );
  }
}
