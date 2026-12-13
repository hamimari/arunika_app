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

## 2b. Player redesign (design "Suara v2 · Landscape")
- [x] 2.5 Update the tests for the three speed choices and the seek bar
- [x] 2.6 Add the speed icons and the player card for both layouts
- [x] 2.7 Compare renders with the design at 844x390 and check 640x360

## 2c. Full screen (design "Layar penuh")
- [x] 2.8 Write failing widget tests for hiding the controls, the progress line
      and the speed menu
- [x] 2.9 Add the floating controls and compare renders at 844x390 and 640x360

## 3. Validation
- [x] 3.1 Analyze, tests and coverage ratchet (the steps of `make test-all`)
- [ ] 3.2 On a real phone, listen at all three levels and confirm the voice
      stays natural and pages still turn after narration ends
