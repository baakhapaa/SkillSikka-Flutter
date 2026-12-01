import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// A verified instructor from `GET /instructors/top/`.
class PublicInstructor {
  const PublicInstructor({
    required this.id,
    required this.name,
    required this.photoUrl,
    required this.qualification,
    required this.subjectExpertise,
    required this.rating,
    required this.totalStudents,
    required this.totalCourses,
    required this.categories,
  });

  final int id;
  final String name;
  final String photoUrl;
  final String qualification;
  final String subjectExpertise;
  final double? rating;
  final int totalStudents;
  final int totalCourses;

  /// Subject, skill, and premium names from published courses. Empty until
  /// the list endpoint sends them.
  final List<String> categories;

  bool get hasRating => rating != null && rating! > 0;

  /// The line under the name. Qualification first, then subject expertise.
  String get specialty {
    if (qualification.trim().isNotEmpty) return qualification.trim();
    return subjectExpertise.trim();
  }

  String get studentsLabel => '${_grouped(totalStudents)} students';

  String get coursesLabel {
    final count = totalCourses;
    return count == 1 ? '1 course' : '${_grouped(count)} courses';
  }

  bool matchesSearch(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final hay = '$name $qualification $subjectExpertise'.toLowerCase();
    return hay.contains(needle);
  }

  /// [label] is a chip. All keeps everyone. Any other chip needs [categories].
  bool matchesCategory(String label) {
    if (label == 'All') return true;
    final needle = label.trim().toLowerCase();
    for (final category in categories) {
      if (category.trim().toLowerCase() == needle) return true;
    }
    return false;
  }

  factory PublicInstructor.fromJson(Map<String, dynamic> row) {
    return PublicInstructor(
      id: _asInt(row['id']) ?? 0,
      name: _asString(row['name']) ?? '',
      photoUrl: _asString(row['profile_photo_url']) ?? '',
      qualification: _asString(row['qualification']) ?? '',
      subjectExpertise: _asString(row['subject_expertise']) ?? '',
      rating: _asDouble(row['average_rating']),
      totalStudents: _asInt(row['total_students']) ?? 0,
      totalCourses: _asInt(row['total_courses']) ?? 0,
      categories: [
        for (final item in _asList(row['categories']))
          if (item is String && item.trim().isNotEmpty) item,
      ],
    );
  }
}

class InstructorCourseCard {
  const InstructorCourseCard({
    required this.id,
    required this.title,
    required this.image,
    required this.priceLabel,
    required this.ratingLabel,
    required this.level,
    required this.courseType,
  });

  final int id;
  final String title;
  final String image;
  final String priceLabel;
  final String ratingLabel;
  final String level;
  final String courseType;

  factory InstructorCourseCard.fromJson(Map<String, dynamic> row) {
    final price = _asDouble(row['price']);
    final paid = row['is_paid'] == true;
    final rating = _asDouble(row['average_rating']);
    return InstructorCourseCard(
      id: _asInt(row['id']) ?? 0,
      title: _asString(row['title']) ?? '',
      image: _asString(row['thumbnail_url']) ?? '',
      priceLabel: !paid || price == null || price == 0
          ? 'Free'
          : 'Rs.${_money(price)}',
      ratingLabel: rating == null || rating == 0
          ? ''
          : rating.toStringAsFixed(1),
      level: _titleCase(_asString(row['level']) ?? ''),
      courseType: _asString(row['course_type']) ?? '',
    );
  }
}

class InstructorReviewCard {
  const InstructorReviewCard({
    required this.name,
    required this.rating,
    required this.text,
  });

  final String name;
  final String rating;
  final String text;

  factory InstructorReviewCard.fromJson(Map<String, dynamic> row) {
    final student = row['student'];
    final name = student is Map
        ? _asString(student['name']) ?? ''
        : '';
    return InstructorReviewCard(
      name: name,
      rating: '${_asInt(row['rating']) ?? 0}',
      text: _asString(row['review']) ?? '',
    );
  }
}

class InstructorProfile {
  const InstructorProfile({
    required this.instructor,
    required this.bio,
    required this.premiumCourses,
    required this.courses,
    required this.popularCourses,
    required this.reviews,
  });

  final PublicInstructor instructor;
  final String bio;
  final List<InstructorCourseCard> premiumCourses;
  final List<InstructorCourseCard> courses;
  final List<InstructorCourseCard> popularCourses;
  final List<InstructorReviewCard> reviews;

  factory InstructorProfile.fromJson(Map<String, dynamic> row) {
    return InstructorProfile(
      instructor: PublicInstructor.fromJson(row),
      bio: _asString(row['bio']) ?? '',
      premiumCourses: _courses(row['premium_courses']),
      courses: _courses(row['courses']),
      popularCourses: _courses(row['popular_courses']),
      reviews: [
        for (final item in _asList(row['recent_reviews']))
          if (item is Map) InstructorReviewCard.fromJson(_stringKeyMap(item)),
      ],
    );
  }
}

class InstructorApi {
  const InstructorApi(this._client);

  final ApiClient _client;

  Future<List<PublicInstructor>> top() async {
    final body = await _client.get<dynamic>('/instructors/top/');
    final rows = body is Map && body['results'] is List
        ? body['results'] as List
        : body is List
        ? body
        : const [];
    return [
      for (final row in rows)
        if (row is Map) PublicInstructor.fromJson(_stringKeyMap(row)),
    ];
  }

  Future<InstructorProfile> detail(int id) async {
    final body = await _client.get<Map<String, dynamic>>(
      '/instructors/$id/',
    );
    return InstructorProfile.fromJson(body);
  }
}

final instructorApiProvider = Provider<InstructorApi>(
  (ref) => InstructorApi(ref.watch(apiClientProvider)),
);

final topInstructorsProvider = FutureProvider<List<PublicInstructor>>((ref) {
  return ref.watch(instructorApiProvider).top();
});

List<InstructorCourseCard> _courses(Object? value) {
  return [
    for (final item in _asList(value))
      if (item is Map) InstructorCourseCard.fromJson(_stringKeyMap(item)),
  ];
}

String _grouped(int value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
    buffer.write(text[i]);
  }
  return buffer.toString();
}

String _money(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(2);
}

String _titleCase(String value) {
  final text = value.trim();
  if (text.isEmpty) return '';
  return text[0].toUpperCase() + text.substring(1);
}

String compactCount(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
  return '$value';
}

Map<String, dynamic> _stringKeyMap(Map<dynamic, dynamic> row) {
  return row.map((key, value) => MapEntry(key.toString(), value));
}

List<Object?> _asList(Object? value) {
  if (value is List) return value;
  return const [];
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String? _asString(Object? value) {
  if (value is! String) return null;
  return value;
}
