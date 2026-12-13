# Change: Let families slow down dongeng narration

## Why
The dongeng narration sounds too fast for the children listening, and the reader
only offers play and pause.

## What Changes
- Redesign the reader's sound player to the "Suara v2 · Landscape" design: one
  card with a seek bar and times, three speed choices, previous page, play and
  next page.
- The speed choices are **Pelan** (0,75×, turtle), **Biasa** (1×, walking) and
  **Cepat** (1,25×, rabbit). A tap picks one and applies it at once, also during
  narration.
- Remember the choice on the device for every dongeng and every app start.
- Start at **1×**, as in the design, until someone chooses another level.
- No backend, backoffice or audio file changes.

Out of scope: huruf, angka, animal and feedback sounds; a level per child
profile; syncing the level between devices; re-recording narration; highlighting
the sentence being read (it needs timing data the backend does not have).

## Impact
- Affected specs: `dongeng-narration-speed` (new). Page turning
  (`dongeng-page-turn`) is unchanged: a page still turns when its narration
  ends, so slower narration keeps each page on screen longer. The previous and next
  page buttons move into the player card.
- Affected code:
  `lib/presentation/screens/dongeng/detail/` (screen and new player card), the
  speed icons in `assets/icons/speed/`, a small preference store in `lib/core/storage/`, and their tests.
- Needs a new app release. Installed versions keep playing at 1×.
