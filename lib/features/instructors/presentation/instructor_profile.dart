import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skillsikka/core/network/api_error.dart';
import 'package:skillsikka/core/widgets/course_detail_view.dart';
import 'package:skillsikka/features/books/presentation/book_chrome.dart';
import 'package:skillsikka/features/bootcamp/presentation/bootcamp_page.dart';
import 'package:skillsikka/features/courses/presentation/course_details_page.dart';
import 'package:skillsikka/features/instructors/data/instructor_api.dart';
import 'package:skillsikka/features/profile/data/profile_bio.dart';
import 'package:skillsikka/features/premium_courses/presentation/premium_course_details_page.dart';
import 'package:skillsikka/features/skill_courses/presentation/skill_course_detail_page.dart';

const _bg = Color(0xFFFAF9F6);
const _ink = Color(0xFF111827);
const _gray = Color(0xFF4B5563);
const _softGray = Color(0xFF8D887F);
const _border = Color(0xFFEAEAEA);
const _yellow = Color(0xFFE6B800);
const _chipBg = Color(0xFFF2F1F7);

/// Opens the public instructor profile. Used by course pages' View profile.
void openInstructorProfile(BuildContext context, int instructorId) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => InstructorProfilePage(instructorId: instructorId),
    ),
  );
}

/// Cover, one title line, the price, and the card's own padding and border.
/// The See All grid and the profile strip share it, so a short phone cannot
/// clip the price and a wide card cannot grow an empty band under it.
const _taughtCardHeight = 90.0 + 8 + 16 + 6 + 15 + 8 + 2;

class InstructorProfilePage extends StatefulWidget {
  const InstructorProfilePage({super.key, this.instructorId, this.preview});

  final int? instructorId;
  final PublicInstructor? preview;

  @override
  State<InstructorProfilePage> createState() => _InstructorProfilePageState();
}

class _InstructorProfilePageState extends State<InstructorProfilePage> {
  InstructorProfile? _profile;

