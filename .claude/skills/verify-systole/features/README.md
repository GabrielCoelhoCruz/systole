# What Systole does, and how to prove it

Read this, then the file of the feature you need. `$v` and `$j` are set in [SKILL.md](../SKILL.md).

## Before each drive

- `$v build`, then `$v doctor` says `ready to drive`.
- Every drive without `--home` starts from the same state: seven silent songs in Music, nobody signed in, an empty queue, shuffle off.
- Only drive the copy that `$v` started.

## Conventions

- Use the names on screen. `controls` lists them.
- Commands are literal, one on each line.
- Follow an action with `expect`, so that the transcript has the result.
- Report a step you couldn't do with the command you tried. Don't count another way in as proof of it.

## Each feature file

One paragraph, then `Sub-features`, `How to get to it (user POV)`, `Driving it with verify.py`, `Gotchas`.

## Features

- [Music on this Mac](local-music.md): finding songs, tags, playing and pausing.
- [Queue and shuffle](queue-and-shuffle.md): what plays next, mixing, the first order, after a relaunch.
- [Lists, pages and text size](lists.md): sorting, the filter, back and forward, larger text.
- [Search](search.md): songs on this Mac, clearing, no network.
- [Spotify's player](spotify-player.md): following a phone, what comes next, the button that connects.
- [Made for you, and radio](mixes-and-radio.md): Spotify's mixes on Home, Start radio, the end of the queue.
- [Mini player](mini-player.md): the player in the menu bar.
- [Visualizer and equalizer](visualizer-and-equalizer.md): what is heard, what is changed, and Spotify's player.
- [Lyrics](lyrics.md): the page that follows the song, and going to a line.
- [Connect Spotify](connect-spotify.md): the four steps, the clipboard, the sign-in.
- [Command menu and keys](commands-and-keys.md): ⌘K, the keys of the window, the list of keys.
- [Undo and redo](undo.md): playlists, likes, typing.

Not mapped yet: the rest of Home, artist and album pages, playlists, likes, the sleep timer and outputs. `$v demo home` takes a picture of Home with invented music, and `likes`, `artist`, `podcasts`, `top`, `forgotten` and `lyrics` of others. A picture shows the looks, not that anything works.
