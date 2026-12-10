import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

// ---------------------------------------------------------------------------
// Design tokens — measured off the reference screen at a 360 dp width.
// ---------------------------------------------------------------------------
const _cream = Color(0xFFF6F4EE);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF9CA3AF);
const _mutedDark = Color(0xFF6B7280);
const _amber = Color(0xFFFBBF24);

const _coin = 'assets/figma/challenges/lb_coin.png';
const _trophy = 'assets/figma/challenges/lb_trophy.svg';
const _refresh = 'assets/figma/challenges/lb_updated.svg';
const _starSide = 'assets/figma/challenges/lb_star_side.svg';
const _starMid = 'assets/figma/challenges/lb_star_mid.svg';

/// The podium is a 360-wide composition: 16 dp gutters, three 104 dp blocks and
/// 8 dp between them. Heights are fixed, the three blocks share one baseline and
/// fade out into the page background.
const _sidePad = 16.0;
const _blockGap = 8.0;
const _podiumHeight = 300.0;

class _Rank {
  const _Rank(this.place, this.name, this.handle, this.points, this.avatar);

  final int place;
  final String name;
  final String handle;
  final String points;
  final String avatar;
}

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  static const _rows = <_Rank>[
    _Rank(4, 'Gifs', '@gifs', '987', 'assets/figma/challenges/lb_gifs.png'),
    _Rank(
      5,
      'IZtream',
      '@iztreamlive',
      '890',
      'assets/figma/challenges/lb_iztream.png',
    ),
    _Rank(
      6,
      'Iztreamm',
      '@Iztreamsss',
      '678',
      'assets/figma/challenges/lb_iztreamm.png',
    ),
    _Rank(
      7,
      'Bootcamp',
      '@Ictbootcamp',
      '678',
      'assets/figma/challenges/lb_bootcamp.png',
    ),
    _Rank(
      8,
      'Skill Sikka',
      '@skillsikkaapp',
      '678',
      'assets/figma/challenges/lb_skillsikka.png',
    ),
    _Rank(
      9,
      'Assets',
      '@assets',
      '678',
      'assets/figma/challenges/lb_assets.png',
    ),
    _Rank(
      9,
      'Assets',
      '@assets',
      '678',
      'assets/figma/challenges/lb_assets.png',
    ),
    _Rank(
      9,
      'Assets',
      '@assets',
      '678',
      'assets/figma/challenges/lb_assets.png',
    ),
    _Rank(
      9,
      'Assets',
      '@assets',
      '678',
      'assets/figma/challenges/lb_assets.png',
    ),
    _Rank(
      9,
      'Assets',
      '@assets',
      '678',
      'assets/figma/challenges/lb_assets.png',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _SunburstPainter()),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const _Header(),
                const _Podium(),
                const SizedBox(height: 16),
                const _UpdatedLabel(),
                const SizedBox(height: 15),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      for (final row in _rows) ...[
                        _RankCard(
                          place: row.place,
                          name: row.name,
                          handle: row.handle,
                          points: row.points,
                          avatar: row.avatar,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_sidePad, 17, _sidePad, 13),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            const _BackButton(),
            const SizedBox(width: 14),
            Text(
              'Leaderboard',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _ink,
                height: 1.1,
              ),
            ),
            const Spacer(),
            const _RolePill(),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.arrow_back_rounded, size: 19, color: _ink),
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.only(left: 16, right: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE9E6E0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Student',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _ink,
              height: 1.1,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: _ink),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Podium
// ---------------------------------------------------------------------------
class _Podium extends StatelessWidget {
  const _Podium();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final blockWidth =
            (constraints.maxWidth - _sidePad * 2 - _blockGap * 2) / 3;
        final firstLeft = _sidePad;
        final secondLeft = firstLeft + blockWidth + _blockGap;
        final thirdLeft = secondLeft + blockWidth + _blockGap;

