import 'empty_view.dart';

/// Compatibility name for existing Home/university screens.
/// New features should use [EmptyView].
class EmptyState extends EmptyView {
  const EmptyState({
    super.key,
    required super.icon,
    required super.message,
    super.title,
    super.actionLabel,
    super.onAction,
  });
}
