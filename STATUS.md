# Status: Tanya Alam (app)

Branch `feat/tanya-alam`, PR against `cart`. The backend is
hamimari/arunika-backend#8 and the backoffice hamimari/arunika-backoffice#5.

## What is here (2026-12-03)

The whole Tanya Alam feature on the app side, behind the `tanya_alam` feature
flag, which is off until the backoffice turns it on.

- **The checks that run before a photo leaves the device**
  (`lib/services/nature/photo_checks.dart`): a face large enough to be the
  subject stops the upload, then brightness, then focus, then whether the
  labels show anything natural at all. The thresholds come from the backend's
  config, so an evaluation can tune them without shipping an app. A label
  that can only raise the safety floor — spider, snake, mushroom — is sent
  even when the labeller is unsure, and it wins over a more confident
  ordinary label.
- **Preparation in an isolate** (`photo_pipeline.dart`): decode, bake the
  orientation in, resize to 1024 px and measure sharpness and brightness, off
  the UI thread so the camera preview does not stutter.
- **`NatureApi`, models and `NatureRepository`**: the upload (presigned or
  through the backend), identify, pick, "bukan ini", the journal, missions,
  and `X-Device-Id` from a random id kept on the device.
- **The offline journal** (`journal_store.dart`, sqflite): a find is written
  to the device before it is sent and shown straight away; a retry reuses its
  client id, so the backend treats it as the same save and no second badge is
  handed out.
- **The screens**: camera, the answer (the danger banner first, and the
  warning is played alone before the name), the options when the answer is
  uncertain, the refused screen, the terms screen with a checkbox for the
  parent, the locked preview that asks for a grown-up rather than showing a
  price, the quota screen, and Jurnal Alam with level, badges, missions and
  the "sungguhan!" celebration for a Kartu Koleksi match.
- **Entry points**: the Belajar hub card, a Beranda card, and the
  `/tanya-alam` and `/jurnal-alam` routes, all gated on the flag.
- **Tests**: 19 cubit cases, 14 widget cases, the on-device checks and the
  repository against a fake API and a real sqflite database.

## Run here

- `dart format` parses and formats every file added or changed.
- `openspec validate add-tanya-alam --strict` passes.
- The path contract (`test/contract/openapi.yaml`, synced from the backend
  branch) covers all ten new Tanya Alam paths.

## Not run here

Flutter's packages cannot be fetched in this sandbox (pub.dev is not
reachable), so `flutter pub get`, `flutter analyze` and `flutter test` have
not been run, and the new dependency versions (`camera`,
`google_mlkit_face_detection`, `google_mlkit_image_labeling`, `image`,
`sqflite`, `sqflite_common_ffi`) have never been resolved. CI runs all three
on the pull request. Nothing has been run on a device either: the camera, ML
Kit and the audio playback have not been exercised, and no photo has been
sent to a real backend.
