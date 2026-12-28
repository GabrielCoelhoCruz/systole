# Lyrics

The lyrics page fills the window with the words of the song. The line being sung is lit and stays in view. The small lyrics under the record still work, with a setting of their own.

## Sub-features

- `follow` lights the line and scrolls to it. After you scroll, the page waits three seconds, then follows again.
- `go` to a line in the song with a click on it.
- `over` the visualizer when both are open.

## How to get to it (user POV)

- **Lyrics** in the Playback menu, or Cmd-L.
- The arrows beside **Lyrics** under the record, or the speech bubble in the visualizer.
- Escape, the cross or Cmd-L closes it. A name that leads to another page and Search do too.

## Driving it with verify.py

- `$v drive lyrics < $j/lyrics.txt`, then look at the pictures: `scrolled` has no lit line in view, `back` has.
- `$v demo lyrics` has a cover, and so its colours.

## Gotchas

- `verify.py` stands in for lrclib.net: only Harbour Lights has lyrics. The real library isn't covered.
- `press Play` finds the button of the list behind the page. The player's is `Play #2`.
