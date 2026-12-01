import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skillsikka/features/instructors/data/instructor_api.dart';
import 'package:skillsikka/features/instructors/presentation/instructor_profile.dart';

class InstructorCarousel extends StatefulWidget {
  const InstructorCarousel({super.key, this.instructors});

  /// The live list, up to four. Null keeps the designed four portraits, which
  /// is what the layout test measures.
  final List<PublicInstructor>? instructors;

  @override
  State<InstructorCarousel> createState() => _InstructorCarouselState();
}

class _InstructorCarouselState extends State<InstructorCarousel> {
  int _selectedIndex = 0;

  List<_CarouselInstructor> get _shown {
    final live = widget.instructors;
    if (live != null) {
      return [
        for (final instructor in live.take(4))
          _CarouselInstructor(
            id: instructor.id,
            image: instructor.photoUrl,
            network: instructor.photoUrl.startsWith('http'),
            name: instructor.name,
            specialty: instructor.specialty,
            students: instructor.studentsLabel,
            courses: instructor.coursesLabel,
            preview: instructor,
          ),
      ];
    }
    return _fallback;
  }

  static const _fallback = <_CarouselInstructor>[
    _CarouselInstructor(
      image: 'instructor.png',
      name: 'Shuvanga Karki',
      specialty: 'Adobe Certified Instructor',
      students: '915,213 students',
      courses: '40 courses',
    ),
    _CarouselInstructor(
      image: 'instructor2.png',
      name: 'Dr. Sarah Pakhrin',
      specialty: 'PhD in Pure Mathematics',
      students: '124,500 students',
      courses: '12 courses',
    ),
    _CarouselInstructor(
      image: 'instructor3.png',
      name: 'Alexa Thapa',
      specialty: 'Senior Python Developer',
      students: '89,200 students',
      courses: '8 courses',
    ),
    _CarouselInstructor(
      image: 'instructor4.png',
      name: 'Anush Shrestha',
      specialty: 'Senior Front-End Lead',
      students: '215,000 students',
      courses: '15 courses',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 420);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 34),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = _shown.length;
          if (count == 0) return const SizedBox(height: 165);
          final selected = _selectedIndex.clamp(0, count - 1);
          final gaps = count <= 1 ? 0.0 : 16 + 8.0 * (count - 2);
          final narrowCount = count - 1;
          final cardsWidth = constraints.maxWidth - gaps;
          final unit = 178 + narrowCount * 45.43;
          final narrowWidth = narrowCount == 0
              ? 0.0
              : cardsWidth * 45.43 / unit;
          final wideWidth = cardsWidth - narrowCount * narrowWidth;
          return SizedBox(
            height: 165,
            child: Row(
              children: [
                for (var index = 0; index < _shown.length; index++) ...[
                  if (index > 0) SizedBox(width: index == 1 ? 16 : 8),
                  AnimatedContainer(
                    key: ValueKey('instructor-card-$index'),
                    duration: duration,
                    curve: Curves.easeInOutCubic,
                    width: index == selected ? wideWidth : narrowWidth,
                    height: 165,
                    child: Semantics(
                      button: true,
                      selected: index == selected,
                      label: 'Select ${_shown[index].name}',
                      child: Material(
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            if (selected != index) {
                              setState(() => _selectedIndex = index);
                              return;
                            }

                            final person = _shown[index];
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InstructorProfilePage(
                                  instructorId: person.id,
                                  preview: person.preview,
                                ),
                              ),
                            );
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Ink.image(
                                image: _shown[index].network
                                    ? NetworkImage(_shown[index].image)
                                    : AssetImage(
                                        'assets/figma/homescreen/${_shown[index].image}',
                                      ),
                                fit: BoxFit.cover,
                              ),
                              if (index == selected)
                                IgnorePointer(
                                  child: ClipRect(
                                    child: OverflowBox(
                                      alignment: Alignment.bottomLeft,
                                      minWidth: wideWidth,
                                      maxWidth: wideWidth,
                                      child: _details(index),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _details(int index) {
    final instructor = _shown[index];
    return Container(
      alignment: Alignment.bottomLeft,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x80000000)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            instructor.name,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: GoogleFonts.manrope(
              color: const Color(0xFFFFF8E2),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          for (final text in [
            instructor.specialty,
            instructor.students,
            instructor.courses,
          ])
            Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: GoogleFonts.inter(
                color: const Color(0xFFFFF8E2),
                fontSize: 8,
                fontWeight: text == instructor.courses
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }
}

class _CarouselInstructor {
  const _CarouselInstructor({
    required this.image,
    required this.name,
    required this.specialty,
    required this.students,
    required this.courses,
    this.id,
    this.network = false,
    this.preview,
  });

  final int? id;
  final String image;
  final bool network;
  final String name;
  final String specialty;
  final String students;
  final String courses;
  final PublicInstructor? preview;
}
