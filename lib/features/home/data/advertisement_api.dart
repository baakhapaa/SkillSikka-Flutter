import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_environment.dart';
import '../../../core/network/api_client.dart';

/// How many banners the home carousel shows.
///
/// The same cap as the home feed: `HomeFeedAPIView.ADVERTISEMENT_LIMIT` keeps
/// the first five visible rows, in `display_order`.
const homeAdvertisementLimit = 5;

/// One live banner from `GET /advertisements/`.
class Advertisement {
  const Advertisement({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.ctaUrl,
  });

  final int id;
  final String title;

  /// Absolute URL, or an app asset path in tests.
  final String imageUrl;
  final String ctaUrl;

  /// An http(s) address the banner can open. Anything else is not tappable.
  Uri? get link {
    final uri = Uri.tryParse(ctaUrl.trim());
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (!uri.hasAuthority) return null;
    return uri;
  }

  /// Null when the row has no id or no picture, so a bad row cannot become a
  /// blank slide.
  static Advertisement? tryParse(Map<String, dynamic> row) {
    final id = _asInt(row['id']);
    final image = resolveAdvertisementImage(_asString(row['banner_image']));
    if (id == null || id <= 0 || image.isEmpty) return null;
    return Advertisement(
      id: id,
      title: _asString(row['title']) ?? '',
      imageUrl: image,
      ctaUrl: _asString(row['cta_url']) ?? '',
    );
  }
}

/// A stored banner is often `advertisements/...` or `/media/...`, not a full
/// URL. Point a relative path at the API host and leave an absolute URL alone.
String resolveAdvertisementImage(String? source) {
  final value = (source ?? '').trim();
  if (value.isEmpty ||
      value.startsWith('http://') ||
      value.startsWith('https://') ||
      value.startsWith('assets/')) {
    return value;
  }
  final base = AppConfig.fromDefines().apiBaseUrl;
  final origin = base.replaceFirst(RegExp(r'/api/v1/?$'), '');
  final path = value.startsWith('/') ? value : '/media/$value';
  return '$origin$path';
}

typedef AdvertisementLauncher = Future<bool> Function(Uri url);

class AdvertisementApi {
  const AdvertisementApi(this._client);

  final ApiClient _client;

  /// `GET /advertisements/` — a bare list, already filtered to banners that
  /// are on and inside their schedule, ordered by `display_order` then id.
  Future<List<Advertisement>> list() async {
    final body = await _client.get<dynamic>('/advertisements/');
    if (body is! List) return const [];
    return [
      for (final row in body)
        if (row is Map) ?Advertisement.tryParse(_stringKeyMap(row)),
    ];
  }
}

final advertisementApiProvider = Provider<AdvertisementApi>(
  (ref) => AdvertisementApi(ref.watch(apiClientProvider)),
);

/// Opens a banner link in the phone's browser. A test replaces this so a tap
/// does not go through the platform channel.
final advertisementLauncherProvider = Provider<AdvertisementLauncher>(
  (ref) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

final homeAdvertisementsProvider = FutureProvider<List<Advertisement>>((
  ref,
) async {
  final banners = await ref.watch(advertisementApiProvider).list();
  if (banners.length <= homeAdvertisementLimit) return banners;
  return banners.sublist(0, homeAdvertisementLimit);
});

Map<String, dynamic> _stringKeyMap(Map row) {
  return {
    for (final entry in row.entries) entry.key.toString(): entry.value,
  };
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String? _asString(Object? value) {
  if (value is String) return value;
  if (value == null) return null;
  return value.toString();
}
