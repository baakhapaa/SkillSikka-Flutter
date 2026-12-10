import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/api_error.dart';
import '../../../core/widgets/api_error_snack.dart';
import '../../../core/widgets/course_image.dart';
import '../../../core/widgets/location_prompt_dialog.dart';
import '../../courses/data/course_summary.dart';
import '../data/shorts_api.dart';

const _cream = Color(0xFFFAF9F6);
const _ink = Color(0xFF111827);
const _gold = Color(0xFFE6B800);

/// The upload card's limit. A larger file never leaves the phone.
const shortVideoMaxBytes = 200 * 1024 * 1024;

class PickedShortVideo {
  const PickedShortVideo({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
}

class PickedShortCover {
  const PickedShortCover({required this.path, required this.name});

  final String path;
  final String name;
}

/// What the gallery returned. Tests supply these so the OS dialog never runs.
sealed class GalleryPick {
  const GalleryPick();
}

class GalleryDenied extends GalleryPick {
  const GalleryDenied();
}

class GalleryCancelled extends GalleryPick {
  const GalleryCancelled();
}

class GalleryChosen extends GalleryPick {
  const GalleryChosen(this.video);

  final PickedShortVideo video;
}

/// Asks for the video library as soon as Create Shorts opens.
///
/// `image_picker` only prompts while a file is being chosen, and current
/// Android often skips that prompt. This runs first so the allow dialog is
/// the first thing the instructor sees.
Future<bool> requestShortVideoAccess() async {
  try {
    final permission = Platform.isIOS ? Permission.photos : Permission.videos;
    var status = await permission.status;
    if (!status.isGranted && !status.isLimited) {
      status = await permission.request();
    }
    return status.isGranted || status.isLimited;
  } on Object {
    return false;
  }
}

/// Opens the phone gallery for a video. Access is requested before this.
Future<GalleryPick> pickShortFromGallery() async {
  try {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null) return const GalleryCancelled();
    return GalleryChosen(
      PickedShortVideo(
        path: file.path,
        name: file.name,
        sizeBytes: await file.length(),
      ),
    );
  } on PlatformException {
    return const GalleryDenied();
  }
}

/// Opens the phone gallery for a cover image.
Future<PickedShortCover?> pickShortCoverFromGallery() async {
  try {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    return PickedShortCover(path: file.path, name: file.name);
  } on PlatformException {
    return null;
  }
}

/// Instructor studio: pick a video from the gallery, then draft or publish it.
class CreateShortPage extends StatefulWidget {
  const CreateShortPage({
    super.key,
    required this.api,
    this.courses = const [],
    this.requestAccess = requestShortVideoAccess,
    this.pickVideo = pickShortFromGallery,
    this.pickCover = pickShortCoverFromGallery,
  });

  final ShortsApi api;
  final List<CourseSummary> courses;

  /// Runs when the page opens, before the upload card is used.
  final Future<bool> Function() requestAccess;
  final Future<GalleryPick> Function() pickVideo;
  final Future<PickedShortCover?> Function()? pickCover;

  @override
  State<CreateShortPage> createState() => _CreateShortPageState();
}

enum _Step { upload, preview, details, cover, quiz }

class _CreateShortPageState extends State<CreateShortPage> {
  _Step _step = _Step.upload;
  PickedShortVideo? _video;
  PickedShortCover? _cover;
  VideoPlayerController? _player;
  String? _accessMessage;
  bool _picking = false;
  bool _saving = false;
  int? _savedId;
  String? _videoUrl;
  String? _coverUrl;

