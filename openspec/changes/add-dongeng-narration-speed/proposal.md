# Change: Let families slow down dongeng narration

## Why
The dongeng narration sounds too fast for the children listening, and the reader
only offers play and pause.

## What Changes
- Add a speed button to the dongeng page reader with three levels: **Pelan**
  (0.75×), **Sedang** (0.9×) and **Normal** (1×, the recording as made).
- One tap moves to the next level (Normal → Sedang → Pelan → Normal). The button
  shows the current level and applies it at once, also during narration.
- Remember the level on the device for every dongeng and every app start.
- Start at **Sedang** until someone chooses another level.
- No backend, backoffice or audio file changes.

Out of scope: huruf, angka, animal and feedback sounds; a level per child
profile; syncing the level between devices; re-recording narration.

## Impact
- Affected specs: `dongeng-narration-speed` (new). Page turning
  (`dongeng-page-turn`) is unchanged: a page still turns when its narration
  ends, so slower narration keeps each page on screen longer.
- Affected code:
  `lib/presentation/screens/dongeng/detail/dongeng_detail_screen.dart`, a small
  preference store in `lib/core/storage/`, and their tests.
- Needs a new app release. Installed versions keep playing at 1×.
