import 'package:flutter_test/flutter_test.dart';
import 'package:skillsikka/features/instructors/data/instructor_api.dart';

void main() {
  test('a top-instructor row fills the existing card', () {
    final instructor = PublicInstructor.fromJson({
      'id': 4,
      'name': 'Dr. Sarah Pakhrin',
      'profile_photo_url': 'https://cdn.example.com/sarah.png',
      'qualification': 'PhD in Pure Mathematics',
      'subject_expertise': 'Mathematics',
      'average_rating': 4.8,
      'review_count': 12,
      'total_students': 124500,
      'total_courses': 12,
      'categories': ['Mathematics', 'Programming'],
    });

    expect(instructor.specialty, 'PhD in Pure Mathematics');
    expect(instructor.studentsLabel, '124,500 students');
    expect(instructor.coursesLabel, '12 courses');
    expect(instructor.hasRating, isTrue);
    expect(instructor.matchesCategory('Mathematics'), isTrue);
    expect(instructor.matchesCategory('Science'), isFalse);
    expect(instructor.matchesCategory('All'), isTrue);
    expect(instructor.matchesSearch('sarah'), isTrue);
  });

  test('a chip matches nothing until categories are sent', () {
    final instructor = PublicInstructor.fromJson({
      'id': 5,
      'name': 'Alexa Thapa',
      'qualification': 'Senior Python Developer',
      'average_rating': null,
      'total_students': 10,
      'total_courses': 1,
    });

    expect(instructor.hasRating, isFalse);
    expect(instructor.matchesCategory('Programming'), isFalse);
    expect(instructor.matchesCategory('All'), isTrue);
  });
}
