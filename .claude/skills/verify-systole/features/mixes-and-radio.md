# Made for you, and radio

The first row on Home keeps the playlists that Spotify made for this person. **Start radio** plays songs that go with a song or an artist. When the queue ends, the radio of the last Spotify song follows.

## Sub-features

- `mixes-seen` takes mixes from what was played lately, from what Spotify's player tells, and from pasted links. Playlists for everyone stay out.
- `mixes-name` asks oEmbed for the name and cover, later again without an answer. A mix that Spotify no longer knows goes.
- `mixes-account` keeps them over a relaunch, and drops them at a sign-out and for another account.
- `radio-song` plays the chosen song first, then what somebody queued, then the radio.
- `radio-fails` plays the song by itself when the radio is refused or silent, and stops one that comes too late.
- `radio-end` follows the last song of the queue, with Home's songs when there is no radio, and with nothing when it is switched off.

## How to get to it (user POV)

- **Home**, first row. Paste a link of a mix in the search field.
- Right-click a song, or an artist's card, and choose **Start radio**. ⌘K has it for the song that plays, and for the artist whose page is open.

## Driving it with verify.py

Preconditions: `--spotify --soloist`, and `expect Spotify ready` before the first song.

- **Mixes.** `$v drive mixes --spotify --soloist < $j/mixes.txt`, then `mixes-2`, `mixes-3` and `mixes-signed-out`, each with `--home mixes`. `mixes-empty` starts with nothing.
- **Radio.** `radio`, `radio-queue`, `radio-late` and `radio-end`.
- **By hand.** Lines before the first command set what is there when the app starts: `plays weekly daily chart editorial gone` was played lately, `oembed yes`, `slow` or `failing`, `account NAME` is somebody else, and `account` alone ends the sign-in. They work later too. `named` lists what oEmbed was asked. `phone mix ID`, `phone queue-song` and `phone radio yes`, `refused`, `silent` or `late` are about the player. `ordered WORDS` wants an order to the player among all so far, `never WORDS` the opposite.

## Gotchas

- The radio's address isn't in Spotify's documentation. The stand-in does what others report of the real player: the radio opens with another song and tells 49 more. That Spotify still does so isn't proved here.
- Each radio of the stand-in has its own songs: that of `Tune 3` goes from `Phone Song 5300` on.
