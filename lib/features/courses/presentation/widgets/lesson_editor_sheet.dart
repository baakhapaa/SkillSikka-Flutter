import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/api_error.dart';
// Only the row style: this file's `CourseLesson` is the builder's draft type,
// and `course_detail_view.dart` exports a different class of the same name.
import '../../../../core/widgets/course_detail_view.dart'
    show CourseResourceType;
import '../../../../core/widgets/labeled_text_field.dart';
import '../../../../core/widgets/upload_card.dart';
import '../../../../core/widgets/pressable_chip.dart';
import '../../data/course_draft.dart';
import 'builder_tokens.dart';

/// What `kind=resource` accepts on the server
/// (`CourseAssetUploadAPIView.RESOURCE_TYPES`). Kept in step with it rather
/// than wider: a file the picker offers and the server refuses is a worse
/// error than one the picker never showed.
///
/// Top-level rather than private to the sheet because the builder's
/// course-wide attach block offers the same types — two lists would drift, and
/// the second one to be forgotten is the one the server refuses.
const kResourceExtensions = <String>[
  'pdf',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'zip',
  'csv',
  'png',
  'jpg',
  'jpeg',
  'svg',
];

/// The server's `file_format` vocabulary, from a file name.
///
/// Shared with the builder's course-wide attach block so both write the same
/// string into `CourseResource.file_format` — the player groups by it, and a
/// `jpeg` here against a `jpg` there would show two icons for one format.
String resourceFormatOf(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) return 'other';
  final extension = fileName.substring(dot + 1).toLowerCase();
  return extension == 'jpeg' ? 'jpg' : extension;
}

/// Opens the OS picker for resource files and answers their bytes.
///
/// The builder's course-wide section picks files without a lesson sheet around
/// it, so the pick cannot live inside the sheet's state. Sizes are dropped
/// here — that section does not record them — while the sheet keeps its own
/// pick because a lesson's attachments do.
Future<List<PickedFile>?> pickResourceFiles() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: kResourceExtensions,
    withData: true,
    allowMultiple: true,
  );
  if (result == null || result.files.isEmpty) return null;
  return [
    for (final file in result.files)
      if (file.bytes != null)
        PickedFile(bytes: file.bytes!, fileName: file.name),
  ];
}

/// What the sheet hands back.
///
/// Delete is a result rather than a callback because the sheet is dismissed
/// before the delete happens — and because a delete that ran while the sheet was
/// still open would have to repaint a form for a lesson that no longer exists.
sealed class LessonSheetResult {
  const LessonSheetResult();
}

/// One file the instructor attached while editing the lesson.
///
/// **Already uploaded by the time the sheet closes.** The bytes go out on pick,
/// not on save, so a failed upload is reported against the file the user chose
/// rather than as a dead sheet. What the builder still has to do is create the
/// resource row, because a row needs the lesson id and the lesson does not exist
/// until `POST /lessons/` answers.
class PendingResource {
  const PendingResource({
    required this.title,
    required this.url,
    required this.format,
    this.sizeBytes,
  });

  final String title;
  final String url;

  /// The server's `file_format` vocabulary: `pdf`, `docx`, `xlsx`, `zip`, …
  final String format;

  final int? sizeBytes;
}

/// A video chosen in the sheet and not yet sent.
///
/// The curriculum shows the lesson immediately and uploads this afterwards, so
/// the progress row can sit under the lesson name instead of blocking the sheet.
class PendingLessonVideo {
  const PendingLessonVideo({
    required this.fileName,
    required this.sizeBytes,
    this.path,
    this.bytes,
  });

  /// Filesystem path. The upload streams this, so a large video is not copied
  /// into memory. Null only when the picker could not give a path.
  final String? path;

  /// In-memory fallback for tests and web, where there is no readable path.
  final Uint8List? bytes;
  final String fileName;
  final int sizeBytes;
}

class LessonSaved extends LessonSheetResult {
  const LessonSaved(
    this.lesson, {
    this.resources = const <PendingResource>[],
    this.video,
  });

  final CourseLesson lesson;

  /// Files to attach to the lesson once it has an id. Empty on most lessons.
  final List<PendingResource> resources;

  /// Set when the instructor picked a file. Null for a link or an unchanged video.
  final PendingLessonVideo? video;
}

