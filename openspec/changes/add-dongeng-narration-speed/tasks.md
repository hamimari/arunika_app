## 1. Preference
- [x] 1.1 Write failing tests for the speed store: default Sedang, save and read
      back, unknown stored value falls back to Sedang
- [x] 1.2 Add the store in `lib/core/storage/` using `shared_preferences`

## 2. Reader
- [x] 2.1 Write failing widget tests in `dongeng_detail_screen_test.dart` for
      each scenario in the spec (stub `setSpeed` on the fake player)
- [x] 2.2 Apply the stored speed to the player before narration starts
- [x] 2.3 Add the speed button for both layouts: beside the progress bar with
      text shown, beside the audio button with text hidden (the header has no
      width for it)
- [x] 2.4 Check the reader fits a narrow landscape phone with 140% text

## 3. Validation
- [x] 3.1 Analyze, tests and coverage ratchet (the steps of `make test-all`)
- [ ] 3.2 On a real phone, listen at all three levels and confirm the voice
      stays natural and pages still turn after narration ends
