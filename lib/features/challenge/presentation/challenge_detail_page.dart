import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

enum ChallengeKind { quiz, video, code }

class ChallengeDetail {
  const ChallengeDetail({
    required this.kind,
    required this.title,
    required this.author,
    required this.rewardXp,
    required this.playersJoined,
    required this.closes,
    required this.instructions,
    required this.difficulty,
    required this.timeLeft,
    required this.difficultyColor,
    required this.playersLabel,
    this.questions = 12,
    this.answered = 0,
    this.minutes = 10,
    this.passPercent = 80,
  });

  final ChallengeKind kind;
  final String title;
  final String author;
  final int rewardXp;
  final int playersJoined;
  final String closes;
  final List<String> instructions;
  final String difficulty;
  final String timeLeft;
  final Color difficultyColor;
  final String playersLabel;
  final int questions;
  final int answered;
  final int minutes;
  final int passPercent;
}

const _bg = Color(0xFFFAF9F6);
const _ink = Color(0xFF111827);
const _gray = Color(0xFF4B5563);
const _soft = Color(0xFF9CA3AF);
const _line = Color(0xFFE5E7EB);
const _gold = Color(0xFFFFD233);

class ChallengeDetailPage extends StatefulWidget {
  const ChallengeDetailPage({super.key, required this.challenge});

  final ChallengeDetail challenge;

  @override
  State<ChallengeDetailPage> createState() => _ChallengeDetailPageState();
}

class _ChallengeDetailPageState extends State<ChallengeDetailPage> {
  static const _videoMaxBytes = 100 * 1024 * 1024;
  static const _zipMaxBytes = 50 * 1024 * 1024;

  String? _fileName;

  ChallengeDetail get challenge => widget.challenge;

  bool get _canSubmit => switch (challenge.kind) {
    ChallengeKind.quiz => true,
    ChallengeKind.video || ChallengeKind.code => _fileName != null,
  };

  Future<void> _pickVideo() async {
    try {
      final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (!mounted || file == null) return;
      final bytes = await file.length();
      if (bytes > _videoMaxBytes) {
        _note('Each video must be 100 MB or smaller.');
        return;
      }
      setState(() => _fileName = file.name);
    } on PlatformException {
      _note('Could not open your videos.');
    }
  }

  Future<void> _pickZip() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final bytes = file.size;
      if (bytes > _zipMaxBytes) {
        _note('Each ZIP must be 50 MB or smaller.');
        return;
      }
      setState(() => _fileName = file.name);
    } on PlatformException {
      _note('Could not open your files.');
    }
  }

  void _submit() {
    if (!_canSubmit) return;
    final message = switch (challenge.kind) {
      ChallengeKind.quiz => 'Quiz started.',
      ChallengeKind.video => 'Video submitted.',
      ChallengeKind.code => 'ZIP submitted.',
    };
    _note(message);
  }

  void _note(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _ink,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back, color: _ink),
                  ),
                  Text(
                    'Challenge details',
                    style: GoogleFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.asset(
                        'assets/figma/challenges/featured-challenge.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: Color(0xFF1E1B4B)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    challenge.title,
                    style: GoogleFonts.manrope(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Challenge created by ${challenge.author}',
                    style: GoogleFonts.figtree(fontSize: 13, color: _gray),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _stat(
                          '${challenge.rewardXp} XP',
                          'Completion reward',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _stat(
                          _players(challenge.playersJoined),
                          'Joined by',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Closes ${challenge.closes}',
                    style: GoogleFonts.figtree(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    challenge.instructions.first,
                    style: GoogleFonts.figtree(
                      fontSize: 14,
                      height: 1.45,
                      color: _gray,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 1; i < challenge.instructions.length; i++) ...[
                    _step(i, challenge.instructions[i]),
                    const SizedBox(height: 12),
                  ],
                  ...switch (challenge.kind) {
                    ChallengeKind.quiz => [_progress()],
                    ChallengeKind.video => [_uploadVideo()],
                    ChallengeKind.code => [_uploadZip()],
                  },
                  const SizedBox(height: 20),
                  _action(),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(switch (challenge.kind) {
                      ChallengeKind.quiz => 'Free entry · One attempt only',
                      ChallengeKind.video =>
                        'Upload a video to enable submission',
                      ChallengeKind.code => 'Upload a ZIP to enable submission',
                    }, style: GoogleFonts.figtree(fontSize: 12, color: _soft)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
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
          Text(label, style: GoogleFonts.figtree(fontSize: 11, color: _soft)),
        ],
      ),
    );
  }

  Widget _step(int number, String text) {
    final parts = text.split('\n');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
          child: Text(
            '$number',
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                parts.first,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              if (parts.length > 1)
                Text(
                  parts.sublist(1).join('\n'),
                  style: GoogleFonts.figtree(
                    fontSize: 12,
                    height: 1.4,
                    color: _gray,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _progress() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Your progress',
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const Spacer(),
              Text(
                '${challenge.answered} / ${challenge.questions} answered',
                style: GoogleFonts.figtree(fontSize: 12, color: _gray),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _mini('${challenge.questions}', 'questions'),
              _mini('${challenge.minutes} min', 'time limit'),
              _mini('${challenge.passPercent}%', 'to pass'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'The timer starts when you begin. You cannot pause or restart this attempt.',
            style: GoogleFonts.figtree(fontSize: 12, height: 1.4, color: _gray),
          ),
        ],
      ),
    );
  }

  Widget _mini(String value, String label) {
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
          Text(label, style: GoogleFonts.figtree(fontSize: 11, color: _soft)),
        ],
      ),
    );
  }

  Widget _uploadVideo() {
    return _uploadCard(
      title: 'Upload your video',
      action: _fileName == null ? 'Choose a video to upload' : _fileName!,
      hint: 'MP4 or MOV  ·  30–120 sec  ·  Max 100 MB\nNo video selected',
      onTap: _pickVideo,
    );
  }

  Widget _uploadZip() {
    return _uploadCard(
      title: 'Upload your source code',
      action: _fileName == null ? 'Choose a ZIP to upload' : _fileName!,
      hint: 'ZIP only  ·  Max 50 MB\nNo ZIP selected',
      onTap: _pickZip,
    );
  }

  Widget _uploadCard({
    required String title,
    required String action,
    required String hint,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.manrope(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _line),
            ),
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF3F4F6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: _ink),
                ),
                const SizedBox(height: 8),
                Text(
                  action,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _fileName == null ? hint : 'Ready to submit',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.figtree(
                    fontSize: 12,
                    height: 1.4,
                    color: _soft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _action() {
    final label = switch (challenge.kind) {
      ChallengeKind.quiz => 'Start quiz',
      ChallengeKind.video => 'Submit video',
      ChallengeKind.code => 'Submit ZIP',
    };
    return GestureDetector(
      onTap: _canSubmit ? _submit : null,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _canSubmit ? _gold : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _canSubmit ? _ink : _soft,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward,
              size: 18,
              color: _canSubmit ? _ink : _soft,
            ),
          ],
        ),
      ),
    );
  }

  String _players(int count) {
    final digits = count.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
