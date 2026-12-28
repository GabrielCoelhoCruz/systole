# Undo and redo

⌘Z takes back likes, and songs added to a playlist, removed from it or moved in it. ⇧⌘Z does them again. Before a playlist is changed back all of it is read again. When it isn't as the edit left it, nothing is sent.

## Sub-features

- `undo-playlist` puts songs back to their places, moves them back, or takes added ones out.
- `undo-changed` leaves a playlist alone that somebody else changed since.
- `undo-like` turns hearts and Favourites back.
- `undo-words` undoes typing while the focus is in a field.
- `undo-name` names in the Edit menu what goes back.

## How to get to it (user POV)

- Right-click a song in a playlist of yours and choose **Remove from this playlist**, then press ⌘Z or choose **Edit > Undo**.

## Driving it with verify.py

Preconditions: `--spotify`, a stand-in for the Web API with the playlists `drive` (Night drive: songs 1 to 6), `friday` (20 to 22) and `theirs`.

- **All of it.** `$v drive undo --spotify < $j/undo.txt`.
- **By hand.** `row Tune 3 > Remove from this playlist`, `key ⌘Z`, then `list drive 1 2 3 4 5 6`. `elsewhere drive 9 1 2` is another device. `asked` shows each change that Spotify was asked for.
- Typing is in `keys.txt`.

## Gotchas

- The playlist is read again after each edit. Wait two seconds before a `drag`, or the app says that it changed.
- The stand-in does what Spotify's documentation says. That Spotify does the same isn't proved here.
- `undo_tests.blood` has the orders that a script can't hit: answers that are lost, refused or late, and random edits.
