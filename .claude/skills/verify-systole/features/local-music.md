# Music on this Mac

Systole lists the songs in your Music folder with the title, artist and cover from each file, and plays them.

## Sub-features

- `local-scan` finds the songs at launch and saves the list for the next one.
- `local-tags` shows title and artist; a file without tags shows its name and "On this Mac".
- `local-play` plays a song, and Pause stops it.

## How to get to it (user POV)

- Choose **On this Mac** in the sidebar.
- Search finds the same songs.
- **Add a folder…** adds more places (a system dialog, not driven here).

## Driving it with verify.py

Preconditions: none beyond the baseline.

- **All of it.** `$v drive local-music < $j/local-music.txt` ends with `PASSED local-music`.
- **List.** `press On this Mac`, then `expect 7 songs`. `rows` shows `Harbour Lights | Vela Norte | 0:30` and `7 | On this Mac | 0:30`.
- **Play.** `play Harbour Lights`, then `expect "Pause"`. The right side says `Playing from On this Mac`.
- **Pause.** `press Pause`, then `refuse "Pause"`.
- **Saved.** `file local-songs.plist` has the seven songs.

## Gotchas

- The songs are sorted by the disk, not by title. Find rows by their words.
- A changed or added file is noticed at the next launch. Put it in `.verify/homes/NAME/Music` and drive again with `--home NAME`.
- All songs are silent. This proves that a song is on, not that it sounds right.
