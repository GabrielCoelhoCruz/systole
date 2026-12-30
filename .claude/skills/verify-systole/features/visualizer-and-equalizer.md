# Visualizer and equalizer

The visualizer fills the window with a picture that moves with the music. The equalizer changes the sound of every song that plays on this Mac. Our own player's songs pass through Systole. Spotify's come from another program, which macOS lets Systole hear after asking.

## Sub-features

- `look` draws six looks in the colours of the cover, and comes to rest in silence. Ridges shows the last four seconds of the song.
- `words` is the look made of the line being sung, or of the song's name while there are no lyrics. **Show lyrics** turns them on.
- `controls` go away after three seconds without the pointer.
- `shape` lifts and lowers ten bands. Flat changes nothing.
- `spotify-sound` hears Spotify's player, and with the equalizer on plays it through Systole. It lets go when nothing comes.

## How to get to it (user POV)

- **Visualizer** and **Equalizer** beside the volume, the Playback menu, or V and E.

## Driving it with verify.py

Preconditions: `--tones`.

- **Looks.** `$v drive visualizer --tones < $j/visualizer.txt`, then look at the pictures: `rest` has flat lines, `ridges` hasn't.
- **Words.** `$v demo words` has lyrics. A drive has no network, so there it shows the song's name.
- **The page behind it.** `$v drive covered-page --spotify --soloist < $j/covered-page.txt`.
- **Bands.** `$v drive equalizer --tones < $j/equalizer.txt`.
- **Spotify's player.** `$v drive spotify-sound --soloist --tones < $j/spotify-sound.txt`. The stand-in plays the tones with `afplay`, so quietly that you can hardly hear it.

## Gotchas

- The visualizer rests while other windows cover it, also in a drive. When you measure what it costs, look that it draws: `MTL_HUD_ENABLED=1 MTL_HUD_LOG_ENABLED=1` before a drive puts each picture's time in `stderr.txt`.
- `spotify-sound` needs System Audio Recording for the program you start it from. Without it, `ear` stays at 1.
- `shot` asks the app for a still picture, since what the graphics chip draws isn't in a window's picture.
- Sound through a Bluetooth headset, a change of output while it plays, and a real Spotify account aren't covered.
