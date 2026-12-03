import 'dart:typed_data';

import 'package:arunika_app/data/repositories/nature_repository.dart';
import 'package:arunika_app/presentation/screens/nature/nature_cubit.dart';
import 'package:arunika_app/services/nature/nature_errors.dart';
import 'package:arunika_app/services/nature/photo_checks.dart';
import 'package:arunika_app/services/nature/photo_pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_nature_api.dart';

PreparedPhoto prepared({double sharpness = 900, double brightness = 140}) =>
    PreparedPhoto(
      jpeg: Uint8List.fromList([1, 2, 3]),
      quality: PhotoQuality(sharpness: sharpness, brightness: brightness),
      width: 1024,
      height: 768,
    );

NatureCubit makeCubit(
  FakeNatureApi api, {
  double faceArea = 0,
  Map<String, double> labels = const {'flower': 0.9},
  Future<double> Function(String, {int? width, int? height})? largestFaceArea,
  Future<Map<String, double>> Function(String)? labelPhoto,
  PreparedPhoto? photo,
}) => NatureCubit(
  repository: NatureRepository(api),
  childId: 'child-1',
  largestFaceArea:
      largestFaceArea ?? (_, {int? width, int? height}) async => faceArea,
  labelPhoto: labelPhoto ?? (_) async => labels,
  prepare: (_) async => photo ?? prepared(),
);

