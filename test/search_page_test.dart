import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillsikka/core/network/api_client.dart';
import 'package:skillsikka/features/search/data/search_api.dart';
import 'package:skillsikka/features/search/presentation/search_page.dart';

import 'support/home_page_font_harness.dart';

void main() {
  installHomePageFontHarness();

  test('discover and results keep a missing rating off the card', () {
    final discover = SearchDiscover.fromJson({
      'recent_searches': <String>[],
      'trending_searches': ['Coding'],
      'popular_courses': [
        {
          'id': 8,
          'title': 'Algebra',
          'course_type': 'academic',
          'level': 'beginner',
          'average_rating': null,
          'thumbnail_url': '',
        },
      ],
      'trending_creators': [
        {
          'id': 4,
          'name': 'Dr. Anjali Sharma',
          'profile_photo_url': '',
          'qualification': 'PhD in Mathematics',
        },
      ],
    });

    expect(discover.trending, ['Coding']);
    expect(discover.courses.single.title, 'Algebra');
    expect(discover.courses.single.rating, isEmpty);
    expect(discover.courses.single.level, 'Beginner');
    expect(discover.creators.single.name, 'Dr. Anjali Sharma');

    final results = SearchResults.fromJson({
      'courses': [
        {
          'id': 9,
          'title': 'Heat, Light, and Sound',
          'course_type': 'academic',
          'level': 'beginner',
          'average_rating': 4.9,
          'thumbnail_url': '',
        },
      ],
      'creators': <Object>[],
      'shorts': [
        {
          'id': 3,
          'title': 'A short lesson',
          'caption': '',
          'video_url': '',
          'thumbnail_url': '',
          'instructor_name': 'Dr. Anjali Sharma',
        },
      ],
    });

    expect(results.courses.single.rating, '4.9');
    expect(results.shorts.single.shareTitle, 'A short lesson');
  });

  testWidgets('the search screen uses the server, then a typed query', (
    tester,
  ) async {
    final fake = _FakeSearch();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [searchApiProvider.overrideWithValue(fake)],
        child: const MaterialApp(home: SearchPage()),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Coding'), findsOneWidget);
    expect(find.text('Algebra'), findsOneWidget);
    expect(find.text('Dr. Anjali Sharma'), findsOneWidget);
    expect(find.text('Python Data Science'), findsNothing);
    expect(find.text('0.0'), findsNothing);

    await tester.enterText(find.byType(TextField), 'heat');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(fake.queries, ['heat']);
    expect(find.text('Heat, Light, and Sound'), findsOneWidget);
    expect(find.text('Algebra'), findsNothing);
  });
}

class _FakeSearch extends SearchApi {
  _FakeSearch() : super(ApiClient(Dio()));

  final queries = <String>[];

  @override
  Future<SearchDiscover> discover() async {
    return SearchDiscover.fromJson({
      'trending_searches': ['Coding'],
      'popular_courses': [
        {
          'id': 8,
          'title': 'Algebra',
          'course_type': 'academic',
          'level': 'beginner',
          'average_rating': null,
          'thumbnail_url': '',
        },
      ],
      'trending_creators': [
        {
          'id': 4,
          'name': 'Dr. Anjali Sharma',
          'profile_photo_url': '',
          'qualification': '',
        },
      ],
    });
  }

  @override
  Future<SearchResults> search(String query) async {
    queries.add(query);
    return SearchResults.fromJson({
      'courses': [
        {
          'id': 9,
          'title': 'Heat, Light, and Sound',
          'course_type': 'academic',
          'level': 'beginner',
          'average_rating': 4.9,
          'thumbnail_url': '',
        },
      ],
    });
  }
}
