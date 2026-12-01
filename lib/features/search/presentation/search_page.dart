import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/api_error.dart';
import '../../../core/widgets/course_detail_view.dart';
import '../../../core/widgets/course_image.dart';
import '../../books/presentation/book_chrome.dart';
import '../../bootcamp/presentation/bootcamp_page.dart';
import '../../courses/presentation/course_details_page.dart';
import '../../instructors/data/instructor_api.dart';
import '../../instructors/presentation/instructor_profile.dart';
import '../../premium_courses/presentation/premium_course_details_page.dart';
import '../../short/data/short.dart';
import '../../short/presentation/short_page.dart';
import '../../skill_courses/presentation/skill_course_detail_page.dart';
import '../data/search_api.dart';

const _bg = Color(0xFFFAF9F6);
const _ink = Color(0xFF111827);
const _gray = Color(0xFF6B7280);
const _softGray = Color(0xFF8D887F);
const _border = Color(0xFFE5E7EB);

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchFocused = false;

  SearchDiscover? _discover;
  SearchResults? _results;
  bool _loadingDiscover = true;
  bool _searching = false;
  String? _error;
  String _query = '';
  int _generation = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onFocusChanged);
    _searchController.addListener(_onQueryChanged);
    // Auto-open the keyboard once on first frame.
    // We do NOT use `autofocus: true` on the TextField because that
    // re-requests focus on every rebuild, which fights the Cancel button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _searchFocus.requestFocus();
      _loadDiscover();
    });
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() => _searchFocused = _searchFocus.hasFocus);
  }

  void _onQueryChanged() {
    final text = _searchController.text;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      final query = text.trim();
      if (!mounted) return;
      if (query.isEmpty) {
        _generation++;
        setState(() {
          _query = '';
          _results = null;
          _searching = false;
          _error = null;
        });
        return;
      }
      _runSearch(query);
    });
  }

  Future<void> _loadDiscover() async {
    try {
      final discover = await ref.read(searchApiProvider).discover();
      if (!mounted) return;
      setState(() {
        _discover = discover;
        _loadingDiscover = false;
        _error = null;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() {
        _loadingDiscover = false;
        _error = 'Search could not be loaded.';
      });
    }
  }

  Future<void> _runSearch(String query) async {
    final generation = ++_generation;
    setState(() {
      _query = query;
      _searching = true;
      _error = null;
    });
    try {
      final results = await ref.read(searchApiProvider).search(query);
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } on ApiException {
      if (!mounted || generation != _generation) return;
      setState(() {
        _searching = false;
        _error = 'Search could not be loaded.';
      });
    }
  }

  void _searchFor(String text) {
    _debounce?.cancel();
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _searchFocus.requestFocus();
    _runSearch(text.trim());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.removeListener(_onFocusChanged);
    _searchController.removeListener(_onQueryChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Dismisses the keyboard and flips the UI back to idle.
  /// Belt-and-suspenders: unfocus the field, unfocus the whole scope,
  /// and force a rebuild so the Cancel button disappears immediately.
  void _exitSearch() {
    _searchFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    if (mounted) {
      setState(() => _searchFocused = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildSearchRow(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 24),
                child: _query.isEmpty ? _buildDiscover() : _buildResults(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscover() {
    final discover = _discover;
    if (_loadingDiscover || discover == null && _error == null) {
      return const SizedBox(height: 160);
    }
    if (_error != null && discover == null) return _message(_error!);
    final data = discover;
    if (data == null) return const SizedBox(height: 160);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.recent.isNotEmpty) _buildChips('Recent Searches', data.recent),
        if (data.trending.isNotEmpty)
          _buildChips('Trending Searches', data.trending),
        if (data.courses.isNotEmpty) _buildPopularCourses(data.courses),
        if (data.creators.isNotEmpty) _buildTrendingCreators(data.creators),
      ],
    );
  }

  Widget _buildResults() {
    if (_searching && _results == null) return const SizedBox(height: 160);
    if (_error != null && _results == null) return _message(_error!);
    final results = _results;
    if (results == null) return const SizedBox(height: 160);
    if (results.isEmpty) return _message('Nothing matched that search.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (results.courses.isNotEmpty)
          _buildPopularCourses(results.courses, title: 'Courses'),
        if (results.creators.isNotEmpty)
          _buildTrendingCreators(results.creators, title: 'Creators'),
        if (results.shorts.isNotEmpty) _buildShorts(results.shorts),
      ],
    );
  }

  Widget _message(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Text(text, style: GoogleFonts.figtree(fontSize: 13, color: _gray)),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEARCH ROW
  // ─────────────────────────────────────────────────────────────
  Widget _buildSearchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Row(
        children: [
          // Back arrow — only visible when the field is idle
          if (!_searchFocused) ...[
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
            const SizedBox(width: 8),
          ],

          // Search field
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 18, color: _softGray),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      // NOTE: no `autofocus: true` here on purpose.
                      // We request focus once in initState instead so it
                      // doesn't re-claim focus on every rebuild.
                      textInputAction: TextInputAction.search,
                      style: GoogleFonts.figtree(fontSize: 14, color: _ink),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Search courses, creators...',
                        hintStyle: GoogleFonts.figtree(
                          fontSize: 14,
                          color: _softGray,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Cancel — only shown while the field has focus
          if (_searchFocused) ...[
            const SizedBox(width: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _exitSearch,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                alignment: Alignment.center,
                child: Text(
                  'Cancel',
                  style: GoogleFonts.figtree(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChips(String title, List<String> labels) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in labels) _buildTag(tag)],
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String text) {
    return GestureDetector(
      onTap: () => _searchFor(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Text(
          text,
          style: GoogleFonts.figtree(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _ink,
          ),
        ),
      ),
    );
  }

  Widget _buildPopularCourses(
    List<CourseDetailData> courses, {
    String title = 'Popular Courses',
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              title,
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: courses.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _buildPopularCourseCard(courses[index]);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularCourseCard(CourseDetailData course) {
    final rating = double.tryParse(course.rating) ?? 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openCourse(course),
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
                height: 110,
                width: double.infinity,
                child: CourseImage(
                  course.image,
                  fit: BoxFit.cover,
                  width: 240,
                  height: 110,
                  title: course.title,
                  coverSeed: course.id ?? 0,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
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
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      BookRatingStar(
                        rating: rating,
                        size: 11,
                        numberStyle: GoogleFonts.figtree(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      const Spacer(),
                      if (course.level.isNotEmpty)
                        Text(
                          course.level,
                          style: GoogleFonts.figtree(
                            fontSize: 11,
                            color: _softGray,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCourse(CourseDetailData course) {
    final id = course.id;
    if (id == null) return;
    final page = switch (course.courseType) {
      'premium' => PremiumCourseDetailsPage(courseId: id),
      'bootcamp' => IctBootcampPage(courseId: id, previewTitle: course.title),
      'skill' => SkillCourseDetailPage(course: course),
      _ => CourseDetailPage(course: course),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Widget _buildTrendingCreators(
    List<PublicInstructor> creators, {
    String title = 'Trending Creators',
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.manrope(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: creators.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, index) => _buildCreator(creators[index]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreator(PublicInstructor creator) {
    return SizedBox(
      width: 70,
      child: Semantics(
        button: true,
        label: 'Open ${creator.name} profile',
        child: GestureDetector(
          onTap: () {
            if (creator.id == 0) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => InstructorProfilePage(instructorId: creator.id),
              ),
            );
          },
          child: Column(
            children: [
              ClipOval(
                child: CourseImage(
                  creator.photoUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  fallback: Container(
                    width: 48,
                    height: 48,
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                creator.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.figtree(fontSize: 11, color: _gray),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShorts(List<ShortVideoData> shorts) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Shorts',
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: shorts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final short = shorts[index];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ShortFeedPage(
                          playlist: shorts,
                          initialIndex: index,
                        ),
                      ),
                    );
                  },
                  child: SizedBox(
                    width: 110,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 110,
                            width: 110,
                            child: CourseImage(
                              short.image,
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                              title: short.shareTitle,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          short.shareTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.figtree(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