  @override
  void initState() {
    super.initState();
    final id = widget.instructorId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(id);
    });
  }

  Future<void> _load(int id) async {
    try {
      final profile = await ProviderScope.containerOf(
        context,
      ).read(instructorApiProvider).detail(id);
      if (mounted) setState(() => _profile = profile);
    } on ApiException {
      // The header from the card stays. The course rows stay empty.
    }
  }

  PublicInstructor? get _person => _profile?.instructor ?? widget.preview;

  bool get _sample => widget.instructorId == null;

  List<_CourseCard> get _premium {
    if (_sample) return _premiumCourses;
    return [
      for (final course
          in _profile?.premiumCourses ?? const <InstructorCourseCard>[])
        _CourseCard(
          image: course.image,
          title: course.title,
          price: course.priceLabel,
          id: course.id,
          courseType: course.courseType,
        ),
    ];
  }

  List<_CourseCard> get _taught {
    if (_sample) return _coursesByInstructor;
    return [
      for (final course in _profile?.courses ?? const <InstructorCourseCard>[])
        _CourseCard(
          image: course.image,
          title: course.title,
          price: course.priceLabel,
          id: course.id,
          courseType: course.courseType,
        ),
    ];
  }

  List<_PopularCourse> get _popular {
    if (_sample) return _popularCourses;
    return [
      for (final course
          in _profile?.popularCourses ?? const <InstructorCourseCard>[])
        _PopularCourse(
          image: course.image,
          title: course.title,
          rating: course.ratingLabel,
          level: course.level,
          id: course.id,
          courseType: course.courseType,
        ),
    ];
  }

  List<_Review> get _reviewCards {
    if (_sample) return _reviews;
    return [
      for (final review in _profile?.reviews ?? const <InstructorReviewCard>[])
        _Review(name: review.name, rating: review.rating, text: review.text),
    ];
  }

  static const _premiumCourses = <_CourseCard>[
    _CourseCard(
      image: 'assets/figma/instructorprofile/problem.png',
      title: 'The Art of Problem Solving',
      price: 'Rs.24.99',
    ),
    _CourseCard(
      image: 'assets/figma/instructorprofile/adobe-certified.png',
      title: 'Adobe Certified Foundations',
      price: 'Rs.19.99',
    ),
  ];

  static const _coursesByInstructor = <_CourseCard>[
    _CourseCard(
      image: 'assets/figma/instructorprofile/problem.png',
      title: 'The Art of Problem Solving',
      price: 'Rs.24.99',
    ),
    _CourseCard(
      image: 'assets/figma/instructorprofile/adobe.png',
      title: 'Adobe Certified Foundations',
      price: 'Rs.19.99',
    ),
    _CourseCard(
      image: 'assets/figma/instructorprofile/ds.png',
      title: 'Design Systems Fundamentals',
      price: 'Rs.21.99',
    ),
    _CourseCard(
      image: 'assets/figma/instructorprofile/art.png',
      title: 'Digital Art Masterclass',
      price: 'Rs.27.99',
    ),
  ];

  static const _popularCourses = <_PopularCourse>[
    _PopularCourse(
      image: 'assets/figma/instructorprofile/art.png',
      title: 'Python Data Science',
      rating: '4.8',
      level: 'Beginner',
    ),
    _PopularCourse(
      image: 'assets/figma/instructorprofile/ds.png',
      title: 'Python Data Science',
      rating: '4.8',
      level: 'Beginner',
    ),
  ];

  static const _reviews = <_Review>[
    _Review(
      name: 'Suman Shrestha',
      rating: '5',
      text:
          '"Prof. Shuvanga teaches in an incredibly visual and easy to understand manner."',
    ),
    _Review(
      name: 'Prerna Subedi',
      rating: '4.8',
      text:
          '"The art of problem solving totally changed how my son approaches difficult math."',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildScreenHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildProfileHeaderCard(),
                    _buildPremiumCourses(),
                    _buildPopularCourses(),
                    _buildCoursesByInstructor(),
                    _buildReviewsSection(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SCREEN HEADER
  // ─────────────────────────────────────────────────────────────
  Widget _buildScreenHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: _bg,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.maybePop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new,
                size: 16,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Instructor Profile',
              style: GoogleFonts.manrope(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _chipBg,
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Icon(Icons.share_outlined, size: 18, color: _ink),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // PROFILE HEADER CARD
  //   Matches the screenshot: avatar + name + title on top,
  //   3-column stats row with dividers, then Biography block —
  //   all inside ONE bordered white card.
  // ─────────────────────────────────────────────────────────────
  Widget _buildProfileHeaderCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Avatar + name + title ─────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipOval(
                child: BookCoverImage(
                  image: _sample
                      ? 'assets/figma/instructorprofile/adobe-certified.png'
                      : (_person?.photoUrl ?? ''),
                  width: 70,
                  height: 70,
                  fallback: Container(
                    width: 70,
                    height: 70,
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _sample ? 'Prof. Shuvanga Karki' : (_person?.name ?? ''),
                      style: GoogleFonts.manrope(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _sample
                          ? 'Adobe Certified Instructor & Illustrator'
                          : (_person?.specialty ?? ''),
                      style: GoogleFonts.figtree(fontSize: 13, color: _gray),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Stats row ─────────────────────────────────────
          Row(
            children: [
              _buildStat(
                _sample ? '915.2K' : compactCount(_person?.totalStudents ?? 0),
                'Students',
              ),
              _buildStatDivider(),
              _buildStat(
                _sample ? '40' : '${_person?.totalCourses ?? 0}',
                'Courses',
              ),
              _buildStatDivider(),
              _buildStat(
                _sample
                    ? '4.9'
                    : (_person?.hasRating == true
                          ? _person!.rating!.toStringAsFixed(1)
                          : '\u2014'),
                'Rating',
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Biography ─────────────────────────────────────
          Text(
            'Biography',
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            biographyText(_sample ? null : _profile?.bio),
            style: GoogleFonts.figtree(fontSize: 12, height: 1.5, color: _gray),
          ),
        ],
      ),
    );
  }

  Widget _buildStat(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: GoogleFonts.figtree(fontSize: 11, color: _gray)),
        ],
      ),
    );
  }

  Widget _buildStatDivider() {
    return Container(width: 1, height: 32, color: _border);
  }

  // ─────────────────────────────────────────────────────────────
  // PREMIUM COURSES
  // ─────────────────────────────────────────────────────────────
  Widget _buildPremiumCourses() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Premium Courses',
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _premium.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _buildPremiumCard(_premium[index]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumCard(_CourseCard course) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openCourse(course),
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: SizedBox(
                height: 100,
                width: double.infinity,
                child: BookCoverImage(
                  image: course.image,
                  width: 220,
                  height: 100,
                  fallback: Container(
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(
                      Icons.image,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    course.price,
                    style: GoogleFonts.figtree(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _yellow,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // COURSES BY THIS INSTRUCTOR
  // ─────────────────────────────────────────────────────────────
  Widget _buildCoursesByInstructor() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Courses by this Instructor',
                  style: GoogleFonts.manrope(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final courses = _taught;
                  if (courses.isEmpty) return;
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => _InstructorCoursesPage(
                        title: 'Courses by this Instructor',
                        courses: courses,
                        onOpen: _openCourse,
                      ),
                    ),
                  );
                },
                child: Text(
                  'See All (${_taught.length})',
                  style: GoogleFonts.figtree(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _gray,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: _taughtCardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _taught.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _buildCoursesByCard(_taught[index]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCourse(_CourseCard course) async {
    final id = course.id;
    if (id == null) return;
    final page = switch (course.courseType) {
      'premium' => PremiumCourseDetailsPage(courseId: id),
      'bootcamp' => IctBootcampPage(courseId: id, previewTitle: course.title),
      'skill' => SkillCourseDetailPage(course: _courseStub(course)),
      _ => CourseDetailPage(course: _courseStub(course)),
    };
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    final instructorId = widget.instructorId;
    if (instructorId != null && mounted) await _load(instructorId);
  }

  Widget _buildCoursesByCard(_CourseCard course) {
    return SizedBox(
      width: 164,
      child: _TaughtCourseCard(
        course: course,
        onTap: () => _openCourse(course),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // POPULAR COURSES
  // ─────────────────────────────────────────────────────────────
  Widget _buildPopularCourses() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Popular Courses',
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _popular.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _buildPopularCard(_popular[index]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularCard(_PopularCourse course) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final id = course.id;
        if (id == null) return;
        _openCourse(
          _CourseCard(
            image: course.image,
            title: course.title,
            price: '',
            id: id,
            courseType: course.courseType,
          ),
        );
      },
      child: Container(
        width: 240,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: SizedBox(
                // Keep the card content within the horizontal list's fixed
                // height, including the title, rating row, and card padding.
                height: 118,
                width: double.infinity,
                child: BookCoverImage(
                  image: course.image,
                  width: 220,
                  height: 118,
                  fallback: Container(
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(
                      Icons.image,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF282828),
                        height: 1.3,
                      ),
                    ),
                    // A one-line title used to leave the spare line under the
                    // rating. The spare stays between the title and the rating
                    // so every card's rating sits on the same line.
                    const Spacer(),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Image.asset(
                          'assets/figma/instructorprofile/star.png',
                          width: 11,
                          height: 11,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.star,
                            size: 11,
                            color: Color(0xFFFBBF24),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          course.rating,
                          style: GoogleFonts.figtree(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: _ink,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          course.level,
                          style: GoogleFonts.figtree(
                            fontSize: 11,
                            height: 1.2,
                            color: _softGray,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // STUDENT REVIEWS
  // ─────────────────────────────────────────────────────────────
  Widget _buildReviewsSection() {
    final reviews = _reviewCards;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Student Reviews',
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          if (reviews.isEmpty)
            _buildReviewsEmpty()
          else
            for (final review in reviews) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            review.name,
                            style: GoogleFonts.figtree(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                        ),
                        Image.asset(
                          'assets/figma/instructorprofile/star.png',
                          width: 14,
                          height: 14,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.star,
                            size: 14,
                            color: Color(0xFFFBBF24),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          review.rating,
                          style: GoogleFonts.figtree(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      review.text,
                      style: GoogleFonts.figtree(
                        fontSize: 12,
                        height: 1.4,
                        color: _gray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  /// Shown in place of the review cards when nobody has reviewed this
  /// instructor yet. Same white card as a review, so the section does not
  /// collapse into a blank gap under the heading.
  Widget _buildReviewsEmpty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF6D6),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.star_border_rounded,
              size: 22,
              color: _yellow,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No reviews yet',
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Reviews from students will show up here once someone finishes a course with this instructor.',
            textAlign: TextAlign.center,
            style: GoogleFonts.figtree(
              fontSize: 12,
              height: 1.45,
              color: _gray,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────────────────────
class _CourseCard {
  const _CourseCard({
    required this.image,
    required this.title,
    required this.price,
    this.id,
    this.courseType = '',
  });

  final int? id;
  final String courseType;
  final String image;
  final String title;
  final String price;
}

CourseDetailData _courseStub(_CourseCard course) {
  return CourseDetailData(
    id: course.id,
    courseType: course.courseType,
    image: course.image,
    title: course.title,
    subtitle: '',
    rating: '',
    level: '',
    category: '',
    ratingsCount: '',
    studentsEnrolled: '',
    instructorName: '',
    instructorAvatar: '',
    lastUpdated: '',
    languages: '',
    learningOutcomes: const [],
    curriculumSummary: '',
    modules: const [],
    includes: const [],
    requirements: const [],
    descriptionBlocks: const [],
    descriptionMoreBlocks: const [],
    instructors: const [],
    courseRating: '',
    ratingBars: const [],
    reviews: const [],
    totalTime: '',
    price: course.price,
    isPaid: course.price != 'Free',
  );
}

class _TaughtCourseCard extends StatelessWidget {
  const _TaughtCourseCard({required this.course, required this.onTap});

  final _CourseCard course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: SizedBox(
                height: 90,
                width: double.infinity,
                child: BookCoverImage(
                  image: course.image,
                  width: 164,
                  height: 90,
                  fallback: Container(
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(
                      Icons.image,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        course.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 15,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        course.price,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.figtree(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: _yellow,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstructorCoursesPage extends StatelessWidget {
  const _InstructorCoursesPage({
    required this.title,
    required this.courses,
    required this.onOpen,
  });

  final String title;
  final List<_CourseCard> courses;
  final void Function(_CourseCard course) onOpen;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: _bg,
                border: Border(bottom: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.maybePop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new,
                        size: 16,
                        color: _ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.manrope(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: _taughtCardHeight,
                ),
                itemCount: courses.length,
                itemBuilder: (context, index) {
                  final course = courses[index];
                  return _TaughtCourseCard(
                    course: course,
                    onTap: () => onOpen(course),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PopularCourse {
  const _PopularCourse({
    required this.image,
    required this.title,
    required this.rating,
    required this.level,
    this.id,
    this.courseType = '',
  });

  final String image;
  final String title;
  final String rating;
  final String level;
  final int? id;
  final String courseType;
}

class _Review {
  const _Review({required this.name, required this.rating, required this.text});

  final String name;
  final String rating;
  final String text;
}
