# Change: Redesign the AR card detail page (Kartu Detail v4A)

## Why
The new design turns the card page into a picture "stage" with one "Fakta seru" card: a lead sentence, a
few lines of detail that open up, and a speaker that reads it aloud for a child who cannot read yet. It
replaces the first design (v3, with a pull-up sheet), which was built earlier on this branch; the designer
recommended v4A over v4B (facts split by sentence, paged with dots). The card data today is only a name, picture, one description and one
sound, so the backend and backoffice need new fields too.

## What Changes
- **Backend**: AR cards gain optional `english_name`, `english_audio_url`, `habitat`, `food`, `height` and
  an ordered `facts` list (text, icon, audio URL). Validated on admin create/update, returned by the card
  endpoints. The public card list gets a stable order.
- **Backoffice**: the AR card form edits the new fields.
- **App**: `ArCardDetailScreen` is rebuilt to the design: picture stage, name with a category pill, one
  "Fakta seru" card (lead sentence, "Baca selengkapnya", speaker), favourite heart (saved on the phone),
  and the existing "Hidupkan dengan AR" button. Icons come from the designer's SVG pack
  (`flutter_svg` is a new dependency). A card without facts shows its description; without either, no
  fact card.
- **Facts, not new fields**: the lead is the first sentence of the first fact, the rest of it and the
  other facts are the detail, and the speaker plays every fact recording in order. No schema change.
- **Dropped from the page by the new design**: the English-name pill, the habitat/food/height tiles,
  "Kartu N dari M", the pull-up sheet, and the card-sound button on the picture (the card sound still
  plays in AR). The backend and backoffice keep those fields, now unused by the app.
- **Also in the app, from the same design export**: the Tumbuh bottom-navigation icon (sprout on rising bars,
  filled when selected) and the parent profile page redesign (parent header, "Keluarga", Akses Premium,
  "Akun" rows). The profile keeps only what the app has: no adults, devices, Mode Anak, PIN or roles.
- **Already built on `feat/card-detail-audio`**, recorded here so the specs match the code: sound badge on
  the card list, and auto page turn in the dongeng reader.

## Not in this change
- Rotating 3D model (the stage shows the card picture).
- "Tebak yuk!" quiz (no quiz screen designed yet).
- A favourites list, or favourites synced to the account.
- File upload in the backoffice: uploads are currently off, so recordings are pasted as URLs.

## Impact
- Affected specs: `ar-card-detail`, `ar-sound-playback`, `collection-screen`, `dongeng-page-turn`
  (modified); `ar-card-content`, `ar-card-content-backoffice` (new)
- Affected repos: `arunika-backend`, `arunika-backoffice`, `arunika_app`, each on `feat/card-detail-audio`
  from `master`
- Database: one additive migration on `ar_cards` (V76)
- Compatibility: new fields are optional; app versions already released ignore them
- Deploy order: backend and migration, then backoffice, then the app release

## Release
Ships with 3.1.0, before Berburu Huruf. Approved 2026-12-09.
