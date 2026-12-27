import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/post_permissions.dart';
import '../../models/post.dart';
import '../../models/university.dart';
import '../../providers/profile_provider.dart';
import '../../providers/university_detail_provider.dart';
import '../../services/repositories/post_repository.dart';
import '../../services/repositories/university_repository.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/star_rating.dart';
import 'widgets/rating_bar_row.dart';
import 'widgets/university_image.dart';

/// University detail (screen 07): banner, average ratings per category,
/// posts about the university and a "Write post" action. The action is only
/// shown to students who may write about this university (see
/// canPostAbout); the others see a short reason instead.
/// The university comes from UniversityRepository and its posts from
/// PostRepository, both through a UniversityDetailProvider owned by this page.
class UniversityDetailScreen extends StatelessWidget {
  const UniversityDetailScreen({super.key, required this.universityId});

  final String universityId;

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<UniversityDetailProvider>(
        create: (context) => UniversityDetailProvider(
          universityId,
          context.read<UniversityRepository>(),
          context.read<PostRepository>(),
        ),
        child: _UniversityDetailView(universityId: universityId),
      );
}

class _UniversityDetailView extends StatefulWidget {
  const _UniversityDetailView({required this.universityId});

  final String universityId;

  @override
  State<_UniversityDetailView> createState() => _UniversityDetailViewState();
}

class _UniversityDetailViewState extends State<_UniversityDetailView> {
  bool _showPlaces = false;

  Future<void> _openPost(String postId) async {
    final detail = context.read<UniversityDetailProvider>();
    await context.push(AppRoutes.post(postId));
    // Comment counts may have changed on the post page.
    if (mounted) detail.reloadPosts();
  }

  Future<void> _writePost() async {
    final detail = context.read<UniversityDetailProvider>();
    await context.push(AppRoutes.newPost(widget.universityId));
    if (mounted) detail.reloadPosts();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Scaffold _message(Widget body) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: _back),
      title: const Text('University detail'),
    ),
    body: SafeArea(child: body),
  );

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<UniversityDetailProvider>();
    if (detail.isLoading) {
      return _message(const LoadingView(message: 'Loading university…'));
    }
    if (detail.error != null) {
      return _message(
        ErrorView(
          title: 'Could not load this university',
          message: 'Check your connection and try again.',
          onRetry: detail.load,
        ),
      );
    }
    final university = detail.university;
    if (university == null) {
      return _message(
        EmptyView(
          icon: Icons.account_balance_outlined,
          message: 'This university is not available.',
          actionLabel: 'Back to Home',
          onAction: () => context.go(AppRoutes.home),
        ),
      );
    }
    final posts = detail.posts;
    final profiles = context.watch<ProfileProvider>();
    final canPost = canPostAbout(profiles.profile, university.name);
    // Wait for the profile before telling the user they cannot post.
    final showPostReason = !canPost && !profiles.isLoading;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _back),
        title: Text(university.name),
      ),
      floatingActionButton: canPost
          ? FloatingActionButton.extended(
              heroTag: 'university-write-post',
              onPressed: _writePost,
              icon: const Icon(Icons.add),
              label: const Text('Write post'),
            )
          : null,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              // Bottom padding keeps the last card above the FAB.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xxl * 2,
              ),
              children: [
                _Header(university: university, detail: detail),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: const Text('Posts'),
                      selected: !_showPlaces,
                      onSelected: (_) => setState(() => _showPlaces = false),
                    ),
                    ChoiceChip(
                      label: const Text('Places'),
                      selected: _showPlaces,
                      onSelected: (_) => setState(() => _showPlaces = true),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (showPostReason) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          kPostNotAllowedMessage,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_showPlaces)
                  EmptyView(
                    icon: Icons.place_outlined,
                    message:
                        'Cafés, food and sights in ${university.city} '
                        'are rated on the Places tab.',
                    actionLabel: 'Open Places',
                    onAction: () => context.go(AppRoutes.places),
                  )
                // Posts that were already loaded stay on screen while they are
                // read again or when that fails.
                else if (detail.postsLoading && posts.isEmpty)
                  const LoadingView(message: 'Loading posts…')
                else if (detail.postsError != null && posts.isEmpty)
                  ErrorView(
                    title: 'Could not load posts',
                    message: 'Check your connection and try again.',
                    onRetry: detail.reloadPosts,
                  )
                else if (posts.isEmpty)
                  const EmptyView(
                    icon: Icons.edit_note,
                    message:
                        'No posts yet. Be the first to share your '
                        'experience.',
                  )
                else
                  for (final post in posts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _PostSummaryCard(
                        post: post,
                        comments: detail.commentCount(post.id),
                        onTap: () => _openPost(post.id),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Great courses, hard housing / Onur · Fall 2025 · 2 comments"
class _PostSummaryCard extends StatelessWidget {
  const _PostSummaryCard({
    required this.post,
    required this.comments,
    required this.onTap,
  });

  final Post post;

  /// Null while the number is unknown; it is then left out.
  final int? comments;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            post.title,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              post.author,
              post.term,
              if (comments != null)
                comments == 1 ? '1 comment' : '$comments comments',
            ].join(' · '),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.university, required this.detail});

  final University university;
  final UniversityDetailProvider detail;

  @override
  Widget build(BuildContext context) {
    final average = detail.overallAverage;
    final postCount = detail.posts.length;
    final secondary = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 2,
          child: UniversityImage(imageUrl: university.imageUrl, iconSize: 48),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(university.location, style: secondary),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              average == null ? '–' : average.toStringAsFixed(1),
              style: AppTextStyles.heading.copyWith(
                fontSize: 32,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            StarRating(value: average ?? 0, size: 20),
            Text(
              postCount == 1 ? '· 1 post' : '· $postCount posts',
              style: secondary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final category in RatingCategory.values)
          RatingBarRow(
            label: category.label,
            average: detail.categoryAverage(category),
          ),
      ],
    );
  }
}
