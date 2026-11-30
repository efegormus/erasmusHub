import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// Works as a screen body or inside a bounded panel/list item.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = 'Loading…'});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(semanticsLabel: message),
          const SizedBox(height: AppSpacing.md),
          ExcludeSemantics(child: Text(message, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}
