import 'package:arunika_app/features/momen/bloc/quick_save_prompt_cubit.dart';
import 'package:arunika_app/features/momen/data/momen_db.dart';
import 'package:arunika_app/features/momen/data/momen_event_queue.dart';
import 'package:arunika_app/features/momen/data/momen_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late MomenRepository repo;
  var enabled = true;
  var ready = true;

  QuickSavePromptCubit cubit() => QuickSavePromptCubit(
    repo: repo,
    enabled: () => enabled,
    ready: () => ready,
    events: MomenEventQueue(),
  );

  QuickSaveEvent e(String id) =>
      QuickSaveEvent.measurementSaved(id, DateTime(2026, 3, 1), '7 kg');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = MomenRepository(MomenDb.memory(databaseFactoryFfi));
    enabled = true;
    ready = true;
  });

  test('offers once per session', () async {
    final c = cubit();
    expect(await c.offer(e('a')), isTrue);
    expect(await c.offer(e('b')), isFalse);
  });

  test('never repeats the same event, even in a new session', () async {
    expect(await cubit().offer(e('a')), isTrue);
    expect(await cubit().offer(e('a')), isFalse);
    expect(await cubit().offer(e('b')), isTrue);
  });

  test('nothing while Momen is off or not set up', () async {
    enabled = false;
    expect(await cubit().offer(e('a')), isFalse);
    enabled = true;
    ready = false;
    expect(await cubit().offer(e('a')), isFalse);
  });
}
