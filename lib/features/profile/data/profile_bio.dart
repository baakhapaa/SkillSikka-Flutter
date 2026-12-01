/// The biography shown under About Me, and under Biography on an instructor
/// profile, when nobody has written one yet.
///
/// One sentence, used by both screens, so they cannot drift apart. A saved
/// `bio` replaces it.
const profileBiography =
    'Prof. Karki is an expert illustrator and digital arts certified '
    'educator with over 12 years of teaching design theory, UI '
    'concepts, and logical visual structures to over 900k pupils '
    'world-wide.';

/// [bio] when it has been written, otherwise [profileBiography].
String biographyText(String? bio) {
  final written = (bio ?? '').trim();
  return written.isEmpty ? profileBiography : written;
}
