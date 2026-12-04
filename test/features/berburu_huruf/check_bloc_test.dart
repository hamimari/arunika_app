import 'dart:io';

import 'package:arunika_app/features/berburu_huruf/bloc/check_bloc.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_models.dart';
import 'package:arunika_app/features/berburu_huruf/data/bh_repository.dart';
import 'package:arunika_app/features/berburu_huruf/recognition/bh_recognizer.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bh.dart';

const hunt = BhHunt(id: 'h1', letter: 'B');

void main() {
  late FakeBhApi api;
  late FakeRecognizer recognizer;

  setUp(() {
    api = FakeBhApi();
    recognizer = FakeRecognizer();
  });

  CheckBloc build({BhPack pack = fakePack}) => CheckBloc(
    repository: BhRepository(api, MemoryBhStorage()),
    recognizer: recognizer,
    pack: pack,
    hunt: hunt,
    childId: 'c1',
    newId: () => 'check-1',
  );

  List<CheckStatus> seen = [];
  void shoot(CheckBloc b) {
    seen = [];
    b.stream.listen((s) => seen.add(s.status));
    b.add(const PhotoTaken('p.jpg'));
  }

  for (final (label, status) in [
    ('ball', CheckStatus.right),
    ('cup', CheckStatus.otherLetter),
    ('knife', CheckStatus.unsafe),
  ]) {
    blocTest<CheckBloc, CheckState>(
      'confident "$label" is decided on the device as ${status.name}',
      setUp: () => recognizer.labels = [BhLabel(label, 0.9)],
      build: build,
      act: shoot,
      verify: (b) {
        expect(seen, [CheckStatus.checkingLocal, status]);
        expect(api.calls, ['check']);
        expect(api.bodies.single['source'], 'device');
      },
    );
  }

  test('the camera file is removed with the hunt', () async {
    final photo = File('${Directory.systemTemp.createTempSync().path}/p.jpg')
      ..writeAsStringSync('x');
    final bloc = build()..add(PhotoTaken(photo.path));
    await bloc.stream.firstWhere((s) => s.status == CheckStatus.picking);
    await bloc.close();
    expect(photo.existsSync(), isFalse);
  });

  blocTest<CheckBloc, CheckState>(
    'unsure device asks the server',
    setUp: () {
      recognizer.labels = const [BhLabel('ball', 0.6)];
      api.serverAnswer = {'word_id': 1, 'confidence': 0.9};
    },
    build: build,
    act: shoot,
    verify: (b) {
      expect(seen, [
        CheckStatus.checkingLocal,
        CheckStatus.checkingServer,
        CheckStatus.right,
      ]);
      expect(b.state.source, 'server');
    },
  );

  blocTest<CheckBloc, CheckState>(
    'offline and unsure goes to the picker, then records the pick',
    setUp: () => api.offline = true,
    build: build,
    act: (b) async {
      shoot(b);
      await b.stream.firstWhere((s) => s.status == CheckStatus.picking);
      b.add(const WordPicked(bola));
    },
    verify: (b) {
      expect(b.state.status, CheckStatus.right);
      expect(b.state.source, 'picker');
      expect(api.calls, isEmpty);
    },
  );

  blocTest<CheckBloc, CheckState>(
    'nothing is uploaded when the photo cannot be made safe',
    setUp: () => recognizer.upload = null,
    build: build,
    act: shoot,
    verify: (b) {
      expect(b.state.status, CheckStatus.picking);
      expect(api.calls, isNot(contains('server')));
    },
  );

  blocTest<CheckBloc, CheckState>(
    '"none of these" fails, and a retry aims again',
    build: build,
    act: (b) async {
      shoot(b);
      await b.stream.firstWhere((s) => s.status == CheckStatus.picking);
      b.add(const WordPicked(null));
      await b.stream.firstWhere((s) => s.status == CheckStatus.failed);
      b.add(const CheckRetried());
    },
    verify: (b) => expect(b.state.status, CheckStatus.aiming),
  );

  blocTest<CheckBloc, CheckState>(
    'with no candidates at all the check fails',
    build: () => build(pack: const BhPack()),
    act: shoot,
    verify: (b) => expect(b.state.status, CheckStatus.failed),
  );
}