class LessonDeleted extends LessonSheetResult {
  const LessonDeleted();
}

/// Add / edit one lesson.
class LessonEditorSheet extends StatefulWidget {
  const LessonEditorSheet({super.key, this.initial, this.onUploadResources});

  final CourseLesson? initial;

  /// Uploads one **batch** of resource files — the same route with
  /// `kind=resource`, which is why it is a second callback rather than a second
  /// API client. Null hides the attach block, which is what a caller with no
  /// course id gets.
  ///
  /// Takes the whole pick and answers one URL per file, null where the server
  /// refused that file — a single request for a pick of five, which is what
  /// stopped a resource-heavy course costing one round-trip per worksheet.
  final Future<List<String?>> Function(List<PickedFile> files)?
  onUploadResources;

  /// Opens the sheet and returns what the user did, or null for a dismissal.
  static Future<LessonSheetResult?> show(
    BuildContext context, {
    CourseLesson? initial,
    Future<List<String?>> Function(List<PickedFile> files)? onUploadResources,
  }) {
    return showModalBottomSheet<LessonSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => LessonEditorSheet(
        initial: initial,
        onUploadResources: onUploadResources,
      ),
    );
  }

  /// Accepts `9:30`, `09:30`, `1:02:03`, or a bare number of minutes.
  ///
  /// Returns null for anything else, which the caller treats as "not a
  /// duration" rather than silently saving zero. Public so the parser can be
  /// tested without pumping a sheet.
  static Duration? parseDuration(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final parts = text.split(':');
    if (parts.length > 3) return null;
    var seconds = 0;
    for (final part in parts) {
      final value = int.tryParse(part.trim());
      if (value == null || value < 0) return null;
      seconds = seconds * 60 + value;
    }
    if (parts.length == 1) seconds *= 60;
    if (seconds <= 0) return null;
    return Duration(seconds: seconds);
  }

  @override
  State<LessonEditorSheet> createState() => _LessonEditorSheetState();
}

