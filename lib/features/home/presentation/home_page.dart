import 'dart:async';

import 'instructor_carousel.dart';
import 'package:skillsikka/features/instructors/data/instructor_api.dart';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skillsikka/core/network/api_error.dart';
import 'package:skillsikka/core/widgets/course_detail_view.dart';
import 'package:skillsikka/core/widgets/course_grid_card.dart';
import 'package:skillsikka/core/widgets/course_image.dart';
import 'package:skillsikka/core/widgets/section_bar.dart';
import 'package:skillsikka/features/events/data/event.dart';
import 'package:skillsikka/features/events/data/event_page.dart';
import 'package:skillsikka/features/events/data/events_providers.dart';
import 'package:skillsikka/features/events/presentation/event_details.dart';
import 'package:skillsikka/features/events/presentation/event_format.dart';
import 'package:skillsikka/features/events/presentation/events_list_page.dart';
import 'package:skillsikka/features/instructors/presentation/instructor_page.dart';
import 'package:skillsikka/features/books/data/book_api.dart';
import 'package:skillsikka/features/books/data/catalogue_book.dart';
import 'package:skillsikka/features/books/presentation/book_chrome.dart';
import 'package:skillsikka/features/books/presentation/book_details.dart';
import 'package:skillsikka/features/courses/data/course_api.dart';
import 'package:skillsikka/features/courses/presentation/course_details_page.dart';
import 'package:skillsikka/features/courses/presentation/courses.dart';
import 'package:skillsikka/features/premium_courses/presentation/premium_course_details_page.dart';
import 'package:skillsikka/features/premium_courses/presentation/premium_courses_page.dart';
import 'package:skillsikka/features/recommendedcourse/presentation/recommended_course.dart';
import 'package:skillsikka/features/skill_courses/presentation/skill_courses.dart';
import 'package:skillsikka/features/search/presentation/search_page.dart';
import 'package:skillsikka/features/notification/presentation/notification_page.dart';
import 'package:skillsikka/features/bootcamp/data/bootcamp.dart';
import 'package:skillsikka/features/bootcamp/data/bootcamp_api.dart';
import 'package:skillsikka/features/bootcamp/presentation/bootcamp_page.dart';
import 'package:skillsikka/features/home/data/advertisement_api.dart';
import 'package:skillsikka/features/challenge/presentation/create_challenge_page.dart';
import 'package:skillsikka/features/home/presentation/leaderboard_page.dart';
import 'package:skillsikka/features/courses/data/course_builder_api.dart';
import 'package:skillsikka/features/courses/data/course_summary.dart';
import 'package:skillsikka/features/courses/data/my_courses_api.dart';
import 'package:skillsikka/features/courses/presentation/course_builder_page.dart';
import 'package:skillsikka/features/profile/data/profile_role.dart';
import 'package:skillsikka/features/profile/data/user_profile.dart';
import 'package:skillsikka/features/short/data/shorts_api.dart';
import 'package:skillsikka/features/short/presentation/create_short_page.dart';

