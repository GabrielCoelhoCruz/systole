---
name: verify-systole
description: "Drive the real Systole app on this Mac and prove what a change does: press its buttons, play songs, search, follow a stand-in for Spotify's player, relaunch, and take pictures of the window. Use before merging any change to what Systole shows, plays or saves, or when asked to run, try or screenshot Systole."
---

# Verify Systole

Systole is a native Mac app. The surface is its window, its mini player in the menu bar and its menus. This skill builds a copy with an id of its own, starts it nearly invisible and silent, and does with its real controls what a hand would do.

The copy never touches the Systole somebody uses: it has its own settings, files, keychain name and home folder, no network but stand-ins for the lyrics library and for Spotify, and it takes no focus and no media keys. Never run a test program with the id `local.systole` or `local.systole.dev`.

All commands run from the root of the repository. You need an Apple Silicon Mac, Blood 0.0.26, Apple's command line tools and Python 3.

```sh
v=.claude/skills/verify-systole/scripts/verify.py
j=.claude/skills/verify-systole/journeys
```

## Launch

```sh
$v build      # a few seconds; does nothing when the sources are the same
```

`drive` starts the app, waits for its `ready`, runs your commands and quits it, so nothing stays open. Every drive starts with an empty home and seven silent songs in its Music folder: Harbour Lights, Paper Boats, Copper Sky, Night Bus and Low Tide (30 s each), Short One (3 s), and `7`, which has no tags.

One drive at a time in a checkout. Two checkouts can run side by side.

A drive uses the Mac's real sound service, muted, and closes it before it quits. `blood test` never does: its player is the stand-in in `still_tests.blood`.

## Doctor

```sh
$v doctor
```

It changes nothing. It checks the Blood version, that the copy and its helper are whole and of these sources, its id, and that nothing is left running from an earlier drive. `drive` runs it first and stops when it fails. After `NOT READY: still running`, use `$v clean` and build again.

## Drive

```sh
$v drive local-music < $j/local-music.txt
$v drive my-check <<'E'
press On this Mac
play Copper Sky
expect "Pause"
shot playing
E
```

| Command | Does |
|---|---|
| `press NAME` | clicks the button with this title or VoiceOver name. `NAME #2` is the second one on screen |
| `menu TITLE` | chooses an item of the menu bar, such as `Mini player` or `Lyrics` |
| `play WORDS` | double-clicks the first song on screen whose row has these words |
| `type TEXT` | types in the search field; `type` alone clears it |
| `key ⌥⌘F`, `keys TEXT`, `side 3` | presses a key, types letter by letter, presses a side button of a mouse (3 back, 4 forward) |
| `click WORDS`, `click at 40 700` | a click of the mouse on those words, or on a point from the top left of the window |
| `expect TEXT`, `refuse TEXT` | wants the text on screen, or gone, within 5 seconds. Buttons are in quotes: `expect "Pause"` |
| `rows`, `text`, `controls` | list the songs, all words and all controls on screen. Start here when a name isn't found |
| `remember X`, `same X`, `differs X` | keep the order of the songs on screen and compare it later, also after a relaunch |
| `slide NAME VALUE` | moves a slider: `slide 1K hertz 6` |
| `scroll N` | turns the wheel over the middle of the window; `-300` is down |
| `hears HZ LOW HIGH` | wants a tone in what the app hears between these, in dB. `-180` is nothing. Needs `--tones`. `speaks` is the same for what leaves through our speaker when Spotify's sound goes through the equalizer |
| `ear N` | how far the app is with hearing Spotify's player: 0 off, 1 nothing yet, 2 it hears, 3 through the equalizer |
| `shot X` | a picture of the window, or of the mini player while it is open |
| `file F`, `file F KEY VALUE` | show a file the app saved, or want a value in it |
| `wait S` | waits this many seconds. Prefer `expect` |
| `key ⌘K`, `keys TEXT`, `focus` | presses a key, types letters one by one where the focus is, and says what has it |
| `menus` | lists the menu bar, with `(off)` behind what can't be chosen now. `expect` looks there too |
| `row WORDS > TITLE` | chooses a line of the menu that a right click on this song opens |
| `drag WORDS > N` | drops this song before row N |
| `list NAME 1 2 3`, `likes 1 2`, `elsewhere NAME 1 2`, `asked` | with `--spotify`: want this at Spotify, change it as another device, and show what was asked. See [undo](features/undo.md) |
| `plays …`, `oembed …`, `account …`, `named`, `ordered …`, `never …` | with `--spotify --soloist`: what Spotify has, how oEmbed answers, who is signed in, and any order to the player. See [mixes and radio](features/mixes-and-radio.md) |
| `copy`, `clipboard`, `away`, `back`, `opened`, `agree`, `disagree` | with `--spotify --new`: the clipboard, the browser and the sign-in. See [Connect Spotify](features/connect-spotify.md) |
| `lyrics …`, `inside`, `library …` | with `--soloist --spotify`: how the servers behind Spotify's own lyrics answer, what they were asked, and the songs that lrclib.net was asked for. See [lyrics](features/lyrics.md) |
| `phone …`, `told ORDER`, `soloist` | with `--soloist`: what somebody does on a phone, the last order the app gave Spotify's player, and all of them. See [the Spotify player](features/spotify-player.md) |

`--tones` gives Copper Sky something to hear: 125 Hz, 1 kHz and a drum. The copy stays silent.

`--home NAME` goes on with the home and settings of an earlier drive that passed, for what has to survive a relaunch.

`$v demo home` takes a picture of the demo, with invented music.

It stops at the first line that fails. The exit code is 0 only when every line worked and the app quit by itself.

## Evidence

`.verify/evidence/NAME/` has `transcript.txt` with each command and its result, the pictures, and `stderr.txt`. Git ignores the folder.

- Prove the change with the steps a user takes. Run the same script on `main` and on your branch, and show both.
- Capture the step and what came of it, not only the last screen.
- For what is saved, relaunch with `--home` and look again, or check the file with `file`.
- Look at the pictures. A transcript doesn't see a control that is in the wrong place.
- Say what you couldn't reach. A real Spotify account, sound you can hear, that a click outside the mini player closes it, the look of a drag or a menu, dialogs and the network aren't covered here.

`blood check && blood lint && blood test` still has to pass. A change to accounts, tokens or likes also needs `/verify-account-orders`.

## Cleanup

```sh
$v clean
```

It stops what runs from this checkout's `.verify` folder, by path, and removes the copy, its homes and its settings. The proof in `.verify/evidence` stays.

## Features

[The map](features/README.md) says how to reach and prove each feature. Read the file of the feature you changed before you drive.

## Helpers

- `scripts/verify.py`: all commands above. Without arguments it prints its usage.
- `scripts/drive.m`: loaded into the copy only. It finds and presses the controls.
- `scripts/soloist.py`: the stand-in for Spotify's player. The app starts it itself.
- `scripts/inside.py`: the stand-in for the servers behind Spotify's own lyrics, with an access point that does the whole exchange of keys.
- `scripts/spotify.py`: the stand-in for Spotify's Web API, for `--spotify`. The sign-in is in a keychain that `drive.m` pretends, never in the one of this Mac.