void main() {
  final bytes = Uint8List.fromList([9, 9, 9]);

  group('load', () {
    test('a subscriber who accepted the terms can take a photo', () async {
      final cubit = makeCubit(FakeNatureApi());
      await cubit.load();
      expect(cubit.state.stage, NatureStage.ready);
      expect(cubit.state.remainingToday, 5);
    });

    test('without a subscription the child sees the locked preview', () async {
      final api = FakeNatureApi(
        config: FakeNatureApi.defaultConfig(purchased: false),
      );
      final cubit = makeCubit(api);
      await cubit.load();
      expect(cubit.state.stage, NatureStage.locked);
    });

    test('without consent the terms screen comes first', () async {
      final api = FakeNatureApi(
        config: FakeNatureApi.defaultConfig(consentAccepted: false),
      );
      final cubit = makeCubit(api);
      await cubit.load();
      expect(cubit.state.stage, NatureStage.needsConsent);

      await cubit.acceptTerms();
      expect(api.calls, contains('consent:2026-12-01'));
      expect(cubit.state.stage, NatureStage.ready);
    });

    test('a used-up quota says so instead of opening the camera', () async {
      final api = FakeNatureApi(
        config: FakeNatureApi.defaultConfig(remaining: 0),
      );
      final cubit = makeCubit(api);
      await cubit.load();
      expect(cubit.state.stage, NatureStage.quotaReached);
    });

    test('the kill switch hides the feature', () async {
      final api = FakeNatureApi(
        config: FakeNatureApi.defaultConfig(enabled: false),
      );
      final cubit = makeCubit(api);
      await cubit.load();
      expect(cubit.state.stage, NatureStage.locked);
    });
  });

  group('submitPhoto', () {
    test('a face is refused and nothing is uploaded', () async {
      final api = FakeNatureApi();
      // A fifth of the frame: this is a photo of a person, not a flower with
      // someone in the background.
      final cubit = makeCubit(api, faceArea: 0.2);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.refused);
      expect(cubit.state.refusal, RefusalReason.face);
      expect(api.calls, isNot(contains('upload')));
      expect(api.calls, isNot(contains('identify')));
      expect(api.refusals, ['face']);
      // The quota is not spent on a photo that never left the device.
      expect(cubit.state.remainingToday, 5);
    });

    test('a face detector that fails refuses rather than uploading', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(
        api,
        largestFaceArea: (_, {int? width, int? height}) async =>
            throw Exception('ml kit down'),
      );
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.refusal, RefusalReason.face);
      expect(api.calls, isNot(contains('upload')));
    });

    test('a labeller that fails still sends the photo, unlabelled', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(
        api,
        labelPhoto: (_) async => throw Exception('labels down'),
      );
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.answered);
      expect(api.identifyBodies.single['group_hint'], '');
    });

    test('a small face in the background does not stop the photo', () async {
      final api = FakeNatureApi();
      // Under the 4% the backend's threshold allows.
      final cubit = makeCubit(api, faceArea: 0.01);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.answered);
    });

    test('a blurry photo is refused before the upload', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(api, photo: prepared(sharpness: 5));
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.refusal, RefusalReason.blur);
      expect(api.calls, isNot(contains('upload')));
    });

    test('a good photo is uploaded, identified and counted', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(api, labels: const {'flower': 0.9, 'petal': 0.8});
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.answered);
      expect(
        api.calls,
        containsAllInOrder(['upload', 'upload-data', 'identify']),
      );
      expect(api.identifyBodies.single['group_hint'], 'flower');
      expect(
        api.identifyBodies.single['hint_labels'],
        containsAll(<String>['flower', 'petal']),
      );
      expect(cubit.state.answer!.name, 'Bunga Mawar');
      // The backend's own count is what is shown, not one counted down here.
      expect(cubit.state.remainingToday, 4);
    });

    test('a never-safe hint is sent even when the group looks safe', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(
        api,
        labels: const {'flower': 0.95, 'spider': 0.3},
      );
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(api.identifyBodies.single['hint_labels'], contains('spider'));
    });

    test('a quota refused by the backend shows the quota screen', () async {
      final api = FakeNatureApi()
        ..failures['identify'] = FakeNatureApi.coded(429, 'DAILY_LIMIT');
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.quotaReached);
    });

    test('a lapsed subscription mid-round shows the locked preview', () async {
      final api = FakeNatureApi()
        ..failures['identify'] = FakeNatureApi.coded(402, 'PURCHASE_REQUIRED');
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');

      expect(cubit.state.stage, NatureStage.locked);
      expect(cubit.state.block, NatureBlock.purchaseRequired);
    });
  });

  group('after the answer', () {
    test('picking an option asks the backend for that species', () async {
      final api = FakeNatureApi(
        answer: FakeNatureApi.defaultAnswer(
          options: [
            {'species_id': 'sp-2', 'name': 'Bunga Sepatu'},
          ],
        ),
      );
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');
      await cubit.pickOption('sp-2');

      expect(api.calls, contains('pick:sp-2'));
      expect(cubit.state.stage, NatureStage.answered);
    });

    test('"bukan ini" is reported without changing the screen', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');
      await cubit.reportWrong();

      expect(api.calls, contains('wrong'));
      expect(cubit.state.stage, NatureStage.answered);
    });

    test('saving sends the find with a client id', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');
      await cubit.saveToJournal(placeLabel: 'Taman');

      expect(api.saveBodies.single['species_id'], 'sp-1');
      expect(api.saveBodies.single['place_label'], 'Taman');
      expect(api.saveBodies.single['client_id'], isNotEmpty);
      expect(cubit.state.saved, isNotNull);
      expect(cubit.state.saving, isFalse);
      expect(cubit.state.savedOffline, isFalse);
    });

    test('a save with no signal is kept and reported as such', () async {
      final api = FakeNatureApi()
        ..failures['save'] = FakeNatureApi.networkError();
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');
      await cubit.saveToJournal();

      expect(cubit.state.savedOffline, isTrue);
      expect(cubit.state.saving, isFalse);
      // The round is not broken by it: the answer is still on screen.
      expect(cubit.state.stage, NatureStage.answered);
    });

    test('"foto lagi" goes back to the camera with the quota left', () async {
      final api = FakeNatureApi();
      final cubit = makeCubit(api);
      await cubit.load();
      await cubit.submitPhoto(bytes, path: 'photo.jpg');
      cubit.again();

      expect(cubit.state.stage, NatureStage.ready);
      expect(cubit.state.answer, isNull);
      expect(cubit.state.remainingToday, 4);
    });
  });
}