const _cream = Color(0xFFFAF9F6);
const _ink = Color(0xFF282828);
const _gray = Color(0xFF4B5563);
const _yellow = Color(0xFFFFD233);
const _titleInk = Color(0xFF111827);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _heroController;
  late final ScrollController _bootcampController;
  int _selectedClassIndex = 0;
  final List<GlobalKey> _classChipKeys = List<GlobalKey>.generate(
    6,
    (_) => GlobalKey(),
  );

  /// Null until the rail's data arrives: the durations come from the camps
  /// themselves, so there is no honest default before then.
  int? _selectedBootcampDays;
  int _hoveredClassIndex = -1;
  bool _hoveredBootcampSelector = false;

  /// The camps the rail is currently drawing, in the order the server sent
  /// them. Assigned in the builder (no rebuild) and read by the scroll listener,
  /// which needs to know which card is at the left edge.
  List<BootcampCard> _bootcampCamps = const <BootcampCard>[];

  /// Anchors the duration popup under its button.
  final GlobalKey _bootcampSelectorKey = GlobalKey();

  /// Card geometry. Fixed because every card is 311 wide with an 8pt gap, which
  /// is what makes "scroll to card N" an offset multiplication rather than a
  /// layout search.
  static const double _bootcampCardWidth = 311;
  static const double _bootcampCardGap = 8;
  static const double _bootcampCardStep = _bootcampCardWidth + _bootcampCardGap;

  // X-ordered slot layouts for the weighted flow: far-left narrow, left mid,
  // center front, right mid, far-right narrow.
  static const _heroFlowSlots = <_HeroCardLayout>[
    _HeroCardLayout(
      left: 0,
      top: 47,
      width: 174.4,
      height: 223.1,
      imageHeight: 149.2,
      titleSize: 11,
      descSize: 6,
      avatarSize: 15,
      nameSize: 10,
      playSize: 39.1,
      playOpacity: 1,
    ),
    _HeroCardLayout(
      left: 48,
      top: 23,
      width: 211.9,
      height: 271.1,
      imageHeight: 181.2,
      titleSize: 12,
      descSize: 9,
      avatarSize: 20,
      nameSize: 12,
      playSize: 47.5,
      playOpacity: 1,
    ),
    _HeroCardLayout(
      left: 95.69,
      top: 0,
      width: 247.8,
      height: 317.1,
      imageHeight: 212,
      titleSize: 14,
      descSize: 10,
      avatarSize: 28,
      nameSize: 13,
    ),
    _HeroCardLayout(
      left: 180,
      top: 23,
      width: 211.9,
      height: 271.1,
      imageHeight: 181.2,
      titleSize: 12,
      descSize: 9,
      avatarSize: 20,
      nameSize: 12,
    ),
    _HeroCardLayout(
      left: 265,
      top: 47,
      width: 174.4,
      height: 223.1,
      imageHeight: 149.2,
      titleSize: 11,
      descSize: 6,
      avatarSize: 15,
      nameSize: 10,
    ),
  ];

  // Zero-size collapse states pinned to each track edge, so cards shrink out
  // of one side and grow back in from the other while swiping.
  static const _heroCollapsedLeft = _HeroCardLayout(
    left: 0,
    top: 47,
    width: 0,
    height: 0,
    imageHeight: 0,
    titleSize: 0,
    descSize: 0,
    avatarSize: 0,
    nameSize: 0,
  );
  static const _heroCollapsedRight = _HeroCardLayout(
    left: 439.4,
    top: 47,
    width: 0,
    height: 0,
    imageHeight: 0,
    titleSize: 0,
    descSize: 0,
    avatarSize: 0,
    nameSize: 0,
  );
  static const _heroDragUnit = 66.25;

  @override
  void initState() {
    super.initState();
    _bootcampController = ScrollController()..addListener(_onBootcampScroll);
    _heroController = AnimationController.unbounded(vsync: this, value: 2);
  }

  @override
  void dispose() {
    _bootcampController.dispose();
    _heroController.dispose();
    super.dispose();
  }

  void _settleHero(DragEndDetails details) {
    final raw = -(details.primaryVelocity ?? 0) / _heroDragUnit;
    final current = _heroController.value;
    final double target;
    if (raw.abs() < 0.7) {
      target = current.roundToDouble();
    } else {
      final dir = raw.sign;
      target =
          (dir > 0 ? current.floorToDouble() + 1 : current.ceilToDouble() - 1) +
          (raw.abs() > 3.2 ? dir : 0);
    }
    _heroController.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 0.55, stiffness: 280, damping: 24),
        current,
        target,
        raw.clamp(-2.4, 2.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 80),
                  _buildHeroCarousel(),
                  const SizedBox(height: 24),
                  _buildSkillCourses(),
                  const SizedBox(height: 24),
                  _buildIctBootcamp(),
                  const SizedBox(height: 24),
                  _buildCoursesSection(),
                  const SizedBox(height: 24),
                  const _HomePromoBanner(),
                  const SizedBox(height: 24),
                  _buildTopInstructors(),
                  const SizedBox(height: 24),
                  _buildPremiumCourses(),
                  const SizedBox(height: 24),
                  _buildRecommendedBooks(),
                  const SizedBox(height: 24),
                  _buildEventsNearYou(),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            _buildTopHeader(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      color: _cream,
      child: Row(
        children: [
          Consumer(
            builder: (context, ref, _) {
              final instructor =
                  ref.watch(userProfileProvider).effectiveRole ==
                  ProfileRole.instructor;
              if (!instructor) {
                return _buildIconButton(
                  Icons.emoji_events_outlined,
                  semanticLabel: 'Leaderboard',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LeaderboardPage(),
                      ),
                    );
                  },
                );
              }
              return _buildIconButton(
                Icons.add,
                semanticLabel: 'Create',
                onTap: () => _openCreateMenu(ref),
              );
            },
          ),
          const Spacer(),
          Image.asset(
            'assets/images/text.png',
            height: 28,
            fit: BoxFit.contain,
          ),
          const Spacer(),
          _buildIconButton(
            Icons.notifications_none,
            hasBadge: true,
            semanticLabel: 'Notifications',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsPage()),
              );
            },
          ),
          const SizedBox(width: 6),
          _buildIconButton(
            Icons.search,
            semanticLabel: 'Search',
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchPage()));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateMenu(WidgetRef ref) async {
    final action = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, _) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
            ),
            Positioned(
              left: 16,
              top: MediaQuery.paddingOf(dialogContext).top + 64,
              child: Material(
                color: Colors.white,
                elevation: 8,
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 196,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CreateMenuRow(
                        icon: Icons.play_circle_outline,
                        label: 'Create Shorts',
                        onTap: () => Navigator.of(dialogContext).pop('shorts'),
                      ),
                      _CreateMenuRow(
                        icon: Icons.menu_book_outlined,
                        label: 'Create Course',
                        onTap: () => Navigator.of(dialogContext).pop('course'),
                      ),
                      _CreateMenuRow(
                        icon: Icons.track_changes_outlined,
                        label: 'Create Challenge',
                        onTap: () =>
                            Navigator.of(dialogContext).pop('challenge'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'shorts':
        await _openCreateShort(ref);
      case 'course':
        final container = ProviderScope.containerOf(context);
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CourseBuilderPage(
              api: container.read(courseBuilderApiProvider),
              instructorVerified: container
                  .read(userProfileProvider)
                  .canPublish,
            ),
          ),
        );
      case 'challenge':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CreateChallengePage()),
        );
    }
  }

  Future<void> _openCreateShort(WidgetRef ref) async {
    final id = ref.read(userProfileProvider).id;
    var courses = const <CourseSummary>[];
    if (id != null) {
      try {
        final listed = await ref.read(myCoursesApiProvider).list(id);
        courses = [
          for (final course in listed)
            if (course.isPublished) course,
        ];
      } on ApiException {
        courses = const [];
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CreateShortPage(api: ref.read(shortsApiProvider), courses: courses),
      ),
    );
  }

  Widget _buildIconButton(
    IconData icon, {
    bool hasBadge = false,
    String? semanticLabel,
    VoidCallback? onTap,
  }) {
    return Semantics(
      label: semanticLabel ?? _describeIcon(icon),
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: _gray, size: 22),
            ),
            if (hasBadge)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF5F1F),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _describeIcon(IconData icon) {
    if (icon == Icons.notifications_none || icon == Icons.notifications) {
      return 'Notifications';
    }
    if (icon == Icons.search) return 'Search';
    return 'Icon button';
  }

  Widget _buildSectionHeader(
    String title, {
    Widget? trailing,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 16),
  }) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          const SectionBar(),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w300,
                color: _ink,
              ),
            ),
          ),
          trailing ??
              Text(
                'See All',
                style: GoogleFonts.figtree(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _gray,
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildHeroCarousel() {
    const trackW = 439.4;
    const trackH = 317.1;
    const heroItems = <({String image, String avatar})>[
      (
        image: 'assets/figma/homescreen/Rectangle 3353.png',
        avatar: 'assets/figma/face/face1.png',
      ),
      (
        image: 'assets/figma/homescreen/Rectangle 3352.png',
        avatar: 'assets/figma/face/face2.png',
      ),
      (
        image: 'assets/figma/homescreen/Rectangle 3351.png',
        avatar: 'assets/figma/face/face3.png',
      ),
      (
        image: 'assets/figma/homescreen/Rectangle 3354.png',
        avatar: 'assets/figma/face/face5.png',
      ),
      (
        image: 'assets/figma/homescreen/Rectangle 3350.png',
        avatar: 'assets/figma/face/faace4.png',
      ),
    ];

    Widget heroStack() {
      final pos = _heroController.value;

      final cards = <(double, double, Widget)>[];
      for (var i = 0; i < heroItems.length; i++) {
        // A wrapped copy re-enters from the opposite edge, so mid-swipe both
        // edges show the same content like an endless conveyor.
        final baseK = ((pos - i) / heroItems.length).floor();
        for (var k = baseK; k <= baseK + 1; k++) {
          final s = i - pos + heroItems.length * k;
          if (s <= -1 || s >= 5) continue;
          final layout = _layoutAt(
            s,
          ).copyWith(image: heroItems[i].image, avatar: heroItems[i].avatar);
          cards.add((
            -((s - 2).abs()),
            s,
            Positioned(
              left: layout.left,
              top: layout.top,
              child: RepaintBoundary(
                child: _HeroBookCard(
                  layout: layout,
                  onTap: _openPremiumCourseDetails,
                ),
              ),
            ),
          ));
        }
      }
      cards.sort((a, b) {
        final byDepth = a.$1.compareTo(b.$1);
        return byDepth != 0 ? byDepth : a.$2.compareTo(b.$2);
      });

      return ClipRect(
        child: OverflowBox(
          maxWidth: trackW,
          minWidth: trackW,
          maxHeight: 350,
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 13),
            child: SizedBox(
              width: trackW,
              height: trackH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [for (final card in cards) card.$3],
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: Colors.white,
      child: SizedBox(
        height: 350,
        width: double.infinity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => _heroController.stop(),
          onHorizontalDragUpdate: (details) {
            _heroController.value -= details.delta.dx / _heroDragUnit;
          },
          onHorizontalDragEnd: _settleHero,
          child: AnimatedBuilder(
            animation: _heroController,
            builder: (context, child) => heroStack(),
          ),
        ),
      ),
    );
  }

  _HeroCardLayout _layoutAt(double s) {
    if (s <= -1) return _heroCollapsedLeft;
    if (s >= 5) return _heroCollapsedRight;
    final lower = s.floor();
    final t = s - lower;
    final from = lower < 0 ? _heroCollapsedLeft : _heroFlowSlots[lower];
    final to = lower >= 4 ? _heroCollapsedRight : _heroFlowSlots[lower + 1];
    return _HeroCardLayout.lerp(from, to, t);
  }

  /// The four skills the Skill Courses tab opens with, in chip order.
  ///
  /// The number under each label is how many published courses carry that
  /// category, counted from the same list the tab shows.
  static const _skillRail = <(IconData, String)>[
    (Icons.code, 'Coding'),
    (Icons.brush, 'Drawing'),
    (Icons.mic, 'Public Speaking'),
    (Icons.music_note, 'Music'),
  ];

  Widget _buildSkillCourses() {
    return Column(
      children: [
        _buildSectionHeader(
          'Skill Courses',
          trailing: GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SkillCoursesPage()),
              );
            },
            child: Text(
              'See All',
              style: GoogleFonts.figtree(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _gray,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Consumer(
          builder: (context, ref, _) {
            return ref
                .watch(skillCatalogueProvider)
                .when(
                  loading: () => const SizedBox(height: 60),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Skill courses could not be loaded.',
                      style: GoogleFonts.figtree(fontSize: 13, color: _gray),
                    ),
                  ),
                  data: (courses) => _skillRailCards(courses),
                );
          },
        ),
      ],
    );
  }

  Widget _skillRailCards(List<CourseDetailData> courses) {
    return SizedBox(
      height: 60,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _skillRail.length,
        separatorBuilder: (c, i) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final (icon, skill) = _skillRail[index];
          final count = courses
              .where((course) => course.category.trim() == skill)
              .length;

          return GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SkillCoursesPage(initialSkill: skill),
                ),
              );
            },
            child: Container(
              constraints: const BoxConstraints(minWidth: 140),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF3F4F6)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFFBEB),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: const Color(0xFFE6BD1E), size: 18),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        skill,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _titleInk,
                        ),
                      ),
                      Text(
                        '$count Courses',
                        style: GoogleFonts.figtree(fontSize: 9, color: _gray),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// The ICT & AI Bootcamp rail, loaded from `GET /courses/?course_type=bootcamp`.
  ///
  /// **It used to be two hardcoded cards** (`ict1.png` / `ict2.png`) with no
  /// course behind them, so a bootcamp an administrator created in the dashboard
  /// existed on the server and appeared nowhere here. The cards are unchanged;
  /// only where their contents come from is.
  ///
  /// The rail hides itself when there is nothing to show, and its loading state
  /// is a static skeleton rather than a spinner — a `CircularProgressIndicator`
  /// in this scroll view never stops, which is both the wrong thing to look at
  /// in a rail and enough to hang `pumpAndSettle`.
  Widget _buildIctBootcamp() {
    return Consumer(
      builder: (context, ref, _) {
        return ref
            .watch(bootcampsProvider)
            .when(
              loading: _buildBootcampSkeleton,
              error: (_, _) => const SizedBox.shrink(),
              data: (camps) => camps.isEmpty
                  ? const SizedBox.shrink()
                  : _buildBootcampRail(camps),
            );
      },
    );
  }

  Widget _buildBootcampSkeleton() {
    return Column(
      children: [
        _buildBootcampHeading(selectedDays: 0),
        SizedBox(
          height: 223,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: 1,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, _) => Container(
              width: 311,
              decoration: BoxDecoration(
                color: const Color(0xFFEFEDE7),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBootcampRail(List<BootcampCard> camps) {
    // **The order is the server's and never changes.** Reordering on selection
    // pulled the chosen card to the front, which is what made the rail jump:
    // two cards simply swapped places under the finger. Picking a run now
    // scrolls to it instead, and the cards stay where they are.
    _bootcampCamps = camps;

    // Distinct runs, ascending — a camp is filed under the number of days it
    // takes, and the selector only ever offers runs that exist.
    final durations = <int>{
      for (final camp in camps)
        if (camp.days > 0) camp.days,
    }.toList()..sort();

    // The selection follows the card at the left edge, so the pill never claims
    // a run that is not on screen.
    final selected =
        _selectedBootcampDays != null &&
            durations.contains(_selectedBootcampDays)
        ? _selectedBootcampDays!
        : (camps.isEmpty ? 0 : camps.first.days);

    return Column(
      children: [
        _buildBootcampHeading(
          selectedDays: selected,
          // One run means nothing to choose between.
          onTap: durations.length < 2
              ? null
              : () => _pickBootcampDuration(durations, selected),
        ),
        SizedBox(
          height: 223,
          child: ListView.separated(
            controller: _bootcampController,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: camps.length,
            separatorBuilder: (c, i) => const SizedBox(width: _bootcampCardGap),
            itemBuilder: (context, index) {
              final camp = camps[index];
              return GestureDetector(
                key: ValueKey(camp.id),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => IctBootcampPage(
                        courseId: camp.id,
                        previewTitle: camp.title,
                        previewImage: camp.image,
                      ),
                    ),
                  );
                },
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                  child: SizedBox(
                    width: _bootcampCardWidth,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: CourseImage(
                            camp.image,
                            fallback: Image.asset(
                              _bootcampArt(camp.days),
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF4B5563),
                                      Color(0xFF111827),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Color(0x0D494949),
                                Color(0x36181C1E),
                              ],
                              stops: [0, 0.41, 0.95],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 8,
                          child: Column(
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _buildPill('SKILL SIKKA'),
                                  if (camp.venueName.isNotEmpty)
                                    _buildPill(camp.venueName.toUpperCase()),
                                  _buildPill(camp.viewLabel),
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
            },
          ),
        ),
      ],
    );
  }

  /// The bundled artwork the design shipped with, still used when an admin has
  /// not uploaded a poster: `ict1.png` is the 4-day art, `ict2.png` the 7-day.
  static String _bootcampArt(int days) => days >= 7
      ? 'assets/figma/homescreen/ict2.png'
      : 'assets/figma/homescreen/ict1.png';

  /// The section heading, with the run selector on the right.
  ///
  /// The pill is a button now, not a `DropdownButton`: Material's menu is a
  /// square grey slab that belongs to a different app. [onTap] is null when
  /// there is nothing to choose (one run, or the skeleton), which is also when
  /// the pill is not drawn at all.
  Widget _buildBootcampHeading({
    required int selectedDays,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const SectionBar(),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'ICT & AI Bootcamp',
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w300,
                color: _ink,
              ),
            ),
          ),
          if (onTap != null)
            MouseRegion(
              onEnter: (_) => setState(() => _hoveredBootcampSelector = true),
              onExit: (_) => setState(() => _hoveredBootcampSelector = false),
              child: GestureDetector(
                key: _bootcampSelectorKey,
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: _glossyGlassButton(
                  pressed: false,
                  hovered: _hoveredBootcampSelector,
                  fill: Colors.white,
                  radius: BorderRadius.circular(14),
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$selectedDays Days',
                        style: GoogleFonts.figtree(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF141414),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.expand_more_rounded,
                        size: 16,
                        color: Color(0xFF141414),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The run picker, in the app's own clothes.
  ///
  /// `showMenu` rather than a hand-rolled overlay: it already owns the
  /// dismiss-on-outside-tap, the route and the keyboard handling. What it does
  /// not own is how it looks, so the corners, the border, the type and the
  /// selected tick are all set here — and the highlight is warmed from Material
  /// grey to the cream the rest of the page uses.
  Future<void> _pickBootcampDuration(List<int> durations, int selected) async {
    const width = 168.0;
    const rowHeight = 44.0;
    final box =
        _bootcampSelectorKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;

    // Global coordinates, because the menu is drawn in a full-screen route.
    final topLeft = box.localToGlobal(Offset.zero);
    final screen = MediaQuery.of(context).size;
    final menuHeight = durations.length * rowHeight + 8;

    // Under the pill and right-aligned to it — the anchor the old popup had.
    // It flips above the pill rather than hanging off the bottom of the screen.
    final left = (topLeft.dx + box.size.width - width).clamp(
      8.0,
      screen.width - width - 8,
    );
    var top = topLeft.dy + box.size.height + 6;
    if (top + menuHeight > screen.height - 24) {
      top = topLeft.dy - menuHeight - 6;
    }

    final picked = await showGeneralDialog<int>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Choose the bootcamp run',
      // Barely there: the card should look attached to the pill, not modal.
      barrierColor: const Color(0x0D111827),
      transitionDuration: const Duration(milliseconds: 170),
      pageBuilder: (context, _, _) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: _BootcampRunMenu(
              durations: durations,
              selected: selected,
              onPick: (days) => Navigator.of(context).pop(days),
            ),
          ),
        ],
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        // Grows out of the pill's bottom-right corner, the way a menu should.
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            alignment: Alignment.topRight,
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );

    if (picked != null && picked != selected) _selectBootcampDays(picked);
  }

  /// Slides the rail to the first card of [days].
  ///
  /// A scroll, not a rebuild: the cards keep their order and their identity, so
  /// the change is a movement the eye can follow rather than a swap.
  void _selectBootcampDays(int days) {
    setState(() => _selectedBootcampDays = days);
    final index = _bootcampCamps.indexWhere((camp) => camp.days == days);
    if (index < 0 || !_bootcampController.hasClients) return;
    _bootcampController.animateTo(
      index * _bootcampCardStep,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  /// Keeps the pill honest while the rail is dragged: the label is the run of
  /// the card at the left edge.
  void _onBootcampScroll() {
    if (!_bootcampController.hasClients || _bootcampCamps.isEmpty) return;
    final index = (_bootcampController.offset / _bootcampCardStep)
        .round()
        .clamp(0, _bootcampCamps.length - 1);
    final days = _bootcampCamps[index].days;
    if (days <= 0 || days == _selectedBootcampDays) return;
    setState(() => _selectedBootcampDays = days);
  }

  Widget _buildPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _classFilterChip({
    required String label,
    required bool selected,
    required bool hovered,
  }) {
    return _glossyGlassButton(
      pressed: selected,
      hovered: hovered,
      fill: Colors.white,
      radius: BorderRadius.circular(14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Text(
        label,
        style: GoogleFonts.figtree(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _titleInk,
        ),
      ),
    );
  }

  /// Glossy / skeuomorphic glass: soft white fill, bevel highlight, and raised shadow.
  Widget _glossyGlassButton({
    required Widget child,
    required bool pressed,
    bool hovered = false,
    required Color fill,
    required BorderRadius radius,
    required EdgeInsetsGeometry padding,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: hovered ? const Color(0x2E000000) : const Color(0x22000000),
            blurRadius: hovered ? 10 : 7,
            offset: Offset(0, pressed ? 1 : 3),
          ),
          const BoxShadow(
            color: Color(0xCCFFFFFF),
            blurRadius: 2,
            offset: Offset(0, -1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: fill.withValues(alpha: 0.72)),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: hovered ? 0.96 : 0.82),
                        const Color(0xFFF3F4F6).withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: pressed
                          ? Alignment.topCenter
                          : Alignment.bottomCenter,
                      end: pressed
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      colors: [
                        pressed
                            ? const Color(0x22000000)
                            : const Color(0x26000000),
                        Color(0x00000000),
                      ],
                      stops: pressed ? [0, 0.55] : [0, 0.4],
                    ),
                  ),
                ),
              ),
            ),
            if (!pressed || hovered)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: hovered ? 0.9 : 0.58),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.45],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }

  void _selectClass(int index) {
    if (index == _selectedClassIndex) return;
    setState(() => _selectedClassIndex = index);
    final target = _classChipKeys[index].currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildCoursesSection() {
    const filters = [
      'All',
      'Class 6',
      'Class 7',
      'Class 8',
      'Class 9',
      'Class 10',
    ];

    // The same catalogue the Courses tab reads. `All` asks for the first four
    // academic courses; a class chip asks for that grade's id, not the label.
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            _buildSectionHeader(
              'Courses',
              trailing: GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AllCoursesPage()),
                  );
                },
                child: Text(
                  'See All',
                  style: GoogleFonts.figtree(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _gray,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.only(left: 16, right: 16),
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return MouseRegion(
                    key: _classChipKeys[index],
                    onEnter: (_) => setState(() => _hoveredClassIndex = index),
                    onExit: (_) => setState(() => _hoveredClassIndex = -1),
                    child: GestureDetector(
                      onTap: () => _selectClass(index),
                      child: _classFilterChip(
                        label: filters[index],
                        selected: index == _selectedClassIndex,
                        hovered: _hoveredClassIndex == index,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _HomeClassCourses(classIndex: _selectedClassIndex),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopInstructors() {
    return ColoredBox(
      color: const Color(0xFFF8F9FC),
      child: Column(
        children: [
          SizedBox(
            height: 39,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const SectionBar(),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Explore our Top instructors',
                      style: GoogleFonts.manrope(
                        fontSize: 16,
                        fontWeight: FontWeight.w300,
                        color: _ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const TopInstructorsPage(),
                        ),
                      );
                    },
                    child: Text(
                      'See All',
                      style: GoogleFonts.figtree(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF646161),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Consumer(
            builder: (context, ref, _) {
              return ref
                  .watch(topInstructorsProvider)
                  .when(
                    loading: () => const SizedBox(height: 215),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (instructors) {
                      if (instructors.isEmpty) return const SizedBox.shrink();
                      return InstructorCarousel(
                        instructors: instructors.take(4).toList(),
                      );
                    },
                  );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumCourses() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        children: [
          _buildSectionHeader(
            'Get Premium Courses',
            padding: EdgeInsets.zero,
            trailing: GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PremiumCoursesPage()),
                );
              },
              child: Text(
                'See All',
                style: GoogleFonts.figtree(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _gray,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Consumer(
            builder: (context, ref, _) {
              return ref
                  .watch(homePremiumCoursesProvider)
                  .when(
                    loading: () => const SizedBox(height: 4),
                    error: (_, _) => Text(
                      'Premium courses could not be loaded.',
                      style: GoogleFonts.figtree(fontSize: 13, color: _gray),
                    ),
                    data: (courses) {
                      if (courses.isEmpty) {
                        return Text(
                          'No premium courses yet.',
                          style: GoogleFonts.figtree(
                            fontSize: 13,
                            color: _gray,
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < courses.length; i++) ...[
                            if (i > 0) const SizedBox(height: 21),
                            _buildPremiumCard(courses[i]),
                          ],
                        ],
                      );
                    },
                  );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumCard(CourseDetailData course) {
    final category = course.category.trim();
    final instructor = course.instructorName.trim().isEmpty
        ? 'Instructor'
        : course.instructorName.trim();
    final qualification = course.instructors.isEmpty
        ? ''
        : course.instructors.first.title.trim();
    final level = course.level.trim();
    final rating = course.rating.trim();
    final reviews = course.ratingsCount
        .replaceAll(' ratings', '')
        .replaceAll(' rating', '');
    void open() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PremiumCourseDetailsPage(courseId: course.id),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: open,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE7E7E7)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1C1917).withValues(alpha: 0.04),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  child: CourseImage(
                    course.image,
                    title: course.title,
                    coverSeed: course.id ?? 0,
                    height: 235,
                    width: double.infinity,
                  ),
                ),
                if (category.isNotEmpty)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB).withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        category.toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.4,
                          color: const Color(0xFF191918),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              course.title,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF201C15),
                height: 1.3,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _InstructorFace(
                  name: instructor,
                  photo: course.instructorAvatar,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        instructor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF201C15),
                        ),
                      ),
                      if (qualification.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          qualification,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF8D887F),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (rating.isNotEmpty || level.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (rating.isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              color: Color(0xFFFFB01F),
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              rating,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF8D887F),
                              ),
                            ),
                            Text(
                              reviews,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF8D887F),
                              ),
                            ),
                          ],
                        ),
                      if (level.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.bar_chart,
                              size: 12,
                              color: Color(0xFF8D887F),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              level,
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF8D887F),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
            if (course.subtitle.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                course.subtitle.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF8D887F),
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFF3F4F6)),
            const SizedBox(height: 12),
            Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F1F7),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ENROLLMENT',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              height: 1.0,
                              color: const Color(0xFF8D887F),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            course.priceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.manrope(
                              fontSize: 17,
                              height: 1.0,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF524C00),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    height: 38,
                    width: 137,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFFFFF), Color(0xFFF3F4F6)],
                      ),
                      border: Border.all(color: Colors.white, width: 1),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x26000000),
                          blurRadius: 5,
                          offset: Offset(0, 3),
                        ),
                        BoxShadow(
                          color: Color(0x80FFFFFF),
                          blurRadius: 2,
                          offset: Offset(0, -1),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: open,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: const Color(0xFF1B1B1B),
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Start Learning',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward, size: 14),
                        ],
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

  void _openPremiumCourseDetails() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PremiumCourseDetailsPage()));
  }

  Widget _buildRecommendedBooks() {
    return Consumer(
      builder: (context, ref, _) {
        final books = ref.watch(homeRecommendedBooksProvider);
        return Container(
          color: const Color(0xFFF2F1F7),
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
          child: Column(
            children: [
              _buildSectionHeader(
                'Recommended Books',
                padding: EdgeInsets.zero,
                trailing: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const BrowseCategoriesPage(),
                      ),
                    );
                  },
                  child: Text(
                    'See All',
                    style: GoogleFonts.figtree(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _gray,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              books.when(
                loading: () => const SizedBox(height: 8),
                error: (_, _) => Text(
                  'Books could not be loaded.',
                  style: GoogleFonts.figtree(fontSize: 13, color: _gray),
                ),
                data: (rows) => Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      _recommendedBookRow(rows[i], i),
                      if (i != rows.length - 1)
                        const Divider(height: 1, color: Color(0x1A000000)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static const _bookFaces = <String>[
    'assets/figma/face/faace4.png',
    'assets/figma/face/face2.png',
    'assets/figma/face/face3.png',
  ];

  Widget _recommendedBookRow(CatalogueBook book, int index) {
    final tags = book.tags;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          openCatalogueBook(context, book);
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: BookCoverImage(
                image: book.coverUrl,
                width: 80,
                height: 114,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    book.categoryLabel,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (tags.isNotEmpty) _buildTag(tags.first),
                      if (tags.length > 1) ...[
                        const SizedBox(width: 6),
                        _buildTag(tags[1]),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    book.description,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ClipOval(
                        child: BookCoverImage(
                          image: book.authorPhotoUrl.trim().isEmpty
                              ? _bookFaces[index % _bookFaces.length]
                              : book.authorPhotoUrl,
                          width: 20,
                          height: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        book.author,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.black,
                        ),
                      ),
                      const Spacer(),
                      BookRatingStar(
                        rating: book.rating,
                        numberStyle: GoogleFonts.figtree(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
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

  Widget _buildTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.1),
          width: 0.5,
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(fontSize: 12, color: Colors.black),
      ),
    );
  }

  /// The "Event near you" rail, loaded from `GET /events/?near=true`.
  ///
  /// A [Consumer] rather than a conversion of this whole page into a
  /// `ConsumerStatefulWidget`: the page is a `StatefulWidget` driven by
  /// controllers, timers and an `AnimationController`, and only this one section
  /// needs a provider. Scoping the subscription to the rail also means the rest
  /// of the page rebuilds nothing when the events arrive.
  ///
  /// The rail **hides itself** when there is nothing to show, and its loading
  /// state is a **static skeleton, not a spinner**. A
  /// `CircularProgressIndicator` inside this scroll view would be an animation
  /// that never stops, which is both the wrong thing to look at in a rail and
  /// enough to make `pumpAndSettle` hang in any test that mounts this page.
  Widget _buildEventsNearYou() {
    return Consumer(
      builder: (context, ref, _) {
        return ref
            .watch(nearbyEventsProvider)
            .when(
              loading: _buildEventsSkeleton,
              error: (_, _) => _buildEventsUnavailable(ref),
              data: (page) => page.isEmpty
                  ? const SizedBox.shrink()
                  : _buildEventsRail(page),
            );
      },
    );
  }

  Widget _buildEventsRail(EventPage page) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        children: [
          _buildSectionHeader(
            // The server reports which fallback step it used, so the heading
            // never claims events are near when they are not — an event 300 km
            // away under "Events near you" is a lie the data already knows how
            // to avoid.
            page.nearScope?.railTitle ?? 'Upcoming events',
            trailing: GestureDetector(
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const EventsListPage())),
              child: Text(
                'See All',
                style: GoogleFonts.figtree(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _gray,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // **The design's 220.** The rail is a horizontal list, so every card
          // shares this one height and the tallest card has to fit.
          //
          // The card splits it in half — cover 110, details 110 — and the details
          // half must hold padding 28 + title (15.6, capped at one line) + host
          // (14.3) + date/place (14.3) + two 4px gaps + the action row (26.4) =
          // **106.6**, leaving ~3px. That ~3px is the whole of the gap above the
          // action row: the title is a single ellipsized line (see
          // `_buildEventCard`), which is what lets the card be this short. A
          // two-line title needs 122.2 and would overflow — which is why this was
          // 264 until the title was capped, and why
          // `events_rail_overflow_test.dart` pins the cap.
          //
          // The text styles in `_buildEventCard` carry explicit `height:`
          // multipliers for this reason: without them the line heights come from
          // the font's own metrics, which differ between the bundled font and
          // the fallback `flutter test` uses — so the arithmetic above would only
          // hold on a device.
          SizedBox(
            height: 220,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: page.events.length,
              separatorBuilder: (c, i) => const SizedBox(width: 16),
              itemBuilder: (context, index) =>
                  _buildEventCard(page.events[index]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Event event) {
    final date = eventDateLabel(event.startAt);
    final place = eventPlaceLabel(city: event.city, format: event.format);
    final distance = distanceLabel(event.distanceKm);
    final meta = [
      ?date,
      if (place.isNotEmpty) place,
      ?distance,
    ].join(' \u00b7 ');

    return GestureDetector(
      onTap: () => _openEvent(event.id),
      child: Container(
        width: 260,
        decoration: BoxDecoration(
          color: const Color(0xFFF2F1F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF3F4F6)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The cover is exactly **half the card**, and the details take the
            // other half. Both halves are `Expanded`, so the split holds whatever
            // the rail height is — which makes the rail height the single number
            // to change to resize the whole card.
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: event.coverImageUrl == null
                    ? _eventCoverPlaceholder()
                    : Image.network(
                        event.coverImageUrl!,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        // Public same-origin URLs, per the backend brief — no
                        // token, so `Image.network` is the right tool.
                        errorBuilder: (_, _, _) => _eventCoverPlaceholder(),
                        loadingBuilder: (c, child, progress) =>
                            progress == null ? child : _eventCoverPlaceholder(),
                      ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // The text sits at the top of this half and the action row is
                  // pinned to its bottom, so the half reads as filled rather than
                  // as a block with slack under it. The two are separate children
                  // on purpose: `spaceBetween` across the title, host and meta
                  // lines would spread those apart as well.
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // One line, always — ellipsized if it will not fit.
                        //
                        // A two-line title made the card's height depend on the
                        // title's own length. The details half is a fixed height
                        // and the action row is pinned to its bottom, so the
                        // slack had nowhere to go but the gap above that row: it
                        // read as ~10px on a two-line title and ~25px on a
                        // one-line one. Capping the title at one line makes the
                        // half's content a constant, and so makes that gap a
                        // constant too.
                        Text(
                          event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: _titleInk,
                          ),
                        ),
                        if (event.host != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'By ${event.host!.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.figtree(
                              fontSize: 11,
                              // Pinned so the card's height arithmetic is
                              // font-independent — see the rail height note.
                              height: 1.3,
                              color: _gray,
                            ),
                          ),
                        ],
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.figtree(
                              fontSize: 11,
                              height: 1.3,
                              color: _gray,
                            ),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        // The stars are hidden while `rating` is null, which is
                        // every event today. A five-star row with no number
                        // beside it would be an invented score, so the rail shows
                        // how many people are going instead — a fact it has.
                        if (event.rating != null) ...[
                          ...List.generate(
                            5,
                            (i) => Icon(
                              Icons.star,
                              size: 12,
                              color: i < event.rating!.round()
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFE5E7EB),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            ratingLabel(event.rating!),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: _gray,
                            ),
                          ),
                        ] else
                          Text(
                            attendingLabel(event.attendeeCount),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: _gray,
                            ),
                          ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => _openEvent(event.id),
                          // Built from `_glossyGlassButton` directly rather than
                          // `_glassSurface` so the rail's pill can be tuned
                          // without moving the Retry button, which shares that
                          // helper.
                          child: _glossyGlassButton(
                            pressed: false,
                            // Tinted to the card instead of white, so the white
                            // rim reads as a highlight rather than the whole pill
                            // glowing. That is the look in the design reference.
                            fill: const Color(0xFFF4F3F8),
                            // A stadium, not a rounded rectangle — the reference
                            // is fully round at both ends.
                            radius: BorderRadius.circular(100),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'View',
                                  style: GoogleFonts.figtree(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: _titleInk,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward,
                                  size: 12,
                                  color: _titleInk,
                                ),
                              ],
                            ),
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

  void _openEvent(int eventId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EventDetailsPage(eventId: eventId)),
    );
  }

  Widget _eventCoverPlaceholder() {
    return Container(
      color: const Color(0xFFE9E7EF),
      child: const Icon(Icons.event, size: 28, color: Color(0xFFB9B4C7)),
    );
  }

  /// The rail's loading state: two grey blocks with a card's footprint.
  ///
  /// Deliberately static. See [_buildEventsNearYou] for why this is not a
  /// spinner.
  Widget _buildEventsSkeleton() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        children: [
          _buildSectionHeader('Events', trailing: const SizedBox.shrink()),
          const SizedBox(height: 12),
          SizedBox(
            // Matches the loaded rail's height exactly, so the section does not
            // jump when the events arrive.
            height: 220,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: 2,
              separatorBuilder: (c, i) => const SizedBox(width: 16),
              itemBuilder: (c, i) => Container(
                width: 260,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F1F7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    // The same 50/50 split as the loaded card — the cover block is
                    // one `Expanded`, the details area the other — so the skeleton
                    // has the card's exact footprint and nothing shifts when the
                    // events arrive.
                    const Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFFE9E7EF),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A failed rail, kept quiet.
  ///
  /// One section of a long home screen should not shout: the retry is offered
  /// because a dropped connection is the likeliest cause, but nothing is drawn
  /// in red and the rest of the page is untouched.
  Widget _buildEventsUnavailable(WidgetRef ref) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        children: [
          _buildSectionHeader('Events', trailing: const SizedBox.shrink()),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    "Couldn't load events.",
                    style: GoogleFonts.figtree(fontSize: 12, color: _gray),
                  ),
                ),
                GestureDetector(
                  onTap: () => ref.invalidate(nearbyEventsProvider),
                  child: _glassSurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.figtree(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassSurface({required Widget child, EdgeInsetsGeometry? padding}) {
    return _glossyGlassButton(
      pressed: false,
      fill: Colors.white,
      radius: BorderRadius.circular(18),
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: child,
    );
  }
}

class _CreateMenuRow extends StatelessWidget {
  const _CreateMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF111827)),
            const SizedBox(width: 10),
            Text(
              label,
              style: GoogleFonts.figtree(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF111827),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The home advertisement strip. The picture is the banner the backend stored;
/// the old sale copy is not drawn on top of it.
class _HomePromoBanner extends ConsumerWidget {
  const _HomePromoBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(homeAdvertisementsProvider)
        .when(
          loading: () => const _PromoPlaceholder(),
          error: (_, _) => const SizedBox.shrink(),
          data: (banners) {
            if (banners.isEmpty) return const SizedBox.shrink();
            return _HomePromoCarousel(banners: banners);
          },
        );
  }
}

class _PromoPlaceholder extends StatelessWidget {
  const _PromoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 195,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFE7E5E4),
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
      ),
    );
  }
}

class _HomePromoCarousel extends ConsumerStatefulWidget {
  const _HomePromoCarousel({required this.banners});

  final List<Advertisement> banners;

  @override
  ConsumerState<_HomePromoCarousel> createState() => _HomePromoCarouselState();
}

class _HomePromoCarouselState extends ConsumerState<_HomePromoCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _armTimer();
  }

  @override
  void didUpdateWidget(covariant _HomePromoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length == widget.banners.length) return;
    _timer?.cancel();
    _timer = null;
    if (_index >= widget.banners.length) {
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
    _armTimer();
  }

  /// One slide has nothing to advance. The timer stays off so a test that
  /// mounts Home with no banners does not leave a periodic timer behind.
  void _armTimer() {
    final count = widget.banners.length;
    if (count < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.banners.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(Uri uri) {
    return ref.read(advertisementLauncherProvider)(uri);
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    return Column(
      children: [
        SizedBox(
          height: 195,
          child: PageView.builder(
            key: const Key('home-ad-carousel'),
            controller: _controller,
            itemCount: banners.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              final banner = banners[index];
              final link = banner.link;
              final slide = ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CourseImage(
                  banner.imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: 195,
                ),
              );
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Semantics(
                  label: banner.title.isEmpty ? 'Advertisement' : banner.title,
                  button: link != null,
                  child: link == null
                      ? slide
                      : GestureDetector(onTap: () => _open(link), child: slide),
                ),
              );
            },
          ),
        ),
        if (banners.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            key: const Key('home-ad-dots'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var index = 0; index < banners.length; index++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: index == _index ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: index == _index ? _yellow : const Color(0xFFD6D3D1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HeroCardLayout {
  const _HeroCardLayout({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.imageHeight,
    required this.titleSize,
    required this.descSize,
    required this.avatarSize,
    required this.nameSize,
    this.image = '',
    this.avatar = '',
    this.playSize = 0,
    this.playOpacity = 0,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final double imageHeight;
  final String image;
  final String avatar;
  final double titleSize;
  final double descSize;
  final double avatarSize;
  final double nameSize;
  final double playSize;
  final double playOpacity;

  _HeroCardLayout copyWith({
    double? left,
    double? top,
    double? width,
    double? height,
    double? imageHeight,
    double? titleSize,
    double? descSize,
    double? avatarSize,
    double? nameSize,
    double? playSize,
    double? playOpacity,
    String? image,
    String? avatar,
  }) {
    return _HeroCardLayout(
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      imageHeight: imageHeight ?? this.imageHeight,
      image: image ?? this.image,
      avatar: avatar ?? this.avatar,
      titleSize: titleSize ?? this.titleSize,
      descSize: descSize ?? this.descSize,
      avatarSize: avatarSize ?? this.avatarSize,
      nameSize: nameSize ?? this.nameSize,
      playSize: playSize ?? this.playSize,
      playOpacity: playOpacity ?? this.playOpacity,
    );
  }

  static _HeroCardLayout lerp(_HeroCardLayout a, _HeroCardLayout b, double t) {
    double mix(double from, double to) => from + (to - from) * t;
    double fontMix(double from, double to) =>
        mix(from, to).clamp(0.01, double.infinity).toDouble();
    return _HeroCardLayout(
      left: mix(a.left, b.left),
      top: mix(a.top, b.top),
      width: mix(a.width, b.width),
      height: mix(a.height, b.height),
      imageHeight: mix(a.imageHeight, b.imageHeight),
      image: a.image,
      avatar: a.avatar,
      titleSize: fontMix(a.titleSize, b.titleSize),
      descSize: fontMix(a.descSize, b.descSize),
      avatarSize: fontMix(a.avatarSize, b.avatarSize),
      nameSize: fontMix(a.nameSize, b.nameSize),
      playSize: mix(a.playSize, b.playSize),
      playOpacity: mix(a.playOpacity, b.playOpacity),
    );
  }
}

class _HeroBookCard extends StatelessWidget {
  const _HeroBookCard({required this.layout, required this.onTap});

  final _HeroCardLayout layout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: layout.width,
        height: layout.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Card body ─────────────────────────────────────────────
            Container(
              width: layout.width,
              height: layout.height,
              decoration: BoxDecoration(
                // Pure white base with a very subtle gray fade at bottom
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Color(0xFFF7F7F7)],
                  stops: [0.0, 0.75, 1.0],
                ),
                borderRadius: BorderRadius.circular(14),
                // Outer drop shadow only (no inset here)
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 2,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                    child: SizedBox(
                      width: layout.width,
                      height: layout.imageHeight,
                      child: Image.asset(
                        layout.image,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => ColoredBox(
                          color: Colors.grey.shade300,
                          child: const Icon(
                            Icons.menu_book,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      child: Column(
                        children: [
                          Text(
                            'The art of problem solving',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: layout.titleSize,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              letterSpacing: -0.2,
                              color: const Color(0xFF1C1917),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Lorem ipsum dolor sit amet consectetur. Mauris ornare sapien eu leca.',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: layout.descSize,
                              height: 1.5,
                              color: const Color(0xFF44403C),
                            ),
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Container(
                                width: layout.avatarSize,
                                height: layout.avatarSize,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5E7EB),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFE5E7EB),
                                  ),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    layout.avatar,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const Icon(
                                              Icons.person,
                                              color: Colors.black54,
                                            ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Sarah Jenkins',
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: layout.nameSize,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1C1917),
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.star,
                                color: Color(0xFFFBBF24),
                                size: 10,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '4.9',
                                style: GoogleFonts.figtree(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: _titleInk,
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

            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x1F000000), // subtle dark at top edge
                        Color(0x00000000),
                        Color(0x0A000000), // very subtle at bottom
                      ],
                      stops: [0.0, 0.15, 1.0],
                    ),
                  ),
                ),
              ),
            ),

            // ── Play button ───────────────────────────────────────────
            if (layout.playSize > 0)
              Positioned(
                top: 0,
                right: 2,
                child: Opacity(
                  opacity: layout.playOpacity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      width: layout.playSize,
                      height: layout.playSize,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white.withValues(alpha: 0.9),
                        size: layout.playSize * 0.55,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The run picker's panel — the one the section's pill opens.
///
/// Drawn by hand rather than with `showMenu`: Material's menu brings a square
/// grey slab and a cold highlight, and the only way to change either is to stop
/// using it. This is the app's own card — white, 16pt corners, a hairline
/// border, a soft shadow, and a warm highlight under the finger.
class _BootcampRunMenu extends StatelessWidget {
  const _BootcampRunMenu({
    required this.durations,
    required this.selected,
    required this.onPick,
  });

  final List<int> durations;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEFEDE7)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A111827),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final days in durations)
              InkWell(
                onTap: () => onPick(days),
                highlightColor: const Color(0xFFFFF6D8),
                splashColor: Colors.transparent,
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          '$days Days',
                          style: GoogleFonts.figtree(
                            fontSize: 13,
                            fontWeight: days == selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _titleInk,
                          ),
                        ),
                        const Spacer(),
                        if (days == selected)
                          const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: _yellow,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The home course cards for one class chip.
///
/// The previous class stays on screen until the next list is ready, then the
/// new cards slide in from the side the chip was tapped. The height eases so
/// the banner under the rail does not jump.
class _InstructorFace extends StatelessWidget {
  const _InstructorFace({required this.name, required this.photo});

  final String name;
  final String photo;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return ClipOval(
      child: SizedBox(
        width: 32,
        height: 32,
        child: photo.trim().isEmpty
            ? _initial(initial)
            : CourseImage(
                photo,
                width: 32,
                height: 32,
                fallback: _initial(initial),
              ),
      ),
    );
  }

  Widget _initial(String letter) {
    return ColoredBox(
      color: const Color(0xFFF3F4F6),
      child: Center(
        child: Text(
          letter,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF201C15),
          ),
        ),
      ),
    );
  }
}

class _HomeClassCourses extends ConsumerStatefulWidget {
  const _HomeClassCourses({required this.classIndex});

  final int classIndex;

  @override
  ConsumerState<_HomeClassCourses> createState() => _HomeClassCoursesState();
}

class _HomeClassCoursesState extends ConsumerState<_HomeClassCourses> {
  static const _lastClass = 5;

  int? _shownIndex;
  List<CourseDetailData>? _shown;
  String? _message;
  bool _forward = true;

  void _show(int index, List<CourseDetailData> courses, {String? message}) {
    if (_shownIndex != index) {
      _forward = _shownIndex != null && index > _shownIndex!;
      _shownIndex = index;
    }
    _shown = courses;
    _message = message;
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.classIndex;
    if (index > 0) ref.watch(homeAcademicCoursesProvider(index - 1));
    if (index < _lastClass) ref.watch(homeAcademicCoursesProvider(index + 1));

    final async = ref.watch(homeAcademicCoursesProvider(index));
    final incoming = async.asData?.value;
    if (incoming != null) {
      _show(index, incoming);
    } else if (async.hasError && _shownIndex != index) {
      _show(index, const [], message: 'Courses could not be loaded.');
    }

    final pending = _shownIndex != index;
    final courses = _shown;

    final Widget body;
    if (courses == null) {
      body = const SizedBox(width: double.infinity, height: 4);
    } else if (_message != null) {
      body = SizedBox(
        width: double.infinity,
        child: Text(
          _message!,
          style: GoogleFonts.figtree(fontSize: 13, color: _gray),
        ),
      );
    } else if (courses.isEmpty) {
      body = SizedBox(
        width: double.infinity,
        child: Text(
          'No courses for this class yet.',
          style: GoogleFonts.figtree(fontSize: 13, color: _gray),
        ),
      );
    } else {
      body = CourseCardGrid(
        courses: courses,
        onTap: (course) => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CourseDetailPage(course: course)),
        ),
      );
    }

    return ClipRect(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 340),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) {
            return Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            );
          },
          transitionBuilder: (child, animation) {
            final entering = child.key == ValueKey<Object?>(_shownIndex);
            final beginX = entering
                ? (_forward ? 0.18 : -0.18)
                : (_forward ? -0.18 : 0.18);
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(beginX, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<Object?>(_shownIndex ?? 'empty'),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: pending ? 0.45 : 1,
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}
