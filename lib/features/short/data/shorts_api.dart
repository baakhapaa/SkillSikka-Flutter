import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/video/video_playback.dart';
import 'short.dart';

/// Reads and writes the Shorts feed.
///
/// `GET /shorts/` is a plain list. `feed` is `stem`, `for_you`, or `challenge`.
/// Likes, bookmarks, views, and comments are the student routes from the
/// shorts feed contract.
class ShortsApi {
  const ShortsApi(this._client);

  final ApiClient _client;

  Future<List<ShortVideoData>> list({
    String? feed,
    String? search,
    CancelToken? cancelToken,
  }) async {
    final body = await _client.get<Object>(
      '/shorts/',
      query: {'feed': ?feed, 'search': ?_query(search)},
      cancelToken: cancelToken,
    );
    return _shorts(body);
  }

  static List<ShortVideoData> _shorts(Object? body) {
    final rows = body is List
        ? body
        : body is Map && body['results'] is List
        ? body['results'] as List
        : const [];
    return [for (final row in rows) ?ShortVideoData.tryParse(row)];
  }

  /// Toggle. The body reports the new like state and count.
  Future<({bool isLiked, int likeCount})> toggleLike(int shortId) async {
    final body = await _client.post<Map<String, dynamic>>(
      '/student/shorts/$shortId/like/',
    );
    return (
      isLiked: body['is_liked'] == true,
      likeCount: body['like_count'] is int
          ? body['like_count'] as int
          : (body['like_count'] as num?)?.round() ?? 0,
    );
  }

  Future<bool> save(int shortId) async {
    final body = await _client.post<Map<String, dynamic>>(
      '/student/shorts/$shortId/save/',
    );
    return body['is_saved'] != false;
  }

  Future<void> unsave(int shortId) async {
    await _client.delete('/student/shorts/$shortId/save/');
  }

  /// Shorts this account has saved, newest save first.
  ///
  /// `GET /student/shorts/saved/`. The same row shape as the feed, so a saved
  /// short can be drawn with the same fields.
  Future<List<ShortVideoData>> saved({CancelToken? cancelToken}) async {
    final body = await _client.get<Object>(
      '/student/shorts/saved/',
      cancelToken: cancelToken,
    );
    return _shorts(body);
  }

  /// Best effort. Instructors are not allowed to record a view.
  Future<void> recordView(int shortId) async {
    try {
      await _client.post<Object?>('/student/shorts/$shortId/view/');
    } on Object {
      // A view is not required for the rest of the screen.
    }
  }

  Future<List<ShortComment>> comments(int shortId) async {
    final body = await _client.get<Object>(
      '/student/shorts/$shortId/comments/',
    );
    return _comments(body);
  }

  Future<List<ShortComment>> replies(int commentId) async {
    final body = await _client.get<Object>(
      '/shorts/comments/$commentId/replies/',
    );
    return _comments(body);
  }

  Future<ShortComment?> postComment(
    int shortId, {
    required String text,
    int? parentId,
  }) async {
    final body = await _client.post<Map<String, dynamic>>(
      '/student/shorts/$shortId/comments/',
      data: {'text': text, 'parent': ?parentId},
    );
    return ShortComment.tryParse(body);
  }

  Future<({bool isLiked, int likeCount})> toggleCommentLike(
    int commentId,
  ) async {
    final body = await _client.post<Map<String, dynamic>>(
      '/shorts/comments/$commentId/like/',
    );
    return (
      isLiked: body['is_liked'] == true,
      likeCount: body['like_count'] is int
          ? body['like_count'] as int
          : (body['like_count'] as num?)?.round() ?? 0,
    );
  }

  /// `POST /shorts/media/` — stores a gallery video or a cover and returns
  /// its absolute URL. The route is described in
  /// `docs/shorts-create-backend-gaps.md`; it is not on the server yet.
  Future<String> uploadMedia({
    required String path,
    required String fileName,
    required String kind,
  }) async {
    final body = await _client.postMultipart<Map<String, dynamic>>(
      '/shorts/media/',
      fields: {'kind': kind},
      files: {'file': await MultipartFile.fromFile(path, filename: fileName)},
    );
    final url = body['url'];
    if (url is! String || url.trim().isEmpty) {
      throw const ApiException(
        kind: ApiErrorKind.unknown,
        message: 'The server returned an unexpected response.',
      );
    }
    return url.trim();
  }

