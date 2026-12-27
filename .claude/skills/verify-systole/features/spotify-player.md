# Spotify's player

Spotify songs are played by Soloist, Spotify's own player, which Systole runs and talks to. When a phone plays through it, Systole shows that song and what comes next. The button at the bottom of the sidebar says what is still missing.

## Sub-features

- `soloist-pair` says **Pair with Spotify…** until the player is signed in, **Connect Spotify…** while the Web API isn't, and **Spotify ready** with both.
- `soloist-follow` shows the song and the whole list that a phone started.
- `soloist-next` goes on to the next song.
- `soloist-control` sends Pause, Next and seeking to the player.

## How to get to it (user POV)

- Choose **Connect Spotify…**, enter a key, and pick Systole as the device on a phone. This needs an account, so the stand-in takes its place.
- **Queue** and **Up next** show what comes.

## Driving it with verify.py

Preconditions: `--soloist`.

- **All of it.** `$v drive spotify-player --soloist < $j/spotify-player.txt`.
- **Button.** `expect Connect Spotify…`, since nobody is signed in to the Web API.
- **Follow.** `phone follow 50`, `press Queue`, then `expect 51 songs`. Again after `phone queue`, when the player tells only ten.
- **Next.** `phone finish`, then `expect 50 songs`.
- **Control.** `press Pause`. `soloist` lists what the app told the player, with `pause` in it.

What a phone can do: `follow N`, `queue`, `near` (3 seconds left), `finish` (the next song starts) and `relink` (the next one starts as another release).

## Gotchas

- The stand-in is written from Spotify's documentation. It proves what Systole does with those messages, not what Spotify sends.
- **Spotify ready** can't be reached here: signing in needs a browser and an account. `spotify_tests.blood` covers it.
- The player tells about ten songs about 0.3 seconds after each start. Wait a second before you count, or you may see the list from before that.
