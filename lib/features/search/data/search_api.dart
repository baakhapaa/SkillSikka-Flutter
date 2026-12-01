import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/course_detail_view.dart';
import '../../courses/data/course_adapter.dart';
import '../../instructors/data/instructor_api.dart';
import '../../short/data/short.dart';

/// What `GET /search/discover/` shows before a query is typed.
class SearchDiscover {
  const SearchDiscover({
    this.recent = const [],
    this.trending = const [],
    this.courses = const [],
    this.creators = const [],
  });

  final List<String> recent;
  final List<String> trending;
  final List<CourseDetailData> courses;
  final List<PublicInstructor> creators;

  factory SearchDiscover.fromJson(Map<String, dynamic> json) {
    return SearchDiscover(
      recent: _strings(json['recent_searches']),
      trending: _strings(json['trending_searches']),
      courses: _courses(json['popular_courses']),
      creators: _creators(json['trending_creators']),
    );
  }
}

/// What `GET /search/?q=` returns after a query.
class SearchResults {
  const SearchResults({
    this.courses = const [],
    this.creators = const [],
    this.shorts = const [],
  });

  final List<CourseDetailData> courses;
  final List<PublicInstructor> creators;
  final List<ShortVideoData> shorts;

  bool get isEmpty =>
      courses.isEmpty && creators.isEmpty && shorts.isEmpty;

  factory SearchResults.fromJson(Map<String, dynamic> json) {
    return SearchResults(
      courses: _courses(json['courses']),
      creators: _creators(json['creators']),
      shorts: [
        for (final row in _asList(json['shorts']))
          if (ShortVideoData.tryParse(row) case final ShortVideoData short)
            short,
      ],
    );
  }
}

class SearchApi {
  const SearchApi(this._client);

  final ApiClient _client;

  Future<SearchDiscover> discover() async {
    final body = await _client.get<Map<String, dynamic>>('/search/discover/');
    return SearchDiscover.fromJson(body);
  }

  /// Does not send an empty query. The server records the first page.
  Future<SearchResults> search(String query) async {
    final text = query.trim();
    final body = await _client.get<Map<String, dynamic>>(
      '/search/',
      query: {'q': text},
    );
    return SearchResults.fromJson(body);
  }

  /// Removes one search from this user's history, in any capitalization.
  Future<List<String>> forget(String query) async {
    final body = await _client.deleteOptionalBody(
      '/search/recent/?q=${Uri.encodeQueryComponent(query)}',
    );
    if (body is Map) return _strings(body['recent_searches']);
    return const [];
  }
}

final searchApiProvider = Provider<SearchApi>(
  (ref) => SearchApi(ref.watch(apiClientProvider)),
);

List<String> _strings(Object? value) {
  return [
    for (final item in _asList(value))
      if (item is String && item.trim().isNotEmpty) item.trim(),
  ];
}

List<CourseDetailData> _courses(Object? value) {
  return [
    for (final row in _asList(value))
      if (row is Map) CourseMapper.summary(_stringKeyMap(row)),
  ];
}

List<PublicInstructor> _creators(Object? value) {
  return [
    for (final row in _asList(value))
      if (row is Map) PublicInstructor.fromJson(_stringKeyMap(row)),
  ];
}

List<Object?> _asList(Object? value) {
  if (value is List) return value;
  return const [];
}

Map<String, dynamic> _stringKeyMap(Map<dynamic, dynamic> row) {
  return row.map((key, value) => MapEntry(key.toString(), value));
}
