## Context
Design: `Kartu Detail v4A` (closed and open, 390×844) from the designer's `redesign` export; v3 was the
first version and is replaced. v4B (one sentence per page, dots) was the alternative. Current code:
`lib/presentation/screens/vocab/ar_card_detail_screen.dart`; `models/ar_cards.go`;
`src/pages/content/ArCardsPage.tsx`.

## Decisions

### Facts are a JSONB column, not a table
`ar_cards.facts jsonb NOT NULL DEFAULT '[]'`. Facts are few (max 5), ordered, always read and written with
their card, and never queried on their own. A child table would add joins and an admin CRUD for no gain.

### Data shape and limits
| Field | Type | Limit |
|---|---|---|
| `english_name` | string | 60 chars |
| `english_audio_url` | string | `https` URL |
| `habitat`, `food`, `height` | string | 24 chars each (a tile holds about one short word or "± 90 cm") |
| `facts[]` | array | at most 5 |
| `facts[].text` | string | required, 160 chars |
| `facts[].icon` | string | `fur`, `friends`, `water`, `food`, `home`, `star` (default `star`) |
| `facts[].audio_url` | string | empty or `https` URL |

Tile labels are fixed in the app ("Rumahnya", "Makanannya", "Tingginya"), so only values are stored. Icon
keys are drawn by the app; an unknown key shows `star`. Tile and icon background colours follow the design
by position.

### Old `description` stays
It is the fallback: a card with no `facts` shows its description as the single fact, without a speaker.
Existing cards therefore look right on day one.

### List order
`FindAllCards` had no `ORDER BY`, so the backend orders by `created_at, id`. This makes the collection grid
order stable (it was needed for the v3 "Kartu N dari M", which v4A dropped; the stable order stays).

### Fact card
The design shows one fact, but a card can hold up to five. The lead is the first sentence of the first
fact; the rest of that fact and every other fact form the detail. The detail shows two lines, and
"Baca selengkapnya" (shown only when there is more) opens all of it with "Tutup" at its end. The page is
the picture above and a cream sheet below that never takes more than 72% of the height; the fact card
scrolls inside it, so the AR button always stays on screen and large text does not overflow. Reduced
motion opens it without animation. No data change is needed: writers put the lead first.

### Reading aloud
One speaker plays the recordings of the facts that have one, in order, one after the other; tapping it
again, leaving the page or opening AR stops it. It is hidden when no fact has a recording. Nothing
autoplays. The old per-fact speakers, English-name pill and card-sound button are gone.

### Fields the page no longer shows
`english_name`, `english_audio_url`, `habitat`, `food` and `height` stay in the schema and backoffice
(removing them is a separate migration) but the app ignores them. Fact `icon` is also unused. The team
should decide whether to remove them before content is entered.

### Favourite
A set of card ids in `shared_preferences`. It is not personal data, not synced, and has no list yet.

### Security and privacy
- New fields are written only through the existing admin-authenticated card endpoints.
- The server rejects non-`https` media URLs and over-length values; the app renders text as plain text.
- The new fields are returned for locked cards too, as `sound_url` and `file_url` already are. The app
  only opens this page for unlocked cards. Hiding media of locked cards would be a separate change.
- No new child data.

### Media hosting
Recordings must be on `media.haloarunika.com`. `r2.dev` links are blocked by some Indonesian providers.

## Migration number
This releases with 3.1.0, before Berburu Huruf, so it takes **V76** (`master` is at V75). The unmerged
branches that use V76 to V79 (berburu-huruf, laporan-orang-tua, momen-tumbuh, peta-petualangan) must
renumber above V76 before they merge.

## Risks
- Content is empty until the team fills it in; hidden sections and the description fallback cover this.
- A backoffice tab left open from before the deploy would save a card without the new fields and clear
  them. Reload the backoffice after deploying.
- The real 3D rotation in the design is not delivered; the designer should know.
