import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillsikka/core/config/app_environment.dart';
import 'package:skillsikka/features/home/data/advertisement_api.dart';
import 'package:skillsikka/features/home/presentation/home_page.dart';

import 'support/events_test_scope.dart';
import 'support/home_page_font_harness.dart';

void main() {
  installHomePageFontHarness();

  test(
    'a relative banner image uses the API host and a blank row is dropped',
    () {
      final absolute = Advertisement.tryParse({
        'id': 1,
        'title': 'Sale',
        'banner_image': 'https://cdn.example/a.png',
        'cta_url': 'https://example.com/sale',
      });
      expect(absolute, isNotNull);
      expect(absolute!.imageUrl, 'https://cdn.example/a.png');
      expect(absolute.link, Uri.parse('https://example.com/sale'));

      final origin = AppConfig.fromDefines().apiBaseUrl.replaceFirst(
        RegExp(r'/api/v1/?$'),
        '',
      );
      final relative = Advertisement.tryParse({
        'id': 2,
        'banner_image': 'advertisements/a.png',
      });
      expect(relative!.imageUrl, '$origin/media/advertisements/a.png');

      expect(Advertisement.tryParse({'id': 3, 'banner_image': ''}), isNull);
      expect(
        Advertisement.tryParse({
          'id': 4,
          'banner_image': 'https://cdn.example/a.png',
          'cta_url': 'javascript:alert(1)',
        })!.link,
        isNull,
      );
    },
  );

  testWidgets('the home carousel keeps five banners and opens the first link', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 5000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final launched = <Uri>[];
    final banners = [
      for (var id = 1; id <= 6; id++)
        Advertisement(
          id: id,
          title: 'Banner $id',
          imageUrl: id == 6
              ? 'assets/figma/homescreen/missing-banner.png'
              : 'assets/figma/homescreen/ads1.png',
          ctaUrl: id == 1 ? 'https://example.com/one' : '',
        ),
    ];

    await tester.pumpWidget(
      eventsTestScope(
        advertisements: banners,
        launcher: (uri) async {
          launched.add(uri);
          return true;
        },
        child: const MaterialApp(home: HomePage()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('home-ad-carousel')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home-ad-dots')),
        matching: find.byType(AnimatedContainer),
      ),
      findsNWidgets(5),
    );
    expect(
      find.image(
        const AssetImage('assets/figma/homescreen/missing-banner.png'),
      ),
      findsNothing,
    );
    expect(find.bySemanticsLabel('Banner 6'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Banner 1'));
    await tester.pump();
    expect(launched, [Uri.parse('https://example.com/one')]);

    // The advance timer is armed for five slides. Drop the page so it does
    // not outlive the test.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
