import 'package:erasmus_hub/core/theme/app_theme.dart';
import 'package:erasmus_hub/shared/widgets/app_snack_bar.dart';
import 'package:erasmus_hub/shared/widgets/empty_state.dart';
import 'package:erasmus_hub/shared/widgets/empty_view.dart';
import 'package:erasmus_hub/shared/widgets/error_view.dart';
import 'package:erasmus_hub/shared/widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget screen(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('Loading state labels its progress indicator', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      screen(const LoadingView(message: 'Loading posts')),
    );
    expect(find.bySemanticsLabel('Loading posts'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Empty state supports optional action and the legacy name', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      screen(
        EmptyView(
          message: 'No posts yet',
          actionLabel: 'Write post',
          onAction: () => calls++,
        ),
      ),
    );
    await tester.tap(find.text('Write post'));
    expect(calls, 1);
    await tester.pumpWidget(
      screen(
        const EmptyState(
          icon: Icons.search_off,
          message: 'No universities found',
        ),
      ),
    );
    expect(find.text('No universities found'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('Error retry is optional and invokes the supplied action', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(screen(ErrorView(onRetry: () => calls++)));
    await tester.tap(find.text('Try again'));
    expect(calls, 1);
    await tester.pumpWidget(screen(const ErrorView()));
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('Feedback fits small panels with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 240);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final child in [
      const LoadingView(),
      EmptyView(
        message: 'No results found for your search.',
        actionLabel: 'Reset search',
        onAction: () {},
      ),
      ErrorView(onRetry: () {}),
    ]) {
      await tester.pumpWidget(screen(child));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Snackbar replaces stale messages and preserves Undo', (
    tester,
  ) async {
    late BuildContext context;
    var undone = false;
    await tester.pumpWidget(
      screen(
        Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    showAppSnackBar(context, message: 'Old message');
    await tester.pumpAndSettle();
    showAppSnackBar(
      context,
      message: 'Removed',
      action: SnackBarAction(label: 'Undo', onPressed: () => undone = true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Old message'), findsNothing);
    expect(find.text('Removed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, isTrue);
    expect(find.text('Removed'), findsNothing);
    showAppSnackBar(context, message: 'Could not save', isError: true);
    await tester.pumpAndSettle();
    expect(find.text('Could not save'), findsOneWidget);
  });
}
