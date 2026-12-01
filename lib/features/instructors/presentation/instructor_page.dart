import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skillsikka/features/books/presentation/book_chrome.dart';
import 'package:skillsikka/features/instructors/data/instructor_api.dart';
import 'package:skillsikka/features/instructors/presentation/instructor_profile.dart';

const _bg = Color(0xFFFAF9F6);
const _chipBg = Color(0xFFF2F1F7);
const _ink = Color(0xFF111827);
const _gray = Color(0xFF4B5563);
const _softGray = Color(0xFF9CA3AF);
const _gold = Color(0xFF816501);
const _border = Color(0xFFEAEAEA);

class TopInstructorsPage extends ConsumerStatefulWidget {
  const TopInstructorsPage({super.key});

  @override
  ConsumerState<TopInstructorsPage> createState() => _TopInstructorsPageState();
}

class _TopInstructorsPageState extends ConsumerState<TopInstructorsPage> {
  int _selectedCategory = 0;
  int _hoveredCategory = -1;
  String _query = '';
  final _searchController = TextEditingController();

  static const _categories = <_CategoryChip>[
    _CategoryChip(label: 'All', icon: null),
    _CategoryChip(label: 'Mathematics', icon: Icons.calculate_outlined),
    _CategoryChip(label: 'Programming', icon: Icons.terminal),
    _CategoryChip(label: 'Science', icon: Icons.science_outlined),
    _CategoryChip(label: 'Literature', icon: Icons.menu_book_outlined),
    _CategoryChip(label: 'History', icon: Icons.account_balance_outlined),
    _CategoryChip(label: 'Psychology', icon: Icons.psychology_outlined),
    _CategoryChip(label: 'Business', icon: Icons.bar_chart),
    _CategoryChip(label: 'Art & Design', icon: Icons.palette_outlined),
    _CategoryChip(label: 'Philosophy', icon: Icons.format_quote_outlined),
    _CategoryChip(label: 'Engineering', icon: Icons.settings_outlined),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildScreenHeader(),
            _buildSearchRow(),
            _buildCategories(),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 4, bottom: 24),
                child: _buildInstructorsList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScreenHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _chipBg,
                borderRadius: BorderRadius.circular(100),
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
              'Top Instructors',
              style: GoogleFonts.lexendDeca(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _chipBg,
              borderRadius: BorderRadius.circular(100),
            ),
            child: const Icon(Icons.tune, size: 18, color: _ink),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchRow() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 16, color: _gray),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: GoogleFonts.figtree(fontSize: 14, color: _ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Search instructors...',
                  hintStyle: GoogleFonts.figtree(fontSize: 14, color: _gray),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final active =
              index == _selectedCategory || index == _hoveredCategory;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hoveredCategory = index),
            onExit: (_) => setState(() => _hoveredCategory = -1),
            child: GestureDetector(
              onTap: () => setState(() => _selectedCategory = index),
              child: Center(
                child: _glassChip(
                  label: _categories[index].label,
                  icon: _categories[index].icon,
                  hovered: active,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _glassChip({
    required String label,
    IconData? icon,
    required bool hovered,
  }) {
    const radius = 14.0;

    final topColor = const Color(0xFFFFFFFF);
    final midColor = hovered
        ? const Color(0xFFFFFFFF)
        : const Color(0xFFFBFBFC);
    final bottomColor = hovered
        ? const Color(0xFFD9DCE2)
        : const Color(0xFFEAECEF);
    final borderColor = hovered
        ? Colors.white
        : Colors.white.withValues(alpha: 0.85);

    final outerColor = const Color(0x24000000);
    final outerBlur = 10.0;
    final outerOffsetY = 3.0;
    final highlightColor = hovered
        ? const Color(0xFFFFFFFF)
        : const Color(0xE6FFFFFF);
    final highlightBlur = hovered ? 5.0 : 3.0;
    final highlightOffsetY = hovered ? -2.5 : -1.5;
    final bottomInsetColor = hovered
        ? const Color(0x33000000)
        : const Color(0x1F000000);

    return AnimatedScale(
      scale: hovered ? 1.035 : 1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: hovered ? const Offset(0, -0.04) : Offset.zero,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [topColor, midColor, bottomColor],
              stops: const [0.0, 0.55, 1.0],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: hovered ? 1.2 : 1),
            boxShadow: [
              BoxShadow(
                color: outerColor,
                blurRadius: outerBlur,
                offset: Offset(0, outerOffsetY),
              ),
              BoxShadow(
                color: highlightColor,
                blurRadius: highlightBlur,
                offset: Offset(0, highlightOffsetY),
                spreadRadius: -1,
              ),
              BoxShadow(
                color: bottomInsetColor,
                blurRadius: 4,
                offset: const Offset(0, 2),
                spreadRadius: -1,
              ),
            ],
          ),
          child: Stack(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: hovered ? _ink : _gray),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: GoogleFonts.figtree(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ],
              ),
              if (hovered)
                Positioned(
                  top: 0,
                  left: 8,
                  right: 8,
                  child: IgnorePointer(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.0),
                            Colors.white.withValues(alpha: 0.9),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructorsList() {
    final label = _categories[_selectedCategory].label;
    return ref
        .watch(topInstructorsProvider)
        .when(
          loading: () => const SizedBox(height: 8),
          error: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              'Instructors could not be loaded.',
              style: GoogleFonts.figtree(fontSize: 13, color: _gray),
            ),
          ),
          data: (rows) {
            final shown = [
              for (final instructor in rows)
                if (instructor.matchesSearch(_query) &&
                    instructor.matchesCategory(label))
                  instructor,
            ];
            return Column(
              children: [
                for (final instructor in shown)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: _buildInstructorCard(instructor),
                  ),
              ],
            );
          },
        );
  }

  Widget _buildInstructorCard(PublicInstructor inst) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                InstructorProfilePage(instructorId: inst.id, preview: inst),
          ),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 104),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF3F4F6)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x05000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipOval(
                child: BookCoverImage(
                  image: inst.photoUrl,
                  width: 56,
                  height: 56,
                  fallback: Container(
                    width: 56,
                    height: 56,
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.person, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            inst.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.lexendDeca(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        BookRatingStar(
                          rating: inst.rating ?? 0,
                          size: 10,
                          numberStyle: GoogleFonts.figtree(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inst.specialty,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.figtree(fontSize: 11, color: _gray),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            inst.studentsLabel,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.figtree(
                              fontSize: 10,
                              color: _softGray,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '•',
                          style: GoogleFonts.figtree(
                            fontSize: 10,
                            color: _softGray,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            inst.coursesLabel,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.figtree(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _gold,
                            ),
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
      ),
    );
  }
}

class _CategoryChip {
  const _CategoryChip({required this.label, this.icon});
  final String label;
  final IconData? icon;
}