        return SizedBox(
          height: _podiumHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Blocks first so every avatar and label paints above them.
              Positioned(
                left: firstLeft,
                top: 167.5,
                width: blockWidth,
                height: 132.5,
                child: const _Pedestal(
                  place: '2',
                  starTop: 25.8,
                  numberGap: 4,
                  wreath: 'assets/figma/challenges/lb_wreath_side.svg',
                  colors: [
                    Color(0xFFD3DDFE),
                    Color(0xFFA9BBFE),
                    Color(0xFFB8C8FE),
                    Color(0xFFD2DDFE),
                    Color(0x00E3EAFE),
                  ],
                  stops: [0, 0.17, 0.4, 0.7, 1],
                ),
              ),
              Positioned(
                left: thirdLeft,
                top: 185.5,
                width: blockWidth,
                height: 114.5,
                child: const _Pedestal(
                  place: '3',
                  starTop: 22,
                  numberGap: 3,
                  wreath: 'assets/figma/challenges/lb_wreath_side.svg',
                  colors: [
                    Color(0xFFF9BBA6),
                    Color(0xFFF69C7D),
                    Color(0xFFFAB69D),
                    Color(0xFFFDD3C2),
                    Color(0x00FDEAE2),
                  ],
                  stops: [0, 0.13, 0.57, 0.75, 1],
                ),
              ),
              Positioned(
                left: secondLeft,
                top: 118,
                width: blockWidth,
                height: 182,
                child: const _Pedestal(
                  place: '1',
                  starTop: 32.2,
                  numberGap: 7,
                  wreath: 'assets/figma/challenges/lb_wreath_first.svg',
                  colors: [
                    Color(0xFFFDE06B),
                    Color(0xFFF8C71B),
                    Color(0xFFF5B800),
                    Color(0xFFF9CB14),
                    Color(0x00FACC15),
                  ],
                  stops: [0, 0.06, 0.12, 0.62, 1],
                ),
              ),
              Positioned(
                left: firstLeft,
                top: 64.5,
                width: blockWidth,
                child: const _Contender(
                  name: 'Mr. Crow',
                  score: '1.103',
                  avatar: 'assets/figma/challenges/lb_evander.png',
                  tint: Color(0xFFEAE8E3),
                  gap: 4.5,
                ),
              ),
              Positioned(
                left: thirdLeft,
                top: 78.7,
                width: blockWidth,
                child: const _Contender(
                  name: 'The OG',
                  score: '1.924',
                  avatar: 'assets/figma/challenges/lb_evander.png',
                  tint: Color(0xFFEAE8E3),
                  gap: 4.5,
                ),
              ),
              Positioned(
                left: secondLeft,
                top: 13.6,
                width: blockWidth,
                child: const _Contender(
                  name: 'Shuvanga',
                  score: '1.242',
                  avatar: 'assets/figma/challenges/lb_photo_shuvanga.png',
                  gap: 6.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Avatar, name and coin score — the column that sits on top of a pedestal.
class _Contender extends StatelessWidget {
  const _Contender({
    required this.name,
    required this.score,
    required this.avatar,
    required this.gap,
    this.tint = Colors.white,
  });

  final String name;
  final String score;
  final String avatar;
  final double gap;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AvatarTile(asset: avatar, tint: tint),
        SizedBox(height: gap),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _ink,
            height: 1.2,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(_coin, width: 15, height: 15, fit: BoxFit.contain),
            const SizedBox(width: 4),
            Text(
              score,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: _muted,
                height: 1.3,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({required this.asset, this.tint = Colors.white});

  final String asset;

  /// Backing colour behind the art. The crow cut-out is transparent, and the
  /// reference shows it on a warm grey plate rather than on the white rim.
  final Color tint;

  static const _size = 52.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: ColoredBox(
                    color: tint,
                    child: Image.asset(asset, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
          ),
          // Online dot, centred on the tile's top edge.
          Positioned(
            top: -4.5,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: _amber,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single ranked block: chamfered top, vertical gradient that dissolves into
/// the page background, star row, rank number and dotted laurel arc.
class _Pedestal extends StatelessWidget {
  const _Pedestal({
    required this.place,
    required this.starTop,
    required this.numberGap,
    required this.wreath,
    required this.colors,
    required this.stops,
  });

  final String place;
  final double starTop;
  final double numberGap;
  final String wreath;
  final List<Color> colors;
  final List<double> stops;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _PedestalPainter(colors, stops)),
        ),
        Positioned(
          top: starTop,
          left: 0,
          right: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  _Star(asset: _starSide, size: 7.5),
                  SizedBox(width: 5.5),
                  _Star(asset: _starMid, size: 12),
                  SizedBox(width: 5.5),
                  _Star(asset: _starSide, size: 7.5),
                ],
              ),
              SizedBox(height: numberGap),
              SizedBox(
                width: 76,
                height: 42,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: 4,
                      child: SvgPicture.asset(wreath, width: 68, height: 51),
                    ),
                    Text(
                      place,
                      style: GoogleFonts.inter(
                        fontSize: 39,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Star extends StatelessWidget {
  const _Star({required this.asset, required this.size});

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(asset, width: size, height: size);
  }
}

class _PedestalPainter extends CustomPainter {
  const _PedestalPainter(this.colors, this.stops);

  final List<Color> colors;
  final List<double> stops;

  /// The top corners are cut on a steep chamfer, which is what gives the block
  /// its plinth-like silhouette.
  static const _inset = 10.0;
  static const _bevel = 17.0;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(_inset, 0)
      ..lineTo(size.width - _inset, 0)
      ..lineTo(size.width, _bevel)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, _bevel)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(Offset.zero & size),
    );

    // A single hairline of light along the top face.
    final edge = Path()
      ..moveTo(0, _bevel)
      ..lineTo(_inset, 0)
      ..lineTo(size.width - _inset, 0)
      ..lineTo(size.width, _bevel);
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant _PedestalPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.stops != stops;
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------
class _UpdatedLabel extends StatelessWidget {
  const _UpdatedLabel();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SvgPicture.asset(_refresh, width: 14, height: 14),
        const SizedBox(width: 6),
        Text(
          'Leaderboard updated 2h ago',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: _mutedDark,
            height: 1.25,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _RankCard extends StatelessWidget {
  const _RankCard({
    required this.place,
    required this.name,
    required this.handle,
    required this.points,
    required this.avatar,
  });

  final int place;
  final String name;
  final String handle;
  final String points;
  final String avatar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 62,
      margin: const EdgeInsets.symmetric(horizontal: _sidePad),
      padding: const EdgeInsets.only(left: 16, right: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          SvgPicture.asset(_trophy, width: 15, height: 15),
          const SizedBox(width: 6),
          Text(
            '$place',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _ink,
              height: 1.1,
            ),
          ),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.asset(
              avatar,
              width: 37,
              height: 37,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  handle,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: _muted,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          Image.asset(_coin, width: 15, height: 15, fit: BoxFit.contain),
          const SizedBox(width: 6),
          Text(
            points,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Background
// ---------------------------------------------------------------------------
/// Radiating cream/white rays behind the whole screen.
class _SunburstPainter extends CustomPainter {
  const _SunburstPainter();

  /// Angular widths, in degrees, of the white wedges. The pattern is mirrored
  /// around the vertical axis, with one broad wedge straight up — an even split
  /// reads as a pinwheel rather than as the reference art.
  static const _wedges = <double>[
    18,
    9,
    7,
    5,
    4,
    3,
    2.5,
    2,
    2,
    2.5,
    3,
    4,
    4,
    3,
    2.5,
    2,
    2,
    2.5,
    3,
    4,
    5,
    7,
    9,
    18,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, 236);
    final radius = size.longestSide * 1.9;
    final paint = Paint()..color = Colors.white;

    final wedgeTotal = _wedges.fold<double>(0, (sum, w) => sum + w);
    final gap = (360 - wedgeTotal) / _wedges.length;

    // Start half a wedge early so the widest one straddles twelve o'clock.
    var angle = -90 - _wedges.first / 2;
    for (final width in _wedges) {
      final sweep = width * math.pi / 180;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..arcTo(
            Rect.fromCircle(center: center, radius: radius),
            angle * math.pi / 180,
            sweep,
            false,
          )
          ..close(),
        paint,
      );
      angle += width + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter oldDelegate) => false;
}
