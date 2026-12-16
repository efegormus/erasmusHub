import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../models/post.dart';
import '../../providers/post_provider.dart';
import '../../providers/session_provider.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';

/// Shows posts created by the currently signed-in profile, each with edit
/// and delete buttons.
class MyPostsScreen extends StatelessWidget {
  const MyPostsScreen({super.key});

  /// Asks first, then deletes the post with its comments.
  Future<void> _delete(BuildContext context, Post post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text(
          'The post and its comments will be removed. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<PostProvider>().deletePost(post.id);
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          message: 'Could not delete your post. Please try again.',
          isError: true,
        );
      }
      return;
    }
    if (context.mounted) {
      showAppSnackBar(context, message: 'Post deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PostProvider>();
    final posts = provider.myPosts;
    final uid = context.watch<SessionProvider>().session?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('My posts')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: provider.isLoading
                ? const LoadingView()
                : provider.error != null
                ? ErrorView(
                    title: "Could not load your posts",
                    onRetry: provider.retry,
                  )
                : posts.isEmpty
                ? const Center(
                    child: Text('You have not published any posts yet.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: posts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final post = posts[index];
                      return Card(
                        child: ListTile(
                          title: Text(post.title),
                          subtitle: Text(
                            '${post.universityName} · ${post.term}\n'
                            '${post.program.label}',
                          ),
                          isThreeLine: true,
                          onTap: () => context.push(AppRoutes.post(post.id)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Only the author may edit a post.
                              if (uid != null && post.authorId == uid)
                                IconButton(
                                  tooltip: 'Edit post',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () =>
                                      context.push(AppRoutes.editPost(post.id)),
                                ),
                              IconButton(
                                tooltip: 'Delete post',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(context, post),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
