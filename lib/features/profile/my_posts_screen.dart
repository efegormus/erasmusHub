import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../providers/post_provider.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';

/// Shows posts created by the currently signed-in profile.
class MyPostsScreen extends StatelessWidget {
  const MyPostsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PostProvider>();
    final posts = provider.myPosts;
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
