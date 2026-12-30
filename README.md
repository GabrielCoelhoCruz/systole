# Systole

**A native Mac music player for Spotify, Audius and your own files, written in [Blood](https://blood-lang.org).**

It plays Spotify through Spotify's own engine, so it doesn't need librespot, which [has stopped playing on some accounts](https://github.com/librespot-org/librespot/issues/1649). It has a small player in the menu bar, and it can play on your other devices.

![The visualizer, in the colours of the cover, with invented music](docs/visualizer.jpg)

Six looks that move with the music, in the colours of the cover. One of them, Words, draws the line being sung. Press V.

![Systole's Home, with invented music](docs/home.png)

## Systole and Bloodify

[Bloodify](https://github.com/awesamarth/bloodify) is another Mac player for Spotify written in Blood. This is Systole next to Bloodify 0.2.1.

| | Systole | Bloodify |
|---|---|---|
| How Spotify's songs play | [Soloist](https://developer.spotify.com/documentation/soloist), Spotify's own player | Its own librespot, or Soloist if you choose it |
| Setup for Spotify | A Soloist key and a Client ID | Sign in. With Soloist, a key too |
| Get the app | Build it yourself | Download, not notarized by Apple |
| Play on other devices | Yes | No |
| Player in the menu bar | Yes | No |
| Music without an account | Your files and Audius | Your files |
| Visualizer | Six looks, one of them the lyrics | Five looks, and your own |
| Ten-band equalizer | Yes | Yes |
| Song and artist radio | Yes, through Soloist, by an address Spotify doesn't document | Song radio |
| Lyrics in time | Yes, on a page of their own: from LRCLIB for your files and Audius, and from Spotify for its songs after a second sign-in | Yes, from Spotify |
| Sleep timer | Yes | No |
| Sort a list and find in it | Yes | Yes |
| Undo, command menu | Yes | Yes |
| Memory, no account, window open | 42 MB | 51 MB |
| App on disk | 1.2 MB, and 25 MB for Soloist | 7.2 MB, and 25 MB if you use Soloist |
| Start to first window | 957 ms beside Bloodify, 727 ms after a faster start, [see bench](bench/2026-12-28.md#start) | 600 ms |

Both were built from source and measured on the same busy Mac on 28 December 2026. [The runs, and the source of every row](bench/2026-12-28.md).

## The menu bar player and the film

<img src="docs/tiny.png" width="340" alt="The little player that opens from the menu bar, with invented music">

The whole player again, one click away in the menu bar.

[![Systole, a native music player for the Mac, written in Blood](docs/banner.png)](docs/systole.mp4)

**[Watch the 49-second film](docs/systole.mp4)**. It is written in Blood too: [every frame and every sound](film).

[![Four moments of the film: memory falling from 951 MB to 114 MB, the window, the menu bar player, and "written in Blood"](docs/film.gif)](docs/systole.mp4)

## Systole and Spotify

| | Systole | Spotify 1.3.14 |
|---|---|---|
| Memory, signed in, Home just opened | **101 MB** | 951 MB |
| On disk | **26 MB** (1.2 MB app + 25 MB Soloist) | 449 MB |
| Launch to first window, signed out | **524 ms** | 717 ms |
| CPU of the app's own processes, Home open, another device playing | **about 2%** | 35 to 45% |
| CPU macOS spends drawing the screen meanwhile, window in sight | **about 10%** | not measured |

Measured on one M5 Pro Mac with macOS 27.2 and other work running. Memory is the footprint that Activity Monitor
shows, for the app and every process it started.

- **Systole's memory** is from 24 December 2026, on a real account, 12 seconds after launch: 73 MB for the app and 27 MB
  for Soloist, before rounding. It is one launch. After a tour of the pages it was 116 MB.
- **Spotify's numbers, launch and CPU** are from 23 December, with both apps on the same account and neither making the
  sound. Launch is the middle of seven runs, taken in turns. Spotify had an animated song video on screen, which is
  part of its CPU.
- **Drawing the screen** is work macOS does for every app, in a process of its own called WindowServer. While a song plays
  the record turns, and with the window in sight that took 10% of one processor core on a 240 Hz screen on 24 December, in the demo.
  Until the record was held to 30 pictures a second it took 45%. With the record still, the whole screen took about 2%.
  Spotify makes WindowServer work too, but it wasn't on this Mac any more to measure.
- **Since then** launch shows no measurable difference. Systole's app now does a third of the work while a song plays, and
  a twentieth while it is paused, counted in processor instructions. The film still shows the first version's 114 MB.

[The runs](bench/2026-12-24.md) are in the repo.

Spotify's app also does far more. [`bench/bench.swift`](bench/bench.swift) is the ruler, so you can
check on your own Mac.

## What it does

- **Spotify**, played by [Soloist](https://developer.spotify.com/documentation/soloist), Spotify's own
  player for other apps. Likes, playlists, podcasts, albums, artists, search and devices. Needs Premium.
- **[Audius](https://audius.co)**, an open catalogue, with no account, and the music in `~/Music`.
- **A shuffle that remembers.** Songs you haven't heard in two weeks come first, and an artist's songs are kept apart.
- **Forgotten music.** Home brings back songs you used to love and likes you forgot.
- **Made for you.** The first row on Home keeps the mixes Spotify makes for you, such as Discover Weekly and Daily Mix, once you played them
  or pasted their link. One click plays the whole mix.
- **Song and artist radio.** Right-click a song or an artist and choose **Start radio**, or find it with Cmd-K. The song you chose plays first, and
  songs you queued stay. When the queue ends, the radio of the last Spotify song follows. To turn that off, choose Playback, Keep playing when the queue ends.
- **Your top music.** The songs and artists you played most in the last 4 weeks, 6 months or year.
- **Where it plays from.** Under the song, the playlist, album or artist it was started from, one click away.
- **A visualizer** (V) that fills the window: Flow, Heart, Groove, Veins and Ridges. Up and down change the look. With Reduce
  Motion on, it moves slowly and without flashes.
- **An equalizer** (E) with ten bands and ready-made curves, for Spotify's songs too.
- **Lyrics in time** (Cmd-L) on a page of their own, large, over the colours of the cover or over the visualizer. Click a line to go
  there in the song. They show small under the record too, and the line being sung in the menu bar. For Spotify's songs they are off until
  you [turn them on](#lyrics-of-spotifys-songs).
- **A sleep timer**: 15, 30 or 60 minutes with a fade, or after this song.
- **Your playlists, all of them yours to change.** Drag songs into a new order, or onto a playlist in the sidebar. The pencil
  changes the name, description and cover, and lets friends add songs.
- **Many songs at once.** Command-click or Shift-click to pick them, then right-click to like, queue, add or remove them all.
- **Search past the first ten songs**, with podcast episodes too, and every album, single and compilation an artist has.
- **Your speakers, your loudness.** Send the sound to any output on this Mac, and keep every Spotify song equally loud.
- **Sort by when you added a song**, newest or oldest first, in your likes and playlists.
- Paste a Spotify link in the search field to open it, playlists by Spotify included.
- Click a song's name in the player to open its album, or an artist's name anywhere to open their page.
- **A command menu** (Cmd-K) that finds every command, place and playlist by a few letters.
- **Keys for everything.** Space plays and pauses, the arrows go 5 seconds back or on, Cmd with up or down turns the volume, and S, R, M, L, Q, V
  and E are shuffle, repeat, mute, lyrics, the queue, the visualizer and the equalizer. `?` lists all of them. Scroll over the menu bar icon for the volume.
- **Undo** (Cmd-Z) for likes, and for songs you added to a playlist, removed or moved. A playlist that changed elsewhere since is left as it is.

This is a young app, first made in two days in December 2026. Playing Spotify songs, going on from one to the next and past the end of the
queue, episodes, whole playlists, switching devices, choosing an output and changing your library were tried on a real account.
Dragging songs into a new order, changing a cover, Made for you and radios were tried against a stand-in for Spotify, not on a real account.
Expect rough edges, and please open an issue when you find one.

## Connect Spotify

Choose **Connect Spotify…** at the bottom of the sidebar. A card leads through four steps and opens the page that each one needs. You do this once:

1. **A key.** Create a [Soloist key](https://developer.spotify.com/dashboard/soloist) and copy it. Systole takes it from the clipboard when you
   come back, downloads Soloist from Spotify and checks Spotify's signature.
2. **An app of your own.** On [Spotify's page](https://developer.spotify.com/dashboard/create) tick Web API and paste the redirect URI
   `http://127.0.0.1:8989/login`, which is on your clipboard by then. Create the app and copy its Client ID, which Systole takes too.
3. **The sign-in**, in your browser.
4. **Pick Systole.** In the Spotify app on the same network, play a song and pick **Systole** as the device.

You can stop at any step. The card goes on there the next time, and shows what is done and what is left. The button in the sidebar says
**Spotify ready** once both the player and the sign-in work. Click it, and then a step, to do that step again.

Systole looks at the clipboard only while the card is open and in front, and only at what you copied after it opened a page. It takes nothing but a
key or a Client ID. macOS may ask you whether it may paste. You can also paste both yourself.

Soloist keeps the key in `~/Library/Application Support/Systole/soloist-data`. The sign-in is in the
keychain. The Client ID isn't a secret.

## Lyrics of Spotify's songs

Spotify's rules keep its songs from being shown with another service's lyrics, and its public tools have no lyrics. So Systole shows them only if you
turn on Spotify's own: choose **Spotify's lyrics…** in the Playback menu, or the button on the lyrics page.

**This isn't official.** It is a second sign-in, as one of Spotify's own apps, to an address Spotify keeps for itself. It may break Spotify's
terms, it can stop any day, and the risk is your account's. It is off until you turn it on, and everything else works without it.

It is used for lyrics and nothing else: songs still play through Soloist, and your library and search still use the Web API. The sign-in is in the
keychain, apart from the other one, and goes only to Spotify's servers. **Turn off** in the same place makes Systole forget it. When Spotify has
no lyrics for a song, or doesn't answer, Systole says so and asks nobody else.

It was tried on one real account, on 30 December 2026: the lyrics of three songs came in time, also after a jump and after a relaunch.

## What it can't do

Spotify's public tools for other apps leave these out: downloads for offline, crossfade,
music videos, DJ, Blend, Jam, friends' activity and podcast speed.
They also can't make a playlist private, and a search stops at about 20 songs.

Spotify doesn't list Discover Weekly, Daily Mix and its other mixes for personal apps, nor their songs. Systole shows a mix only after you
played it or pasted its link, and Spotify's player plays it. Recommendations and related artists are kept from personal apps too, so the
other rows on Home are worked out from your recent plays, top songs and top artists.

Radio isn't a promise. Soloist plays it from an address (`spotify:station:track:…`) that Spotify's documentation doesn't have, and Spotify can
end that any day. Others report that it works. Here it was only tried against a stand-in, not on a real account. When a radio doesn't start, the
song you chose plays by itself and Systole says so. When the queue ends, songs from Home follow instead.

## Letting Systole hear Spotify's songs

Spotify's player is a program of its own, so the visualizer and the equalizer need macOS's permission to hear it. macOS asks
the first time you use one of them with a Spotify song. If you said no, allow it in System Settings, Privacy & Security, under
System Audio Recording. Systole hears only that player, only while one of the two is on, and keeps and sends nothing. Your
own files and Audius need no permission.

## What leaves this Mac

With Lyrics on or the lyrics page open, the title and artist of each of your own songs and of Audius's go to [LRCLIB](https://lrclib.net), an
open lyrics library. It is never told of a song from Spotify. If you turned on Spotify's lyrics, the ID of each Spotify song goes to Spotify
instead, with that sign-in and a random number that stands for this Mac. Once a day, and when you find a new one, the link of each mix in Made for you goes to Spotify's public
[oEmbed](https://developer.spotify.com/documentation/embeds/reference/oembed) page, which gives its name and cover. That request has no sign-in and no
cookies, but the link itself is of your mix. What you have heard is kept only on this Mac, for two months. So is the list of songs in your music
folders, in `~/Library/Application Support/Systole/local-songs.plist`, which lets them show at once. So is Home as you last saw it, which
shows at launch while the new one loads, with the playlists in the sidebar and your mixes; signing out deletes it. The queue, Favourites and the songs heard have files in the same folder.

## Build

There is no download yet. On an Apple Silicon Mac with macOS 15 or newer:

```sh
git clone https://github.com/GabrielCoelhoCruz/systole && cd systole
./build.sh --release   # needs blood 0.0.26 and Apple's command line tools
open Systole.app
```

Without `--release` it builds Systole Dev, for trying changes. That copy has its own Spotify sign-in, settings and files, so it
can't touch those of the Systole you use.

## How it works

`cocoa.blood` calls the Objective-C runtime directly, with no Swift. The only C is the names in `names.c`, and `ear.m`, which runs on macOS's sound threads. `player.blood` has the
catalogue and playback, `net.blood` asks again when a server goes silent, `stuck.blood` does that for a song that plays, `scan.blood` the music on this Mac, `saves.blood` the files that keep the queue, Favourites, the songs heard and Liked songs, `spotify.blood` runs Soloist and talks to the Web API, `lists.blood`
keeps the lists you opened in memory and checks them when you open them again, `home.blood`
has Home and the album and artist pages, `mixes.blood` the mixes in Made for you, `radio.blood` radios, `extras.blood` the listening memory, lyrics and sleep timer, `library.blood`
everything that changes your Spotify library, `edit.blood` picking songs and editing a playlist, `undo.blood` taking such changes back, `keys.blood` the table of all commands and
their keys, `command.blood` the command menu, `setup.blood` the steps to connect Spotify, `sound.blood` this Mac's
outputs and loudness, `ear.blood` what the music does, `shape.blood` the equalizer, `stage.blood` and `looks.blood` the visualizer, `lyrics.blood` the lyrics page, `singing.blood` Spotify's own lyrics with their sign-in, `accesspoint.blood` the messages and the cipher for that, `view.blood` the window and the popover, and `queue.blood`
the queue rules, which `blood test` checks.

The way to Spotify's lyrics comes from [Bloodify](https://github.com/awesamarth/bloodify), and there from
[librespot](https://github.com/librespot-org/librespot). [NOTICE](NOTICE) has what was taken and its license.

The idea of a tiny native player in the menu bar comes from [busic](https://github.com/maria-rcks/busic).

`./build.sh && Systole.app/Contents/MacOS/systole --demo home` shows the app with invented music and no network.
`film/render.sh` renders the film and the banner: a ray-traced record, bloom, motion blur and a synthesised score, with
no graphics library beyond the Mac's own text and shapes. It also needs ffmpeg, to pack the pictures and the sound into one file.

## Help out

Bugs, ideas and pull requests are welcome. You can work on most of it without a Spotify account; see
[CONTRIBUTING.md](CONTRIBUTING.md).

## Not Spotify

Systole isn't made, endorsed or supported by Spotify. You use your own Soloist key and your own Spotify
app, and your account stays between you and Spotify. "Spotify" is a trademark of Spotify AB.

[MIT](LICENSE)