class _LessonEditorSheetState extends State<LessonEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _duration;
  late final TextEditingController _url;
  late final TextEditingController _body;
  late LessonKind _kind;
  late bool _isPreview;
  String? _error;

  /// Where a non-text lesson's content comes from.
  ///
  /// Upload is the default because that is what an instructor with a finished
  /// recording actually has; a link is the fallback for anything already hosted.
  _ContentSource _source = _ContentSource.upload;
  PlatformFile? _picked;

  /// True while the gallery is copying a large video, and while its length is
  /// being read. The card says so, instead of looking frozen.
  bool _preparing = false;

  /// Files attached to this lesson, already uploaded and waiting for the lesson
  /// row to exist. See [PendingResource].
  final List<PendingResource> _attachments = <PendingResource>[];
  bool _uploadingResource = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _duration = TextEditingController(
      text: initial?.duration == null ? '' : _format(initial!.duration!),
    );
    _url = TextEditingController(text: initial?.contentUrl ?? '');
    _body = TextEditingController(text: initial?.contentText ?? '');
    _kind = initial?.kind ?? LessonKind.video;
    _isPreview = initial?.isPreview ?? false;
    // An existing lesson that already has a URL was created from one — showing
    // it under the upload tab would imply a file the user never chose.
    if ((initial?.contentUrl ?? '').isNotEmpty) {
      _source = _ContentSource.link;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _duration.dispose();
    _url.dispose();
    _body.dispose();
    super.dispose();
  }

  /// `04:12`, and `1:04:12` past an hour. Never an em dash here: this is the
  /// input's own text, and the field must never contain a placeholder.
  String _format(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (value.inHours > 0) return '${value.inHours}:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  Future<void> _save() async {
    if (_preparing) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Give this lesson a title.');
      return;
    }
    final duration = LessonEditorSheet.parseDuration(_duration.text);
    if (duration == null) {
      setState(() => _error = 'Duration must look like 09:30.');
      return;
    }

    String? contentUrl;
    PendingLessonVideo? video;
    if (_kind.usesBody) {
      if (_body.text.trim().isEmpty) {
        setState(() => _error = 'Add the lesson text.');
        return;
      }
    } else if (_source == _ContentSource.link) {
      if (_url.text.trim().isEmpty) {
        setState(() => _error = 'Add a link to the lesson file.');
        return;
      }
      contentUrl = _url.text.trim();
    } else {
      final picked = _picked;
      if (picked == null) {
        if ((widget.initial?.contentUrl ?? '').isEmpty) {
          setState(() => _error = 'Choose a file, or paste a link instead.');
          return;
        }
        contentUrl = widget.initial?.contentUrl;
      } else {
        final path = picked.path;
        final bytes = picked.bytes;
        final hasPath = path != null && path.isNotEmpty && !kIsWeb;
        if (!hasPath && bytes == null) {
          setState(() => _error = 'That file could not be read. Try another.');
          return;
        }
        video = PendingLessonVideo(
          path: hasPath ? path : null,
          bytes: hasPath ? null : bytes,
          fileName: picked.name,
          sizeBytes: picked.size > 0 ? picked.size : (bytes?.length ?? 0),
        );
      }
    }

    final lesson = CourseLesson(
      key:
          widget.initial?.key ??
          'lesson-${DateTime.now().microsecondsSinceEpoch}',
      id: widget.initial?.id,
      title: title,
      kind: _kind,
      duration: duration,
      isPreview: _isPreview,
      contentUrl: _kind.usesBody ? null : contentUrl,
      contentText: _kind.usesBody ? _body.text.trim() : null,
    );
    Navigator.of(context).pop(
      LessonSaved(
        lesson,
        resources: List<PendingResource>.unmodifiable(_attachments),
        video: video,
      ),
    );
  }

  /// The **Attach resources** block.
  ///
  /// Files here belong to *this lesson* — the player's Resources tab shows them
  /// while the lesson is selected. They are not lectures, so they never appear
  /// in the curriculum, which is the distinction that made a `pdf` lesson type a
  /// mistake in the first place.
  Widget _buildAttachments() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Resources',
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: builderInk,
                ),
              ),
            ),
            TextButton(
              onPressed: _uploadingResource ? null : _pickResources,
              child: _uploadingResource
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: builderInk,
                      ),
                    )
                  : Text(
                      _attachments.isEmpty ? 'Attach files' : 'Add more',
                      style: GoogleFonts.manrope(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: builderInk,
                      ),
                    ),
            ),
          ],
        ),
        if (_attachments.isEmpty)
          Text(
            'Optional. Worksheets, templates or starter files shown on this '
            'lesson’s Resources tab.',
            style: GoogleFonts.figtree(fontSize: 11, color: builderMuted),
          )
        else
          for (final attachment in _attachments)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F6F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      CourseResourceType.fromFormat(attachment.format).icon,
                      size: 18,
                      color: CourseResourceType.fromFormat(
                        attachment.format,
                      ).color,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        attachment.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.figtree(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: builderInk,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          setState(() => _attachments.remove(attachment)),
                      icon: const Icon(Icons.close, size: 16),
                      color: builderMuted,
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Remove',
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  /// Turns an upload failure into something the user can act on.
  ///
  /// **A 404 is no longer the expected case.** `POST /courses/{id}/assets/`
  /// shipped on 2026-10-28, so a missing route here now means the course itself
  /// is gone — not that uploads do not exist. The old message told the user to
  /// paste a link, which was true then and would send them the long way round
  /// now.
  String _uploadMessage(ApiException error) {
    if (error.statusCode == 404) {
      return 'That course could not be found. Reload and try again.';
    }
    if (error.statusCode == 413) {
      return 'That file is too large for the server.';
    }
    // 400 is the asset route's "that content type is not accepted" — its own
    // detail names the type, so it is better than anything generic here.
    return error.displayMessage;
  }

  Future<void> _pickFile() async {
    if (_preparing) return;
    setState(() => _preparing = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        // A video is streamed from its path. Loading it with `withData` copies
        // the whole file into RAM, which closes the app around 200 MB.
        withData: kIsWeb || _kind != LessonKind.video,
      );
      if (!mounted) return;
      if (result == null || result.files.isEmpty) {
        setState(() => _preparing = false);
        return;
      }
      final file = result.files.single;
      final path = file.path;
      if (_kind == LessonKind.video &&
          path != null &&
          path.isNotEmpty &&
          !kIsWeb) {
        await _fillDuration(path);
      }
      if (!mounted) return;
      setState(() {
        _picked = file;
        _preparing = false;
        _error = null;
      });
    } on Object {
      if (mounted) setState(() => _preparing = false);
    }
  }

  /// Reads the video length into the duration field. A failure leaves the
  /// field as the instructor typed it; the file itself is still kept.
  Future<void> _fillDuration(String path) async {
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize();
      if (!mounted) return;
      final length = controller.value.duration;
      if (length > Duration.zero) {
        _duration.text = _format(length);
      }
    } on Object {
      // The player could not open this file. The instructor can type a length.
    } finally {
      await controller.dispose();
    }
  }

  List<String> get _allowedExtensions => switch (_kind) {
    LessonKind.video => const ['mp4', 'mov', 'm4v'],
    LessonKind.pdf => const ['pdf'],
    LessonKind.ebook => const ['pdf', 'epub'],
    LessonKind.text => const [],
  };

  /// Uploads every picked resource **in one request**, keeping the ones that
  /// succeeded.
  ///
  /// **One refusal does not discard the rest.** A batch of five files where the
  /// fourth is over the cap should leave four attached and say so, not make the
  /// instructor pick all five again — which is why the callback answers one
  /// entry per file rather than throwing for the whole pick.
  Future<void> _pickResources() async {
    final upload = widget.onUploadResources;
    if (upload == null || _uploadingResource) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: kResourceExtensions,
      withData: true,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    // A picked file whose bytes did not arrive is dropped before the upload, so
    // the positions the server answers line up with this list rather than with
    // the picker's. Sizes travel alongside for the same reason.
    final picked = <PickedFile>[];
    final sizes = <int?>[];
    String? unreadable;
    for (final file in result.files) {
      final bytes = file.bytes;
      if (bytes == null) {
        unreadable = '${file.name} could not be read.';
        continue;
      }
      picked.add(PickedFile(bytes: bytes, fileName: file.name));
      sizes.add(file.size);
    }
    if (picked.isEmpty) {
      setState(() => _error = unreadable);
      return;
    }

    setState(() {
      _uploadingResource = true;
      _error = null;
    });

    List<String?> urls;
    try {
      urls = await upload(picked);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _uploadingResource = false;
        _error = _uploadMessage(error);
      });
      return;
    } on Object {
      if (!mounted) return;
      setState(() {
        _uploadingResource = false;
        _error = 'Those files did not upload.';
      });
      return;
    }

    if (!mounted) return;
    final added = <PendingResource>[];
    final refused = <String>[];
    for (var index = 0; index < picked.length; index++) {
      final url = index < urls.length ? urls[index] : null;
      if (url == null) {
        refused.add(picked[index].fileName);
        continue;
      }
      final file = picked[index];
      added.add(
        PendingResource(
          title: file.fileName,
          url: url,
          format: _formatOf(file.fileName),
          sizeBytes: sizes[index],
        ),
      );
    }

    setState(() {
      _uploadingResource = false;
      _attachments.addAll(added);
      // Named, not counted: "one file was not accepted" makes the instructor
      // re-check all five. The batch answers a null per position, so the sheet
      // knows exactly which ones to blame.
      if (refused.isNotEmpty) {
        final verb = refused.length == 1 ? 'was' : 'were';
        _error = '${refused.join(', ')} $verb not accepted.';
      } else {
        _error = unreadable;
      }
    });
  }

  /// The server's `file_format` vocabulary, from the file name.
  ///
  /// The picker filters to the same list, so this only ever sees known
  /// extensions; `other` is the honest fallback rather than a crash.
  String _formatOf(String fileName) => resourceFormatOf(fileName);

  String get _uploadTitle => switch (_kind) {
    LessonKind.video => 'Lesson video',
    LessonKind.pdf => 'Lesson PDF',
    LessonKind.ebook => 'Lesson ebook',
    LessonKind.text => 'Lesson file',
  };

  String get _uploadFormats => switch (_kind) {
    LessonKind.video => 'MP4 or MOV · up to 2 GB',
    LessonKind.pdf => 'PDF · up to 200 MB',
    LessonKind.ebook => 'PDF or EPUB · up to 200 MB',
    LessonKind.text => '',
  };

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initial?.id != null || widget.initial != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE3E0D8),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            // `Flexible`, not `Expanded`: the sheet should hug its content and
            // only grow to the cap when the keyboard is up or a text lesson
            // needs the room. `Expanded` filled the constraint unconditionally,
            // which left a large empty band between the form and the button.
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEditing ? 'Edit lesson' : 'Add lesson',
                      style: GoogleFonts.manrope(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: builderInk,
                      ),
                    ),
                    const SizedBox(height: 14),
                    LabeledTextField(
                      label: 'Lesson title',
                      hint: 'e.g. Line, shape and negative space',
                      controller: _title,
                      requiredField: true,
                    ),
                    const SizedBox(height: 14),
                    // **No content-type picker: every lesson is a video.**
                    // PDFs and documents are *resources* attached to the course
                    // (the player's Resources tab), not lectures, and there is
                    // no text or ebook lesson type in the product. The picker
                    // used to offer all four, which let an instructor create a
                    // `pdf` lesson that the app then had nowhere to play.
                    //
                    // `_kind` survives for one reason: a lesson that already
                    // exists as `pdf`/`text` on the server keeps its type when
                    // edited, rather than being silently rewritten to video.
                    if (_kind.usesBody) ...[
                      LabeledTextField(
                        label: 'Lesson text',
                        hint: 'The lesson body',
                        controller: _body,
                        requiredField: true,
                        maxLines: 6,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Shown inline in the player.',
                        style: GoogleFonts.figtree(
                          fontSize: 11,
                          color: builderMuted,
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Text(
                            'Content',
                            style: GoogleFonts.manrope(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: builderInk,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '*',
                            style: GoogleFonts.manrope(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: builderDanger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          PressableChip(
                            label: 'Upload a file',
                            selected: _source == _ContentSource.upload,
                            onTap: () =>
                                setState(() => _source = _ContentSource.upload),
                          ),
                          PressableChip(
                            label: 'Paste a link',
                            selected: _source == _ContentSource.link,
                            onTap: () =>
                                setState(() => _source = _ContentSource.link),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_source == _ContentSource.upload)
                        UploadCard(
                          title: _uploadTitle,
                          formats: _uploadFormats,
                          asset: 'assets/figma/signup_file_text.svg',
                          pickedFile: _picked,
                          busy: _preparing,
                          onTap: _preparing ? () {} : _pickFile,
                          onClear: _preparing
                              ? () {}
                              : () => setState(() => _picked = null),
                          // A lesson is a video — see the note where the
                          // content-type picker used to be.
                          actionLabel: 'Upload Video',
                        )
                      else
                        LabeledTextField(
                          label: 'Lesson link',
                          hint: 'https://…',
                          controller: _url,
                          requiredField: true,
                          keyboardType: TextInputType.url,
                        ),
                    ],
                    const SizedBox(height: 14),
                    LabeledTextField(
                      label: 'Duration',
                      hint: '09:30',
                      controller: _duration,
                      requiredField: true,
                      keyboardType: TextInputType.datetime,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Switch(
                          value: _isPreview,
                          activeThumbColor: Colors.white,
                          activeTrackColor: builderYellow,
                          onChanged: (next) =>
                              setState(() => _isPreview = next),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Free preview',
                                style: GoogleFonts.manrope(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: builderInk,
                                ),
                              ),
                              Text(
                                'Anyone can watch this before enrolling',
                                style: GoogleFonts.figtree(
                                  fontSize: 10,
                                  color: builderMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.onUploadResources != null) ...[
                      const SizedBox(height: 16),
                      _buildAttachments(),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _error!,
                        style: GoogleFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: builderDanger,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _preparing ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: builderYellow,
                        foregroundColor: builderInk,
                        elevation: 4,
                        shadowColor: const Color(0x40E6B800),
                        shape: const StadiumBorder(),
                        disabledBackgroundColor: builderYellow,
                        disabledForegroundColor: builderInk,
                      ),
                      child: Text(
                        'Save lesson',
                        style: GoogleFonts.manrope(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (widget.initial != null)
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context).pop(const LessonDeleted()),
                      child: Text(
                        'Delete lesson',
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: builderDanger,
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

/// Upload a file, or point at one that is already hosted.
enum _ContentSource { upload, link }
