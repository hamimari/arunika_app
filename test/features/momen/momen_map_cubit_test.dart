import 'package:arunika_app/features/momen/bloc/moment_map_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_api.dart';
import 'package:arunika_app/features/momen/data/momen_child.dart';
import 'package:arunika_app/features/momen/data/momen_content.dart';
import 'package:arunika_app/features/momen/data/momen_db.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:arunika_app/features/momen/data/momen_view_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late MomenRepository repo;
  late MomenContentRepository content;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = MomenRepository(MomenDb.memory(databaseFactoryFfi));
    content = MomenContentRepository(MomenApi(deviceId: () async => 'd'));
  });

  MomentMapCubit cubit(Future<List<String>> Function(String) hidden) => MomentMapCubit(
    repo: repo,
    content: content,
    hiddenEvents: hidden,
    child: () async => MomenChild('c1', 'Nara', DateTime(2025, 1, 15)),
    now: () => DateTime(2026, 6, 20),
  );

  test('opens on the current year and can switch back, never forward', () async {
    final c = cubit((_) async => const []);
    await c.load();
    expect((c.state.map!.year, c.state.map!.maxYear), (2, 2));
    expect(c.state.theme!.year, 2);
    await c.selectYear(1);
    expect(c.state.map!.year, 1);
    await c.selectYear(3);
    expect(c.state.map!.year, 2);
  });

  test('hidden events are remembered for when the phone is offline', () async {
    await cubit((_) async => ['tedhak_siten']).load();
    final offline = cubit((_) async => throw Exception('offline'));
    await offline.load();
    await offline.selectYear(1);
    expect(offline.state.map!.stops[7].flags, isEmpty);
  });

  test('the map is the first view, then the last one chosen', () async {
    expect(await MomenViewPrefs.load(), MomenView.map);
    await MomenViewPrefs.save(MomenView.timeline);
    expect(await MomenViewPrefs.load(), MomenView.timeline);
  });
}
