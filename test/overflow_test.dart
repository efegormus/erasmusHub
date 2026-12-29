import 'package:erasmus_hub/features/matches/student_card.dart';
import 'package:erasmus_hub/features/places/place_detail_screen.dart';
import 'package:erasmus_hub/models/place.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/long_text_data.dart';
import 'support/fake_backend.dart';
import 'support/fake_match_repository.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_post_repository.dart';
import 'support/fake_preferences.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

/// Opens [path] on a small phone with very long names in every list.
Future<void> _open(
  WidgetTester tester,
  String path, {
  Size size = const Size(360, 640),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpApp(
    tester,
    path: path,
    profileRepository: FakeProfileRepository(profile: longProfile)
      ..others[longStudent.id] = longProfile,
    universityRepository: FakeUniversityRepository([longUniversity]),
    postRepository: FakePostRepository([longPost]),
    placeRepository: FakePlaceRepository([longPlace])
      ..reviews[longPlace.id] = [
        const PlaceReview(
          uid: longTextUid,
          rating: 4,
          authorName: longText,
          comment: longText,
        ),
      ],
    matchRepository: FakeMatchRepository([longStudent]),
    preferencesService: FakePreferencesService()..placesCity = longWord,
  );
}

/// Scrolls to the end, so parts below the first screen are laid out too.
Future<void> _scrollThrough(WidgetTester tester) async {
  final vertical = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  if (vertical.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    await tester.drag(
      vertical.first,
      const Offset(0, -400),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle();
}

void main() {
  const paths = [
    '/login',
    '/forgot-password',
    '/sign-up',
    '/sign-up/profile',
    '/verify-email',
    '/',
    '/universities/tu-delft',
    '/posts/post1',
    '/posts/new?universityId=tu-delft',
    '/places',
    '/places/new',
    '/matches',
    '/profile',
    '/profile/edit',
    '/profile/exchanges/new',
    '/add-university',
  ];
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(430, 932),
  ]) {
    for (final path in paths) {
      testWidgets('$path fits $size with enlarged text', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(tester, path: path);
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final path in ['/posts/post1', '/posts/new', '/profile/exchanges/new']) {
    testWidgets('$path fits with the keyboard visible', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, path: path);
      expect(tester.takeException(), isNull);
    });
  }

  const longTextPaths = [
    '/',
    '/universities/long',
    '/posts/long-post',
    '/posts/long-post/edit',
    '/posts/new?universityId=long',
    '/places',
    '/places/new',
    '/matches',
    '/students/long-student',
    '/profile',
    '/profile/edit',
    '/profile/posts',
    '/profile/exchanges/new',
    '/add-university',
  ];
  for (final path in longTextPaths) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$path fits long text on 360x640 at ${scale}x', (
        tester,
      ) async {
        await _open(tester, path, scale: scale);
        expect(tester.takeException(), isNull);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('A place with long text fits at ${scale}x', (tester) async {
      await _open(tester, '/places', scale: scale);
      final name = find.textContaining('International Faculty').first;
      await tester.ensureVisible(name);
      await tester.pumpAndSettle();
      // The name can be taller than the screen, so tap its first line.
      await tester.tapAt(tester.getTopLeft(name) + const Offset(20, 10));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceDetailScreen), findsOneWidget);
      await _scrollThrough(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A phone number is shown in full with large text', (
    tester,
  ) async {
    await _open(tester, '/profile', scale: 2);
    final phone = tester.renderObject<RenderParagraph>(
      find.text(longProfile.phone, skipOffstage: false),
    );
    expect(phone.didExceedMaxLines, isFalse);
    expect(phone.maxLines, isNull);
  });

  testWidgets('With large text the student name gets the full card width', (
    tester,
  ) async {
    await _open(tester, '/matches', scale: 2);
    final name = find.descendant(
      of: find.byType(StudentCard),
      matching: find.text(longStudent.name),
    );
    final label = find.descendant(
      of: find.byType(StudentCard),
      matching: find.byType(Chip),
    );
    expect(
      tester.getTopLeft(label).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(name).dy),
    );
  });
}
