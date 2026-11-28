import 'dart:convert';

import 'package:arunika_app/core/auth/auth_notifier.dart';
import 'package:arunika_app/core/feature_flags/feature_flags_notifier.dart';
import 'package:arunika_app/data/api/feature_flag_api.dart';
import 'package:arunika_app/di/locator.dart';
import 'package:arunika_app/presentation/screens/belajar/belajar_hub_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_belajar_menu.dart';

class _FlagApi extends Mock implements FeatureFlagApi {}

class _Auth extends AuthNotifier {
  @override
  bool get isLoggedIn => true;
}

/// An image that never decodes, like a broken URL.
class _BrokenImage extends ImageProvider<_BrokenImage> {
  @override
  Future<_BrokenImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _BrokenImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(Future.error(Exception('404')));
}

/// An image that never finishes loading.
class _PendingImage extends ImageProvider<_PendingImage> {
  @override
  Future<_PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    Future<ImageInfo>.delayed(const Duration(days: 1)),
  );
}

Map<String, dynamic> row(
  String key, {
  String name = '',
  String description = '',
  String image = '',
}) => {
  'id': 'id-$key',
  'key': key,
  'name': name,
  'description': description,
  'image_url': image,
};

void main() {
  late _FlagApi flagApi;
  late FakeCategoryApi menuApi;
  final defaultImageProvider = BelajarHubScreen.imageProvider;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> setUpHub({
    Map<String, dynamic> flags = const {},
    List<Map<String, dynamic>>? menu = const [],
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    await locator.reset();
    flagApi = _FlagApi();
    when(() => flagApi.fetchFlags()).thenAnswer((_) async => flags);
    final notifier = FeatureFlagsNotifier(flagApi);
    await notifier.refresh();
    locator.registerSingleton<FeatureFlagsNotifier>(notifier);
    locator.registerSingleton<AuthNotifier>(_Auth());
    menuApi = FakeCategoryApi(menu);
    registerBelajarMenu(menuApi);
  }

  tearDown(() async {
    BelajarHubScreen.imageProvider = defaultImageProvider;
    await locator.reset();
  });

  Future<void> pumpHub(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: BelajarHubScreen(onOpen: (_) {})),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('offline with no cache: built-in cards as before', (
    tester,
  ) async {
    await setUpHub(menu: null);
    await pumpHub(tester);

    expect(find.text('Kartu AR'), findsOneWidget);
    expect(find.text('Dongeng'), findsOneWidget);
    expect(find.byIcon(Iconsax.box_1), findsOneWidget);
    expect(find.byIcon(Iconsax.book_1), findsOneWidget);
    expect(find.text('Lihat hewan jadi nyata lewat kamera'), findsOneWidget);
    // Angka and Huruf stay off until their flags are on, as before.
    expect(find.byKey(const ValueKey('belajar-angka-card')), findsNothing);
    expect(find.byKey(const ValueKey('belajar-huruf-card')), findsNothing);
  });

  testWidgets(
    'name, subtitle and image from the menu replace the built-in ones',
    (tester) async {
      BelajarHubScreen.imageProvider = (_) => _PendingImage();
      await setUpHub(
        menu: [
          row(
            'kartu_ar',
            name: 'Kartu Ajaib',
            description: 'Scan kartunya, yuk',
            image: 'https://m.test/a.png',
          ),
        ],
      );
      await pumpHub(tester);

      expect(find.text('Kartu Ajaib'), findsOneWidget);
      expect(find.text('Kartu AR'), findsNothing);
      expect(find.text('Scan kartunya, yuk'), findsOneWidget);
      expect(find.text('Lihat hewan jadi nyata lewat kamera'), findsNothing);
      expect(find.byKey(const ValueKey('belajar-card-image')), findsOneWidget);
      // Still loading: the built-in icon holds the tile.
      expect(find.byIcon(Iconsax.box_1), findsOneWidget);
      // A card with no row keeps its built-in title and subtitle.
      expect(find.text('Dongeng'), findsOneWidget);
      expect(find.text('Cerita seru penuh pesan baik'), findsOneWidget);
    },
  );

  testWidgets('a broken image falls back to the built-in icon', (tester) async {
    BelajarHubScreen.imageProvider = (_) => _BrokenImage();
    await setUpHub(
      menu: [row('dongeng', name: 'Dongeng', image: 'https://m.test/x.png')],
    );
    await pumpHub(tester);
    await tester.pump();

    expect(find.byIcon(Iconsax.book_1), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each card follows its feature flag', (tester) async {
    await setUpHub(
      flags: {
        'belajar_kartu_ar': true,
        'belajar_dongeng': false,
        'belajar_angka': true,
        'belajar_huruf': false,
      },
      menu: [
        row('dongeng', name: 'Dongeng'),
        row('huruf', name: 'Huruf'),
      ],
    );
    await pumpHub(tester);

    expect(find.byKey(const ValueKey('belajar-kartu_ar-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('belajar-dongeng-card')), findsNothing);
    expect(find.byKey(const ValueKey('belajar-angka-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('belajar-huruf-card')), findsNothing);
  });

  testWidgets('offline: the cached menu is used', (tester) async {
    await setUpHub(
      menu: null,
      prefs: {
        'belajar_menu': jsonEncode([row('kartu_ar', name: 'Kartu Tersimpan')]),
      },
    );
    await pumpHub(tester);

    expect(find.text('Kartu Tersimpan'), findsOneWidget);
  });

  testWidgets('a successful fetch is cached for next time', (tester) async {
    await setUpHub(menu: [row('huruf', name: 'Huruf Seru')]);
    await pumpHub(tester);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('belajar_menu'), contains('Huruf Seru'));
  });
}
