# Search

One field finds songs on this Mac, in the open catalogue and, when signed in, on Spotify.

## Sub-features

- `search-local` finds songs on this Mac at once.
- `search-play` plays a result.
- `search-silent` says so when the catalogue doesn't answer, and keeps the songs of this Mac.
- `search-clear` goes back to the page from before.

## How to get to it (user POV)

- Click the field at the top, press Command-F, or choose **Edit > Search**.
- The mini player has a field of its own.

## Driving it with verify.py

Preconditions: none beyond the baseline.

- **All of it.** `$v drive search < $j/search.txt`.
- **Find.** `menu Search`, `type copper`, then `expect Copper Sky` and `refuse Night Bus`.
- **Play.** `play Copper Sky`, then `expect "Pause"`.
- **No answer.** `type zzzz`, then `expect The catalogue didn't answer`.
- **Clear.** `type` with nothing behind it, then `refuse zzzz`.

## Gotchas

- The copy has no network, so results of the open catalogue and of Spotify can't be proved here. `search_tests.blood` has tests with invented answers.
- `type` hands over the whole text at once, not letter by letter.
- Copper Sky can stay on screen as the song that plays. To check that a result is gone, refuse its whole row.
