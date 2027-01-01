import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/comment.dart';
import '../../models/post.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/session_provider.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import 'post_error_message.dart';
import 'widgets/comment_tile.dart';
import 'widgets/rating_row.dart';
import 'widgets/report_dialog.dart';

/// Post detail (screen 08): ratings, courses, tip and comments, read live
/// from Firestore through PostProvider. The author also gets an edit button.
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

/// The longest comment a student can write, the same as in a report.
const int _commentMaxLength = 500;

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _commentController = TextEditingController();
  late Stream<Post?> _post;

  /// The last version that was read; it stays on screen when a later read
  /// fails, e.g. without a connection.
  Post? _loaded;
  bool _isSending = false;
  bool _isReporting = false;

  @override
  void initState() {
    super.initState();
    _post = context.read<PostProvider>().watchPost(widget.postId);
  }

  @override
  void didUpdateWidget(PostDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.postId != widget.postId) {
      _loaded = null;
      _post = context.read<PostProvider>().watchPost(widget.postId);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _retry() => setState(
    () => _post = context.read<PostProvider>().watchPost(widget.postId),
  );

  bool get _canSend => !_isSending && _commentController.text.trim().isNotEmpty;

  Future<void> _addComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSending) return;
    final session = context.read<SessionProvider>().session;
    if (session == null) {
      showAppSnackBar(
        context,
        message: 'Please sign in again to comment.',
        isError: true,
      );
      return;
    }
    final name = context.read<ProfileProvider>().profile?.name ?? '';
    final posts = context.read<PostProvider>();
    setState(() => _isSending = true);
    try {
      await posts.addComment(
        widget.postId,
        Comment(
          // Firestore picks the real id when the comment is saved.
          id: '',
          author: name.isEmpty ? 'Student' : name,
          authorId: session.uid,
          text: text,
        ),
      );
      if (mounted) _commentController.clear();
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: postErrorMessage(
            error,
            'Could not send your comment. Please try again.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _report() async {
    final report = await showReportDialog(context);
    if (report == null || !mounted) return;
    final session = context.read<SessionProvider>().session;
    if (session == null) {
      showAppSnackBar(
        context,
        message: 'Please sign in again to report.',
        isError: true,
      );
      return;
    }
    setState(() => _isReporting = true);
    try {
      await context.read<PostProvider>().reportPost(
        postId: widget.postId,
        reporterId: session.uid,
        reason: report.reason,
        comment: report.comment.isEmpty ? null : report.comment,
      );
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: postErrorMessage(
            error,
            'Could not send your report. Please try again.',
          ),
          isError: true,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _isReporting = false);
    }
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: 'Thanks. Moderators will review this post.',
    );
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
      title: const Text('Post'),
    ),
    body: body,
  );

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<SessionProvider>().session?.uid;
    return _buildStream(uid);
  }

  Widget _buildStream(String? uid) => StreamBuilder<Post?>(
    stream: _post,
    builder: (context, snapshot) {
      if (snapshot.hasData) _loaded = snapshot.data;
      final loaded = _loaded;
      if (snapshot.hasError) {
        if (loaded != null) return _buildPost(loaded, uid);
        return _message(
          ErrorView(
            title: 'Could not load this post',
            message: 'Check your connection and try again.',
            onRetry: _retry,
          ),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return _message(const LoadingView(message: 'Loading post…'));
      }
      final post = snapshot.data;
      if (post == null) {
        return _message(
          const Center(child: Text('This post is not available.')),
        );
      }
      return _buildPost(post, uid);
    },
  );

  Widget _buildPost(Post post, String? uid) {
    final isAuthor = uid != null && post.authorId == uid;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _back),
        title: Text(post.universityName),
        actions: [
          if (isAuthor)
            IconButton(
              tooltip: 'Edit post',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(AppRoutes.editPost(post.id)),
            ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            enabled: !_isReporting,
            onSelected: (_) => _report(),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'report', child: Text('Report')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      _PostCard(post: post),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Comments (${post.comments.length})',
                        style: AppTextStyles.title,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (post.comments.isEmpty)
                        Text(
                          'No comments yet. Be the first to ask something.',
                          style: AppTextStyles.body.copyWith(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      for (final comment in post.comments)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: CommentTile(comment: comment),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: TextField(
                    controller: _commentController,
                    textInputAction: TextInputAction.send,
                    maxLength: _commentMaxLength,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addComment(),
                    decoration: InputDecoration(
                      hintText: 'Write a comment…',
                      counterText: '',
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      suffixIcon: IconButton(
                        tooltip: 'Send comment',
                        icon: const Icon(Icons.send),
                        onPressed: _canSend ? _addComment : null,
                      ),
                    ),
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

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(post.title, style: AppTextStyles.title),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${post.author} · ${post.term} · ${post.major}',
          style: AppTextStyles.label.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final category in RatingCategory.values)
          RatingRow(label: category.label, value: post.ratingFor(category)),
        const SizedBox(height: AppSpacing.sm),
        if (post.courses.isNotEmpty)
          Text(
            'Courses: ${post.courses.join(', ')}',
            style: AppTextStyles.label.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        if (post.tip.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tip: ${post.tip}',
            style: AppTextStyles.label.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}
