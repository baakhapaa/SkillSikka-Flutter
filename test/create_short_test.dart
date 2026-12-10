import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillsikka/core/network/api_client.dart';
import 'package:skillsikka/features/courses/data/course_summary.dart';
import 'package:skillsikka/features/home/presentation/home_page.dart';
import 'package:skillsikka/features/profile/data/profile_role.dart';
import 'package:skillsikka/features/profile/data/user_profile.dart';
import 'package:skillsikka/features/short/data/shorts_api.dart';
import 'package:skillsikka/features/short/presentation/create_short_page.dart';

import 'support/events_test_scope.dart';
import 'support/home_page_font_harness.dart';

void main() {
  installHomePageFontHarness();

  testWidgets('only an instructor gets the create menu', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      eventsTestScope(child: const MaterialApp(home: HomePage())),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Leaderboard'), findsOneWidget);
    expect(find.bySemanticsLabel('Create'), findsNothing);

    final scope = tester.element(find.byType(HomePage));
    ProviderScope.containerOf(
      scope,
    ).read(userProfileProvider.notifier).setRole(ProfileRole.instructor);
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Create'));
    await tester.pump();
    expect(find.text('Create Shorts'), findsOneWidget);
    expect(find.text('Create Course'), findsOneWidget);
    expect(find.text('Create Challenge'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('denied gallery access stays on the upload card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CreateShortPage(
          api: _FakeShorts(),
          requestAccess: () async => false,
          pickVideo: () async => const GalleryDenied(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('Deny'), findsOneWidget);
    await tester.tap(find.text('Deny'));
    await tester.pumpAndSettle();

    expect(find.text('Tap to upload Shorts'), findsNothing);
    expect(
      find.text('Allow access to your videos to upload a Short.'),
      findsOneWidget,
    );
    expect(find.text('NEXT →'), findsNothing);
  });

  testWidgets('a gallery video can be published with its course', (
    tester,
  ) async {
    final api = _FakeShorts();
    await tester.pumpWidget(
      MaterialApp(
        home: CreateShortPage(
          api: api,
          requestAccess: () async => true,
          courses: const [
            CourseSummary(
              id: 9,
              title: 'Algebra',
              isPublished: true,
              isPaid: false,
            ),
          ],
          pickVideo: () async => const GalleryChosen(
            PickedShortVideo(
              path: 'clip.mp4',
              name: 'clip.mp4',
              sizeBytes: 2048,
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(find.text('SAVE DRAFT'), findsOneWidget);
    expect(find.text('NEXT →'), findsOneWidget);

    await tester.tap(find.text('NEXT →'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('short-title')), 'A short');
    await tester.enterText(
      find.byKey(const Key('short-caption')),
      'Heat moves.',
    );
    await tester.scrollUntilVisible(
      find.text('Select from your published courses...'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Select from your published courses...'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Algebra'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Algebra'));
    await tester.pump();
    await tester.tap(find.text('PUBLISH SHORT'));
    await tester.pump();
    await tester.pump();

    expect(api.uploads, ['video']);
    expect(api.saves, hasLength(1));
    expect(api.saves.single.publish, isTrue);
    expect(api.saves.single.title, 'A short');
    expect(api.saves.single.caption, 'Heat moves.');
    expect(api.saves.single.videoUrl, 'https://cdn.example/video.mp4');
    expect(api.saves.single.courseId, 9);
  });
}

class _SavedShort {
  const _SavedShort({
    required this.title,
    required this.caption,
    required this.videoUrl,
    required this.courseId,
    required this.publish,
  });

  final String title;
  final String caption;
  final String videoUrl;
  final int? courseId;
  final bool publish;
}

class _FakeShorts extends ShortsApi {
  _FakeShorts() : super(ApiClient(Dio()));

  final uploads = <String>[];
  final saves = <_SavedShort>[];

  @override
  Future<String> uploadMedia({
    required String path,
    required String fileName,
    required String kind,
  }) async {
    uploads.add(kind);
    return 'https://cdn.example/$kind.mp4';
  }

  @override
  Future<int> saveShort({
    int? id,
    required String title,
    required String caption,
    required String videoUrl,
    String? thumbnailUrl,
    int? courseId,
    int? coverFrameSeconds,
    int? topicId,
    required bool publish,
  }) async {
    saves.add(
      _SavedShort(
        title: title,
        caption: caption,
        videoUrl: videoUrl,
        courseId: courseId,
        publish: publish,
      ),
    );
    return id ?? 4;
  }

  @override
  Future<List<ShortTopic>> stemTopics() async => const [];
}