  /// Active learning interests that the STEM tab accepts.
  Future<List<ShortTopic>> stemTopics() async {
    final body = await _client.get<Object>('/learning-interests/');
    final rows = body is List
        ? body
        : body is Map && body['results'] is List
        ? body['results'] as List
        : const [];
    return [
      for (final row in rows)
        if (row is Map) ?ShortTopic.tryParse(row),
    ].where((topic) => stemTopicSlugs.contains(topic.slug)).toList();
  }

  /// Creates a short, or updates one already saved from this studio.
  ///
  /// Hashtags belong on [caption]. [courseId] is omitted when the instructor
  /// did not link a course. [publish] is `is_published`.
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
    final cover = thumbnailUrl?.trim();
    final data = <String, dynamic>{
      'title': title,
      'caption': caption,
      'video_url': videoUrl,
      'is_published': publish,
      'thumbnail_url': ?(cover == null || cover.isEmpty ? null : cover),
      'course': ?courseId,
      'cover_frame_seconds': ?coverFrameSeconds,
      // Null clears a topic on a later save. Omitting it would leave the old one.
      'topic': topicId,
    };
    final body = id == null
        ? await _client.post<Map<String, dynamic>>('/shorts/', data: data)
        : await _client.patch<Map<String, dynamic>>('/shorts/$id/', data: data);
    final saved = body['id'];
    if (saved is int) return saved;
    if (saved is num) return saved.toInt();
    throw const ApiException(
      kind: ApiErrorKind.unknown,
      message: 'The server returned an unexpected response.',
    );
  }

  static String? _query(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static List<ShortComment> _comments(Object? body) {
    final rows = body is List
        ? body
        : body is Map && body['results'] is List
        ? body['results'] as List
        : const [];
    return [for (final row in rows) ?ShortComment.tryParse(row)];
  }
}

final shortsApiProvider = Provider<ShortsApi>(
  (ref) => ShortsApi(ref.watch(apiClientProvider)),
);

/// The saved-shorts shelf.
///
/// One list for the profile and for See All. Saving or unsaving a short updates
/// it immediately, so the shelf does not wait for the next app launch.
class SavedShortsState {
  const SavedShortsState({
    this.shorts = const [],
    this.loading = false,
    this.loaded = false,
  });

  final List<ShortVideoData> shorts;
  final bool loading;
  final bool loaded;

  SavedShortsState copyWith({
    List<ShortVideoData>? shorts,
    bool? loading,
    bool? loaded,
  }) {
    return SavedShortsState(
      shorts: shorts ?? this.shorts,
      loading: loading ?? this.loading,
      loaded: loaded ?? this.loaded,
    );
  }
}

/// Topics the STEM feed keeps. Same slugs the server filters on.
const stemTopicSlugs = {
  'coding',
  'mathematics',
  'physics',
  'chemistry',
  'biology',
  'data-science',
  'ai-ml',
  'web-dev',
  'app-dev',
  'robotics',
  'electronics',
};

class ShortTopic {
  const ShortTopic({required this.id, required this.name, required this.slug});

  final int id;
  final String name;
  final String slug;

  static ShortTopic? tryParse(Map row) {
    final id = row['id'];
    final name = row['name'];
    final slug = row['slug'];
    if (id is! int || name is! String || slug is! String) return null;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    return ShortTopic(id: id, name: trimmed, slug: slug);
  }
}

class SavedShortsController extends Notifier<SavedShortsState> {
  /// Bumped by a save or an unsave so a refresh that started earlier cannot
  /// put a short back after the user just removed it.
  int _ticket = 0;

  @override
  SavedShortsState build() => const SavedShortsState();

  Future<void> refresh() async {
    if (runningWidgetTests) return;
    final ticket = ++_ticket;
    state = state.copyWith(loading: true);
    try {
      final shorts = await ref.read(shortsApiProvider).saved();
      if (ticket != _ticket) return;
      state = SavedShortsState(shorts: shorts, loaded: true);
    } on ApiException {
      if (ticket != _ticket) return;
      state = state.copyWith(loading: false, loaded: true);
    }
  }

  void remember(ShortVideoData short) {
    _ticket++;
    if (state.shorts.any((item) => item.id == short.id)) return;
    state = state.copyWith(
      shorts: [short.copyWith(isSaved: true), ...state.shorts],
      loaded: true,
    );
  }

  void forget(int id) {
    _ticket++;
    state = state.copyWith(
      shorts: [
        for (final short in state.shorts)
          if (short.id != id) short,
      ],
      loaded: true,
      loading: false,
    );
  }
}

final savedShortsProvider =
    NotifierProvider<SavedShortsController, SavedShortsState>(
      SavedShortsController.new,
    );
