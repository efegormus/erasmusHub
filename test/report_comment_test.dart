import 'package:erasmus_hub/features/posts/widgets/report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/posts_data.dart';
import 'support/fake_post_repository.dart';
import 'support/pump_app.dart';

/// Opens Post detail, then the report dialog, and picks [reason].
Future<FakePostRepository> openReport(
  WidgetTester tester, {
  String reason = 'Inaccurate',
}) async {
  final posts = FakePostRepository(placeholderPosts);
  await pumpApp(tester, path: '/posts/post1', postRepository: posts);
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Report').last);
  await tester.pumpAndSettle();
  expect(find.text('Report this post?'), findsOneWidget);
  await tester.tap(find.text(reason));
  await tester.pumpAndSettle();
  return posts;
}

/// The comment field inside the report dialog.
Finder get commentField => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

Future<void> sendReport(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Report'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('The written comment is sent with the report', (tester) async {
    final posts = await openReport(tester);
    expect(find.text('Comment (optional)'), findsOneWidget);
    await tester.enterText(
      commentField,
      '  The dates in this post are wrong.  ',
    );
    await sendReport(tester);
    expect(posts.reports.single, (
      postId: 'post1',
      reporterId: 'test-user',
      reason: 'Inaccurate',
      comment: 'The dates in this post are wrong.',
    ));
    expect(
      find.text('Thanks. Moderators will review this post.'),
      findsOneWidget,
    );
  });

  testWidgets('An empty comment is not sent', (tester) async {
    final posts = await openReport(tester, reason: 'Spam');
    await tester.enterText(commentField, '   ');
    await sendReport(tester);
    expect(posts.reports.single.reason, 'Spam');
    expect(posts.reports.single.comment, isNull);
  });

  testWidgets('The comment stops at 500 characters', (tester) async {
    final posts = await openReport(tester);
    await tester.enterText(commentField, 'a' * 600);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(commentField);
    expect(field.maxLength, kReportCommentMaxLength);
    expect(field.controller!.text.length, kReportCommentMaxLength);
    expect(find.text('500/500'), findsOneWidget);
    await sendReport(tester);
    expect(posts.reports.single.comment, 'a' * kReportCommentMaxLength);
  });
}