  final _title = TextEditingController();
  final _caption = TextEditingController();
  final _tag = TextEditingController();
  final _tags = <String>[];
  bool _stem = false;
  ShortTopic? _stemTopic;
  List<ShortTopic> _stemTopics = const [];
  CourseSummary? _course;
  double _trimStart = 0;
  double _trimEnd = 1;
  double _coverAt = 0.42;
  bool _courseOpen = false;
  int _passMark = 60;
  int _attempts = 1;
  final _questions = <_ShortQuestion>[_ShortQuestion()];
  final _xp = TextEditingController(text: '50');
  final _pts = TextEditingController(text: '25');
  final _bonus = TextEditingController(text: '50');

  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _askAccess();
    });
    _loadStemTopics();
  }

  Future<void> _loadStemTopics() async {
    try {
      final topics = await widget.api.stemTopics();
      if (!mounted) return;
      setState(() => _stemTopics = topics);
    } on Object {
      // The switch still shows. Saving asks for a topic when the list is empty.
    }
  }

  /// The same kind of popup as the location prompt: Allow continues, Deny
  /// leaves the upload card in place.
  Future<void> _askAccess() async {
    if (_asking || !mounted) return;
    _asking = true;
    final allow = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Video access',
      barrierColor: const Color(0x66101828),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const _VideoAccessDialog(),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    _asking = false;
    if (!mounted) return;
    if (allow != true) {
      setState(() {
        _accessMessage = 'Allow access to your videos to upload a Short.';
      });
      return;
    }
    setState(() => _accessMessage = null);
    await widget.requestAccess();
    if (!mounted) return;
    await _chooseVideo();
  }

  @override
  void dispose() {
    _player?.removeListener(_onPlayback);
    _player?.dispose();
    _title.dispose();
    _caption.dispose();
    _tag.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    _xp.dispose();
    _pts.dispose();
    _bonus.dispose();
    super.dispose();
  }

  Future<void> _chooseVideo() async {
    if (_picking) return;
    if (_accessMessage != null) {
      await _askAccess();
      if (!mounted || _accessMessage != null) return;
    }
    setState(() => _picking = true);
    final pick = await widget.pickVideo();
    if (!mounted) return;
    if (pick is GalleryDenied) {
      setState(() => _picking = false);
      if (_video == null && mounted) Navigator.of(context).pop();
      return;
    }
    if (pick is! GalleryChosen) {
      setState(() => _picking = false);
      if (_video == null && mounted) Navigator.of(context).pop();
      return;
    }
    if (pick.video.sizeBytes > shortVideoMaxBytes) {
      setState(() => _picking = false);
      _snack('Each Short must be 200MB or smaller.');
      return;
    }
    await _player?.dispose();
    _player = null;
    setState(() {
      _video = pick.video;
      _picking = false;
      _step = _Step.preview;
      _videoUrl = null;
    });
    await _startPreview(pick.video.path);
  }

  bool _seeking = false;
  bool _scrubbing = false;
  double? _scrub;
  int _scrubGeneration = 0;

  Future<void> _startPreview(String path) async {
    try {
      final controller = VideoPlayerController.file(File(path));
      await controller.initialize();
      await controller.setLooping(false);
      controller.addListener(_onPlayback);
      if (!mounted) {
        controller.removeListener(_onPlayback);
        await controller.dispose();
        return;
      }
      setState(() => _player = controller);
    } on Object {
      // A test clip, or a file the player cannot open, still continues.
    }
  }

  /// The black mark is the playhead. It follows [VideoPlayerController.position]
  /// while the clip plays, and stays put while it is paused. Playback stays
  /// inside the yellow trim: the left handle is the start, the right is the end.
  void _onPlayback() {
    final player = _player;
    if (!mounted || player == null || !player.value.isInitialized) return;
    final length = player.value.duration;
    if (length > Duration.zero && player.value.isPlaying && !_seeking) {
      final end = _point(length, _trimEnd);
      if (player.value.position >= end) {
        _seeking = true;
        player.seekTo(_point(length, _trimStart)).whenComplete(() {
          _seeking = false;
        });
      }
    }
    if (!_scrubbing && _scrub != null && length > Duration.zero) {
      final reported =
          player.value.position.inMilliseconds / length.inMilliseconds;
      if ((reported - _scrub!).abs() < 0.02) _scrub = null;
    }
    setState(() {});
  }

  void _scrubTo(double fraction) {
    final player = _player;
    _scrubbing = true;
    setState(() => _scrub = fraction);
    if (player == null || !player.value.isInitialized) return;
    final length = player.value.duration;
    if (length <= Duration.zero) return;
    _seeking = true;
    final generation = ++_scrubGeneration;
    player.seekTo(_point(length, fraction)).whenComplete(() {
      if (!mounted || generation != _scrubGeneration) return;
      _seeking = false;
      if (!_scrubbing) setState(() => _scrub = null);
    });
  }

  void _scrubEnd() {
    _scrubbing = false;
    if (_player == null || !_player!.value.isInitialized) {
      setState(() => _scrub = null);
    }
  }

  void _togglePlay() {
    final player = _player;
    if (player == null || !player.value.isInitialized) return;
    if (player.value.isPlaying) {
      player.pause();
      return;
    }
    final length = player.value.duration;
    final start = _point(length, _trimStart);
    final end = _point(length, _trimEnd);
    final position = player.value.position;
    if (position < start || position >= end) {
      player.seekTo(start);
    }
    player.play();
  }

  Future<void> _chooseCover() async {
    final pick = widget.pickCover;
    if (pick == null) return;
    final cover = await pick();
    if (!mounted || cover == null) return;
    setState(() {
      _cover = cover;
      _coverUrl = null;
    });
  }

  void _addTag() {
    final tag = _tag.text.trim().replaceAll('#', '');
    if (tag.isEmpty) return;
    if (_tags.contains(tag)) {
      _tag.clear();
      return;
    }
    setState(() {
      _tags.add(tag);
      _tag.clear();
    });
  }

  String get _captionBody {
    final text = _caption.text.trim();
    if (_tags.isEmpty) return text;
    final marks = _tags.map((tag) => '#$tag').join(' ');
    if (text.isEmpty) return marks;
    return '$text $marks';
  }

  Future<void> _save({required bool publish}) async {
    final video = _video;
    final title = _title.text.trim();
    if (video == null || _saving) return;
    if (title.isEmpty) {
      _snack('Add a title to continue.');
      return;
    }
    if (_stem && _stemTopic == null) {
      _snack('Choose a STEM topic.');
      return;
    }
    setState(() => _saving = true);
    try {
      final videoUrl = _videoUrl ??= await widget.api.uploadMedia(
        path: video.path,
        fileName: video.name,
        kind: 'video',
      );
      final cover = _cover;
      if (cover != null && _coverUrl == null) {
        _coverUrl = await widget.api.uploadMedia(
          path: cover.path,
          fileName: cover.name,
          kind: 'cover',
        );
      }
      final length = _player?.value.duration ?? Duration.zero;
      final id = await widget.api.saveShort(
        id: _savedId,
        title: title,
        caption: _captionBody,
        videoUrl: videoUrl,
        thumbnailUrl: _coverUrl,
        courseId: _course?.id,
        coverFrameSeconds: cover == null
            ? _point(length, _coverAt).inSeconds
            : null,
        topicId: _stem ? _stemTopic?.id : null,
        publish: publish,
      );
      if (!mounted) return;
      setState(() {
        _savedId = id;
        _saving = false;
      });
      _snack(publish ? 'Short published.' : 'Draft saved.');
      if (publish) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showApiErrorSnack(context, error);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _back() {
    switch (_step) {
      case _Step.upload:
        Navigator.of(context).pop();
      case _Step.preview:
        Navigator.of(context).pop();
      case _Step.details:
        setState(() => _step = _Step.preview);
      case _Step.cover:
      case _Step.quiz:
        setState(() => _step = _Step.details);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: _circleButton(Icons.arrow_back, 'Back', _back),
              ),
            ),
            Expanded(child: _body()),
            if (_step != _Step.upload) _footer(),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    return switch (_step) {
      _Step.upload => _upload(),
      _Step.preview => _preview(),
      _Step.details => _details(),
      _Step.cover => _coverPicture(),
      _Step.quiz => _quizPage(),
    };
  }

  Widget _upload() {
    final message = _accessMessage;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.figtree(fontSize: 14, color: _ink, height: 1.4),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: _askAccess,
            child: Text(
              'Try again',
              style: GoogleFonts.figtree(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _gold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview() {
    final video = _video;
    final player = _player;
    final ready = player != null && player.value.isInitialized;
    final length = ready ? player.value.duration : Duration.zero;
    final position = ready ? player.value.position : Duration.zero;
    final start = _point(length, _trimStart);
    final end = _point(length, _trimEnd);
    final span = end - start;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: AspectRatio(
            aspectRatio: 4 / 5,
            child: ColoredBox(
              color: const Color(0xFF1C1917),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (player != null &&
                      player.value.isInitialized &&
                      !player.value.size.isEmpty)
                    _CoverVideo(player: player)
                  else
                    Center(
                      child: Text(
                        video?.name ?? '',
                        style: GoogleFonts.figtree(color: Colors.white),
                      ),
                    ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _glassPill(
                      leading: const _GoldDot(),
                      text: _qualityLabel(ready ? player.value.size : null),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: _glassPill(
                      text: video == null ? '' : _sizeLabel(video.sizeBytes),
                      emphasize: true,
                    ),
                  ),
                  Center(
                    child: GestureDetector(
                      onTap: ready ? _togglePlay : null,
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          ready && player.value.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: const Color(0xFF292524),
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Row(
                      children: [
                        Flexible(
                          child: _glassPill(
                            leading: const Icon(
                              Icons.graphic_eq_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            text: video?.name ?? '',
                            trailing: const Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _glassPill(
                          spans: [
                            TextSpan(
                              text: _clock(position),
                              style: const TextStyle(color: Color(0xFFFFD54F)),
                            ),
                            const TextSpan(text: ' / '),
                            TextSpan(text: _clock(length)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(
            style: GoogleFonts.figtree(
              fontSize: 13,
              color: const Color(0xFF78716C),
            ),
            children: [
              const TextSpan(text: 'Range: '),
              TextSpan(
                text:
                    '${_clock(start)}  →  ${_clock(end)}  (${(span.inMilliseconds / 1000).toStringAsFixed(1)}s)',
                style: GoogleFonts.figtree(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFE6B323),
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        _TrimBar(
          start: _trimStart,
          end: _trimEnd,
          playhead:
              _scrub ??
              (length == Duration.zero
                  ? 0
                  : (position.inMilliseconds / length.inMilliseconds).clamp(
                      0.0,
                      1.0,
                    )),
          onChanged: (start, end) => setState(() {
            _trimStart = start;
            _trimEnd = end;
          }),
          onSeek: _scrubTo,
          onSeekEnd: _scrubEnd,
        ),
        const SizedBox(height: 14),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE14A),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26C4A024),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.content_cut_rounded, size: 16, color: _ink),
                const SizedBox(width: 6),
                Text(
                  'Trim',
                  style: GoogleFonts.figtree(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _details() {
    final published = widget.courses.where((course) => course.isPublished);
    final chosen = _course;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Center(child: _clipFrame(width: 138, height: 204, editCover: true)),
        const SizedBox(height: 18),
        _fieldLabel('Short title', required: true),
        TextField(
          key: const Key('short-title'),
          controller: _title,
          style: GoogleFonts.manrope(fontSize: 14, color: _ink),
          decoration: _studioField(hint: 'Short title'),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _fieldLabel('Discription', required: true, pad: false),
            const Spacer(),
            Text(
              '${_caption.text.length} / 150',
              style: GoogleFonts.figtree(
                fontSize: 11,
                color: const Color(0xFF78716C),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(11, 10, 11, 8),
          decoration: BoxDecoration(
            color: const Color(0x0CFFFBEB),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFE7E4DF)),
          ),
          child: Column(
            children: [
              TextField(
                key: const Key('short-caption'),
                controller: _caption,
                maxLength: 150,
                maxLines: 3,
                minLines: 2,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  color: const Color(0xFF1C1917),
                  height: 1.5,
                ),
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => const SizedBox.shrink(),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Write a caption',
                ),
              ),
              const Divider(height: 16, color: Color(0xFFE7E4DF)),
              Row(
                children: [
                  _captionTool(
                    Icons.emoji_emotions_outlined,
                    () => _insertCaption('🔥'),
                  ),
                  _captionTool(
                    Icons.alternate_email,
                    () => _insertCaption('@'),
                  ),
                  _captionTool(Icons.poll_outlined, () => _insertCaption('\n')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _stemSwitch(),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              'SUGGESTED TAGS',
              style: GoogleFonts.figtree(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: const Color(0xFF78716C),
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: _promptTag,
              child: Text(
                '+ Add',
                style: GoogleFonts.figtree(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _gold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in _suggestedTags) _tagChip(tag),
            for (final tag in _tags)
              if (!_suggestedTags.contains(tag)) _tagChip(tag),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1, color: Color(0xFFE5E7EB)),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Quiz',
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Attach a quick quiz to this short',
                    style: GoogleFonts.figtree(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            _goldPill(
              '+ Create',
              onTap: () => setState(() => _step = _Step.quiz),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _linkCourseCard(published.toList(), chosen),
      ],
    );
  }

  static const _suggestedTags = ['clutch', 'winfinity', 'cs2'];

  void _openCover() {
    final player = _player;
    if (player != null && player.value.isInitialized) {
      player.pause();
      final length = player.value.duration;
      if (length > Duration.zero) {
        player.seekTo(_point(length, _coverAt));
      }
    }
    setState(() => _step = _Step.cover);
  }

  void _finishCover() {
    final player = _player;
    if (player != null && player.value.isInitialized) {
      player.pause();
      final length = player.value.duration;
      if (length > Duration.zero) {
        player.seekTo(_point(length, _coverAt));
      }
    }
    setState(() => _step = _Step.details);
  }

  Widget _clipFrame({
    required double width,
    required double height,
    bool editCover = false,
    bool showPlay = true,
  }) {
    final player = _player;
    final ready = player != null && player.value.isInitialized;
    final video = _video;
    return ClipRRect(
      borderRadius: BorderRadius.circular(editCover ? 16 : 22),
      child: SizedBox(
        width: width,
        height: height,
        child: ColoredBox(
          color: const Color(0xFF1C1917),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_cover != null)
                Image.file(
                  File(_cover!.path),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                )
              else if (player != null &&
                  player.value.isInitialized &&
                  !player.value.size.isEmpty)
                _CoverVideo(player: player),
              if (editCover)
                Positioned(
                  left: 10,
                  top: 10,
                  child: GestureDetector(
                    onTap: _openCover,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        'Edit cover',
                        style: GoogleFonts.figtree(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFF4BE5B),
                        ),
                      ),
                    ),
                  ),
                ),
              if (showPlay && _cover == null)
                Center(
                  child: GestureDetector(
                    onTap: ready ? _togglePlay : null,
                    child: Container(
                      width: editCover ? 48 : 64,
                      height: editCover ? 48 : 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        ready && player.value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: const Color(0xFF292524),
                        size: editCover ? 28 : 36,
                      ),
                    ),
                  ),
                ),
              if (!editCover && video != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Row(
                    children: [
                      Flexible(
                        child: _glassPill(
                          leading: const Icon(
                            Icons.graphic_eq_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          text: video.name,
                          trailing: const Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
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

  Widget _coverPicture() {
    final player = _player;
    final ready = player != null && player.value.isInitialized;
    final length = ready ? player.value.duration : Duration.zero;
    final video = _video;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Stack(
          children: [
            _clipFrame(width: double.infinity, height: 420, showPlay: false),
            Positioned(
              left: 12,
              top: 12,
              child: _glassPill(
                leading: const _GoldDot(),
                text: ready
                    ? '${_qualityLabel(player.value.size)}  ·  60 FPS'
                    : 'Video',
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: _glassPill(
                text: video == null ? '' : _sizeLabel(video.sizeBytes),
                emphasize: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.image_outlined, size: 16, color: _ink),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Cover Frame',
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                  if (_cover != null) ...[
                    GestureDetector(
                      onTap: () => setState(() {
                        _cover = null;
                        _coverUrl = null;
                      }),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          'Remove',
                          style: GoogleFonts.figtree(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    ),
                  ],
                  GestureDetector(
                    onTap: _chooseCover,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _cover == null ? '+ UPLOAD CUSTOM' : 'Change',
                        style: GoogleFonts.figtree(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _gold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _cover == null
                      ? 'Drag the line to the frame that will be the cover.'
                      : 'This picture is the cover. Remove it to use a video frame.',
                  style: GoogleFonts.figtree(
                    fontSize: 12,
                    color: const Color(0xFF78716C),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _TrimBar(
                start: 0,
                end: 1,
                playhead: _scrub ?? _coverAt,
                onSeek: _cover == null
                    ? (fraction) {
                        _coverAt = fraction;
                        _scrubTo(fraction);
                      }
                    : null,
                onSeekEnd: _scrubEnd,
              ),
              const SizedBox(height: 4),
              Text(
                _clock(_point(length, _coverAt)),
                style: GoogleFonts.figtree(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _gold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quizPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.psychology_alt_outlined,
                    size: 22,
                    color: _gold,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Quiz',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  _goldPill('+ Create', onTap: _addQuestion),
                ],
              ),
              for (var q = 0; q < _questions.length; q++) ...[
                const SizedBox(height: 16),
                _questionBlock(_questions[q], q),
              ],
              const SizedBox(height: 16),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.star_border_rounded, size: 18, color: _gold),
                  const SizedBox(width: 6),
                  Text(
                    'Quiz Completion Reward',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Award students points upon completing this quiz.',
                style: GoogleFonts.figtree(
                  fontSize: 12,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: _xp,
                      textAlign: TextAlign.center,
                      decoration: _studioField(hint: '50'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'PTS',
                    style: GoogleFonts.figtree(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final bonus in const [25, 50, 100])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _bonusChip(bonus),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.verified_outlined, size: 18, color: _gold),
                  const SizedBox(width: 6),
                  Text(
                    'Pass mark',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mark in const [40, 50, 60, 70, 80])
                    GestureDetector(
                      onTap: () => setState(() => _passMark = mark),
                      child: Container(
                        width: 48,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _passMark == mark
                              ? Colors.white
                              : const Color(0xFFF5F3F0),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _passMark == mark
                                ? _gold
                                : const Color(0xFFE5E7EB),
                            width: _passMark == mark ? 1.6 : 1,
                          ),
                        ),
                        child: Text(
                          '$mark%',
                          style: GoogleFonts.figtree(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _passMark == mark
                                ? _ink
                                : const Color(0xFF57534E),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.replay_rounded, size: 18, color: _gold),
                  const SizedBox(width: 6),
                  Text(
                    'Attempts allowed',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Number of retries for student',
                      style: GoogleFonts.figtree(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                  _roundStep(Icons.remove, () {
                    if (_attempts > 1) setState(() => _attempts -= 1);
                  }),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '$_attempts',
                      style: GoogleFonts.manrope(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _roundStep(
                    Icons.add,
                    () => setState(() => _attempts += 1),
                    filled: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addQuestion() {
    setState(() => _questions.add(_ShortQuestion()));
  }

  Widget _questionBlock(_ShortQuestion draft, int index) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.drag_indicator,
              size: 18,
              color: Color(0xFF9CA3AF),
            ),
            const SizedBox(width: 6),
            Text(
              'Question ${index + 1}',
              style: GoogleFonts.manrope(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const Spacer(),
            if (_questions.length > 1)
              GestureDetector(
                onTap: () => setState(() {
                  _questions.removeAt(index).dispose();
                }),
                child: const Icon(
                  Icons.close,
                  size: 18,
                  color: Color(0xFF9CA3AF),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: draft.question,
          style: GoogleFonts.manrope(fontSize: 15),
          decoration: _studioField(hint: 'What is the SI unit of force?'),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < draft.options.length; i++) ...[
          _quizOption(draft, i),
          const SizedBox(height: 8),
        ],
        GestureDetector(
          onTap: () =>
              setState(() => draft.options.add(TextEditingController())),
          child: Text(
            '+ Add option',
            style: GoogleFonts.figtree(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _gold,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(Icons.lightbulb_outline, size: 18, color: _gold),
            const SizedBox(width: 6),
            Text(
              'Hint & Explanation',
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: draft.hint,
          decoration: _studioField(hint: 'Hint, shown before they answer'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: draft.explanation,
          decoration: _studioField(
            hint: 'Explanation, shown after they answer',
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              'Quiz timer',
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Switch(
              value: draft.timerOn,
              activeThumbColor: Colors.white,
              activeTrackColor: _gold,
              onChanged: (value) => setState(() => draft.timerOn = value),
            ),
          ],
        ),
        Text(
          'Set a time limit for this question only.',
          style: GoogleFonts.figtree(
            fontSize: 12,
            color: const Color(0xFF6B7280),
          ),
        ),
        if (draft.timerOn) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              _timeBox(draft.minutes, 'Minutes', 'min'),
              const SizedBox(width: 12),
              _timeBox(draft.seconds, 'Seconds', 'sec'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Countdown starts when the learner opens this question.',
            style: GoogleFonts.figtree(
              fontSize: 11,
              color: const Color(0xFF9CA3AF),
            ),
          ),
        ],
      ],
    );
  }

  Widget _quizOption(_ShortQuestion draft, int index) {
    final selected = draft.correct == index;
    final letter = String.fromCharCode(65 + index);
    return Row(
      children: [
        GestureDetector(
          onTap: () => setState(() => draft.correct = index),
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? const Color(0xFF22C55E)
                    : const Color(0xFFD1D5DB),
              ),
            ),
            child: Text(
              letter,
              style: GoogleFonts.figtree(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF6B7280),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: draft.options[index],
            decoration:
                _studioField(
                  hint: selected
                      ? 'Option $letter     (correct answer)'
                      : 'Option $letter',
                ).copyWith(
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: selected
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: selected ? const Color(0xFF22C55E) : _gold,
                    ),
                  ),
                ),
          ),
        ),
        IconButton(
          onPressed: draft.options.length <= 2
              ? null
              : () => setState(() {
                  draft.options.removeAt(index).dispose();
                  if (draft.correct >= draft.options.length) draft.correct = 0;
                }),
          icon: const Icon(Icons.close, size: 16, color: Color(0xFF9CA3AF)),
        ),
      ],
    );
  }

  Widget _timeBox(TextEditingController controller, String label, String unit) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.figtree(
              fontSize: 11,
              color: const Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              SizedBox(
                width: 56,
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: _studioField(hint: '00'),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                unit,
                style: GoogleFonts.figtree(
                  fontSize: 12,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bonusChip(int value) {
    final selected = _bonus.text == '$value';
    return GestureDetector(
      onTap: () => setState(() => _bonus.text = '$value'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF3C4) : const Color(0xFFF5F3F0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '+$value',
          style: GoogleFonts.figtree(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? const Color(0xFFB45309) : const Color(0xFF57534E),
          ),
        ),
      ),
    );
  }

  Widget _roundStep(IconData icon, VoidCallback onTap, {bool filled = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: filled ? _gold : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: filled ? _gold : const Color(0xFFE5E7EB)),
        ),
        child: Icon(icon, size: 16, color: filled ? Colors.white : _ink),
      ),
    );
  }

  Widget _linkCourseCard(List<CourseSummary> courses, CourseSummary? chosen) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF6D98A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.school_rounded,
                size: 18,
                color: Color(0xFFE6B800),
              ),
              const SizedBox(width: 8),
              Text(
                'Link Course',
                style: GoogleFonts.manrope(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Attach a related course or masterclass to redirect short viewers into the course.',
            style: GoogleFonts.figtree(
              fontSize: 13,
              height: 1.45,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: courses.isEmpty
                ? null
                : () => setState(() => _courseOpen = !_courseOpen),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 16, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      courses.isEmpty
                          ? 'You have no published courses to link.'
                          : 'Select from your published courses...',
                      style: GoogleFonts.figtree(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Icon(
                    _courseOpen
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: const Color(0xFF64748B),
                  ),
                ],
              ),
            ),
          ),
          if (_courseOpen && courses.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SizedBox(
                height: courses.length * 48.0 > 240
                    ? 240
                    : courses.length * 48.0,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: courses.length,
                  itemBuilder: (context, index) {
                    final course = courses[index];
                    return GestureDetector(
                      onTap: () => setState(() {
                        _course = course;
                        _courseOpen = false;
                      }),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                course.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.figtree(
                                  fontSize: 14,
                                  color: _ink,
                                ),
                              ),
                            ),
                            if (chosen?.id == course.id)
                              const Icon(Icons.check, size: 16, color: _gold),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          if (chosen != null) ...[
            const SizedBox(height: 12),
            _linkedCourse(chosen),
          ],
        ],
      ),
    );
  }

  Widget _linkedCourse(CourseSummary course) {
    final lessons = course.lessonCount ?? 0;
    final price = course.priceLabel.isEmpty ? '' : course.priceLabel;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 64,
              height: 64,
              child: CourseImage(
                course.thumbnailUrl ?? '',
                title: course.title,
                coverSeed: course.id,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        course.title,
                        style: GoogleFonts.manrope(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                          height: 1.3,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _course = null),
                      child: const Icon(
                        Icons.close,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (lessons > 0) '$lessons Lessons',
                    if (price.isNotEmpty) price,
                  ].join(' • '),
                  style: GoogleFonts.figtree(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => setState(() => _courseOpen = true),
                  child: Text(
                    'Change Course',
                    style: GoogleFonts.figtree(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFD97706),
                      decoration: TextDecoration.underline,
                      decorationColor: const Color(0xFFD97706),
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

  Widget _stemSwitch() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STEM',
                    style: GoogleFonts.manrope(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Show this short on the STEM tab',
                    style: GoogleFonts.figtree(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: _stem,
              activeThumbColor: Colors.white,
              activeTrackColor: _gold,
              onChanged: (value) => setState(() {
                _stem = value;
                if (!value) _stemTopic = null;
              }),
            ),
          ],
        ),
        if (_stem) ...[
          const SizedBox(height: 8),
          if (_stemTopics.isEmpty)
            Text(
              'STEM topics are not available right now.',
              style: GoogleFonts.figtree(
                fontSize: 12,
                color: const Color(0xFF6B7280),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final topic in _stemTopics) _stemChip(topic)],
            ),
        ],
      ],
    );
  }

  Widget _stemChip(ShortTopic topic) {
    final on = _stemTopic?.id == topic.id;
    return GestureDetector(
      onTap: () => setState(() => _stemTopic = topic),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? const Color(0x1AE6B800) : const Color(0xFFF5F3F0),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: on ? const Color(0x4DE6B800) : const Color(0xFFDBDAD7),
          ),
        ),
        child: Text(
          topic.name,
          style: GoogleFonts.figtree(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: on ? _gold : const Color(0xFF57534E),
          ),
        ),
      ),
    );
  }

  Widget _tagChip(String tag) {
    final on = _tags.contains(tag);
    return GestureDetector(
      onTap: () => setState(() {
        if (on) {
          _tags.remove(tag);
        } else {
          _tags.add(tag);
        }
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? const Color(0x1AE6B800) : const Color(0xFFF5F3F0),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: on ? const Color(0x4DE6B800) : const Color(0xFFDBDAD7),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '#$tag',
              style: GoogleFonts.figtree(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: on ? _gold : const Color(0xFF57534E),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              on ? Icons.check : Icons.add,
              size: 12,
              color: on ? _gold : const Color(0xFF57534E),
            ),
          ],
        ),
      ),
    );
  }

  Widget _captionTool(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Icon(icon, size: 18, color: const Color(0xFF78716C)),
      ),
    );
  }

  void _insertCaption(String value) {
    final text = _caption.text;
    final next = '$text$value';
    if (next.length > 150) return;
    _caption.text = next;
    _caption.selection = TextSelection.collapsed(offset: _caption.text.length);
    setState(() {});
  }

  Future<void> _promptTag() async {
    final added = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add a tag'),
          content: TextField(
            controller: _tag,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Tag'),
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(_tag.text),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    if (!mounted || added == null) return;
    _addTag();
  }

  Widget _fieldLabel(String text, {bool required = false, bool pad = true}) {
    return Padding(
      padding: EdgeInsets.only(bottom: pad ? 6 : 0),
      child: Text.rich(
        TextSpan(
          text: text,
          style: GoogleFonts.manrope(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _studioField({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.manrope(
        fontSize: 14,
        color: const Color(0xFF9CA3AF),
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _gold),
      ),
    );
  }

  Widget _goldPill(String label, {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: _gold,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFDE047)),
        ),
        child: Text(
          label,
          style: GoogleFonts.figtree(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _draftButton({bool compact = false}) {
    final button = OutlinedButton(
      onPressed: _saving ? null : () => _save(publish: false),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1C1917),
        side: const BorderSide(color: Color(0xFFDBDAD7)),
        shape: const StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: compact ? 17 : 8),
        minimumSize: Size(compact ? 0 : 64, compact ? 44 : 52),
        tapTargetSize: compact
            ? MaterialTapTargetSize.shrinkWrap
            : MaterialTapTargetSize.padded,
      ),
      child: Text(
        'SAVE DRAFT',
        style: GoogleFonts.figtree(
          fontSize: compact ? 12 : 13,
          fontWeight: compact ? FontWeight.w600 : FontWeight.w700,
          letterSpacing: compact ? 0.6 : 0.3,
          color: const Color(0xFF1C1917),
        ),
      ),
    );
    if (compact) return button;
    return SizedBox(height: 52, width: double.infinity, child: button);
  }

  Widget _nextButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40E6B323),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: FilledButton(
        onPressed: () => setState(() => _step = _Step.details),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFF5C518),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: Text(
          'NEXT →',
          style: GoogleFonts.figtree(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _footer() {
    if (_step == _Step.preview) {
      return Container(
        decoration: const BoxDecoration(
          color: _cream,
          border: Border(top: BorderSide(color: Color(0xFFE7E5E4))),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Row(
          children: [
            Expanded(flex: 2, child: _draftButton()),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: _nextButton()),
          ],
        ),
      );
    }
    if (_step == _Step.cover) {
      return _wideGold('DONE', _finishCover);
    }
    if (_step == _Step.quiz) {
      return _wideGold(
        'SAVE QUIZ',
        () => setState(() => _step = _Step.details),
      );
    }
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF2FBF9F6),
        border: Border(top: BorderSide(color: Color(0xFFE7E4DF))),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          _draftButton(compact: true),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x4DA84C32),
                    blurRadius: 10,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: FilledButton(
                onPressed: _saving ? null : () => _save(publish: true),
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'PUBLISH SHORT',
                            style: GoogleFonts.figtree(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.arrow_forward,
                            size: 14,
                            color: Colors.white,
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

  Widget _wideGold(String label, VoidCallback onTap) {
    return Container(
      color: _cream,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
          ),
          child: Text(
            label,
            style: GoogleFonts.figtree(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: _ink),
        ),
      ),
    );
  }

  Widget _glassPill({
    String text = '',
    List<TextSpan>? spans,
    Widget? leading,
    Widget? trailing,
    bool emphasize = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 6)],
          Flexible(
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.figtree(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: emphasize ? const Color(0xFFFFD54F) : Colors.white,
                ),
                text: spans == null ? text : null,
                children: spans,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing],
        ],
      ),
    );
  }

  String _qualityLabel(Size? size) {
    if (size == null || size.width <= 0) return 'Video';
    if (size.width >= 3840 || size.height >= 2160) return '4K';
    return '${size.height.round()}p';
  }

  Duration _point(Duration length, double fraction) {
    return Duration(milliseconds: (length.inMilliseconds * fraction).round());
  }

  String _clock(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _sizeLabel(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
}

/// Fills its box and crops the extra, laid out at the card's size.
///
/// The file's pixel size must not become the layout size: a [FittedBox]
/// scales that after the fact and does not clip, so the picture paints
/// outside the card. This is the same cover the feed uses.
class _CoverVideo extends StatelessWidget {
  const _CoverVideo({required this.player});

  final VideoPlayerController player;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = player.value.size;
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight;
        if (size.isEmpty ||
            !maxWidth.isFinite ||
            !maxHeight.isFinite ||
            maxWidth <= 0 ||
            maxHeight <= 0) {
          return const SizedBox.shrink();
        }
        final widthScale = maxWidth / size.width;
        final heightScale = maxHeight / size.height;
        final scale = widthScale > heightScale ? widthScale : heightScale;
        final width = size.width * scale;
        final height = size.height * scale;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            minWidth: width,
            maxWidth: width,
            minHeight: height,
            maxHeight: height,
            child: SizedBox(
              width: width,
              height: height,
              child: VideoPlayer(player),
            ),
          ),
        );
      },
    );
  }
}

class _VideoAccessDialog extends StatelessWidget {
  const _VideoAccessDialog();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 14),
          decoration: BoxDecoration(
            color: AppPalette.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A111827),
                blurRadius: 32,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppPalette.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.video_library_outlined,
                  size: 32,
                  color: AppPalette.accent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Allow access to your videos?',
                textAlign: TextAlign.center,
                style: GoogleFonts.manrope(
                  color: AppPalette.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Skill Sikka needs your gallery so you can choose a Short to upload.',
                textAlign: TextAlign.center,
                style: GoogleFonts.manrope(
                  color: AppPalette.inkSoft,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.accent,
                    foregroundColor: AppPalette.ink,
                    elevation: 4,
                    shadowColor: const Color(0x40E6B800),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Allow',
                    style: GoogleFonts.manrope(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(shape: const StadiumBorder()),
                  child: Text(
                    'Deny',
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.inkSoft,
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
}

class _GoldDot extends StatelessWidget {
  const _GoldDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: Color(0xFFFFD54F),
        shape: BoxShape.circle,
      ),
    );
  }
}

const _trimHandle = 22.0;

/// The black line travels only between the yellow caps. [start] lands on the
/// inner edge of the left cap and [end] lands on the inner edge of the right
/// cap, so the mark never runs past the trim.
double _playheadX(double fraction, double width, double start, double end) {
  final left = start * width + _trimHandle;
  final rightEdge = end * width - _trimHandle;
  final right = rightEdge < left ? left : rightEdge;
  final range = end - start;
  if (range <= 0.001 || right <= left) return left;
  final t = ((fraction - start) / range).clamp(0.0, 1.0);
  return left + t * (right - left);
}

double _fractionAt(double x, double width, double start, double end) {
  final left = start * width + _trimHandle;
  final rightEdge = end * width - _trimHandle;
  final right = rightEdge < left ? left : rightEdge;
  final range = end - start;
  if (range <= 0.001 || right <= left) return start.clamp(0.0, 1.0);
  final t = ((x - left) / (right - left)).clamp(0.0, 1.0);
  return start + t * range;
}

enum _TrimDrag { start, end, playhead }

class _TrimBar extends StatefulWidget {
  const _TrimBar({
    required this.start,
    required this.end,
    this.playhead,
    this.onChanged,
    this.onSeek,
    this.onSeekEnd,
  });

  final double start;
  final double end;
  final double? playhead;
  final void Function(double start, double end)? onChanged;
  final ValueChanged<double>? onSeek;
  final VoidCallback? onSeekEnd;

  @override
  State<_TrimBar> createState() => _TrimBarState();
}

class _TrimBarState extends State<_TrimBar> {
  _TrimDrag? _drag;

  void _begin(double dx, double width) {
    final playhead = widget.playhead;
    final playX = playhead == null
        ? null
        : _playheadX(playhead, width, widget.start, widget.end);
    final startX = widget.start * width + _trimHandle / 2;
    final endX = widget.end * width - _trimHandle / 2;
    var best = double.infinity;
    _TrimDrag? pick;
    void consider(_TrimDrag kind, double x) {
      final distance = (dx - x).abs();
      if (distance < best) {
        best = distance;
        pick = kind;
      }
    }

    if (widget.onChanged != null) {
      consider(_TrimDrag.start, startX);
      consider(_TrimDrag.end, endX);
    }
    if (playX != null && widget.onSeek != null) {
      consider(_TrimDrag.playhead, playX);
    }
    if (pick == _TrimDrag.playhead && best > 36) {
      pick = (dx - startX).abs() <= (dx - endX).abs()
          ? _TrimDrag.start
          : _TrimDrag.end;
    }
    _drag = pick;
  }

  void _move(double dx, double width) {
    switch (_drag) {
      case _TrimDrag.playhead:
        widget.onSeek?.call(_fractionAt(dx, width, widget.start, widget.end));
      case _TrimDrag.start:
        final next = (dx / width).clamp(0.0, widget.end - 0.05);
        widget.onChanged?.call(next, widget.end);
      case _TrimDrag.end:
        final next = (dx / width).clamp(widget.start + 0.05, 1.0);
        widget.onChanged?.call(widget.start, next);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final enabled = widget.onChanged != null || widget.onSeek != null;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: enabled
                ? (details) => _begin(details.localPosition.dx, width)
                : null,
            onHorizontalDragUpdate: enabled
                ? (details) => _move(details.localPosition.dx, width)
                : null,
            onHorizontalDragEnd: enabled
                ? (_) {
                    if (_drag == _TrimDrag.playhead) widget.onSeekEnd?.call();
                    _drag = null;
                  }
                : null,
            onHorizontalDragCancel: () => _drag = null,
            child: CustomPaint(
              size: Size(width, 56),
              painter: _TrimTrackPainter(
                start: widget.start,
                end: widget.end,
                playhead: widget.playhead,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TrimTrackPainter extends CustomPainter {
  const _TrimTrackPainter({
    required this.start,
    required this.end,
    this.playhead,
  });

  final double start;
  final double end;
  final double? playhead;

  @override
  void paint(Canvas canvas, Size size) {
    const handle = _trimHandle;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 8, size.width, 40),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      track.shift(const Offset(0, 2)),
      Paint()..color = const Color(0x14000000),
    );
    canvas.drawRRect(track, Paint()..color = const Color(0xFFFFFDF8));

    final left = start * size.width + handle;
    final right = end * size.width - handle;
    if (right > left) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, 8, right, 48),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0xFFFFF3C4),
      );
    }

    final ticks = Paint()
      ..color = const Color(0xFFD6D3D1)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    const count = 72;
    final gap = size.width / count;
    final mid = size.height / 2;
    canvas.save();
    canvas.clipRRect(track);
    for (var i = 0; i < count; i++) {
      final wave = ((i * 13) % 9) / 8;
      final height = 8 + wave * 16;
      final x = gap * i + gap / 2;
      canvas.drawLine(
        Offset(x, mid - height / 2),
        Offset(x, mid + height / 2),
        ticks,
      );
    }
    canvas.restore();

    _handle(canvas, size, start * size.width, leading: true);
    _handle(canvas, size, end * size.width, leading: false);

    final head = playhead;
    if (head == null) return;
    final x = _playheadX(head, size.width, start, end);
    // Flush with the bar: top of the pill to the bottom of the pill.
    // The rounded clip keeps the caps from painting past the ends.
    const top = 8.0;
    const bottom = 48.0;
    canvas.save();
    canvas.clipRRect(track);
    final mark = Paint()..color = const Color(0xFF1C1917);
    const capH = 4.0;
    const capW = 12.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - capW / 2, top, capW, capH),
        const Radius.circular(2),
      ),
      mark,
    );
    canvas.drawRect(
      Rect.fromLTRB(x - 1.1, top + capH, x + 1.1, bottom - capH),
      mark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - capW / 2, bottom - capH, capW, capH),
        const Radius.circular(2),
      ),
      mark,
    );
    canvas.restore();
  }

  void _handle(Canvas canvas, Size size, double edge, {required bool leading}) {
    const width = 22.0;
    final left = (leading ? edge : edge - width)
        .clamp(0, size.width - width)
        .toDouble();
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, 8, width, 40),
      const Radius.circular(12),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFF5C518));
    final grip = Paint()
      ..color = const Color(0xFFFFFDF8)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final x = rect.center.dx;
    canvas.drawLine(Offset(x, 20), Offset(x, 36), grip);
  }

  @override
  bool shouldRepaint(covariant _TrimTrackPainter oldDelegate) {
    return oldDelegate.start != start ||
        oldDelegate.end != end ||
        oldDelegate.playhead != playhead;
  }
}

class _ShortQuestion {
  _ShortQuestion() : options = List.generate(4, (_) => TextEditingController());

  final question = TextEditingController();
  final List<TextEditingController> options;
  int correct = 0;
  final hint = TextEditingController();
  final explanation = TextEditingController();
  bool timerOn = true;
  final minutes = TextEditingController(text: '05');
  final seconds = TextEditingController(text: '00');

  void dispose() {
    question.dispose();
    for (final option in options) {
      option.dispose();
    }
    hint.dispose();
    explanation.dispose();
    minutes.dispose();
    seconds.dispose();
  }
}
