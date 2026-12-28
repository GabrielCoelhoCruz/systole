# Command menu and keys

⌘K finds every command, place and playlist by a few letters. Keys without ⌘ work in the main window while nobody types. `?` lists all of them. Both lists, the menu bar and the keys go by one table, `commands` in `keys.blood`.

## Sub-features

- `menu-open` opens the menu over the window with the focus in its field.
- `menu-find` narrows as you type: commands, places, playlists, and a search for music last.
- `menu-run` runs the lit row with Return, or the clicked one.
- `menu-close` closes with Escape, a click outside or ⌘K, and gives the focus back.
- `keys-play` seeks, changes the volume, mutes, shuffles and repeats.
- `keys-go` opens places, the queue, lyrics and the search.
- `keys-typing` leaves every key to the words while somebody types.
- `keys-list` shows all keys.

## How to get to it (user POV)

- Press ⌘K, or choose **View > Command menu**. For the keys press `?`, or choose **Help > All keys**.

## Driving it with verify.py

Preconditions: `--spotify` for the menu, as it needs playlists.

- **The menu.** `$v drive command-menu --spotify < $j/command-menu.txt`.
- **The keys.** `$v drive keys < $j/keys.txt`.
- **By hand.** `key ⌘K`, `keys vol`, `key ↓`, `key Return`. `focus` says what has the keyboard and what is typed there.

## Gotchas

- The copy is never in front, so AppKit turns its menu bar off. `drive.m` looks up a key with ⌘ in the menu bar itself, asks the app whether the line works, and runs it. Everything else goes through AppKit.
- `click` sends the mouse's down and up, and AppKit finds what is under it. A list only takes it in a window that counts as in front, so the copy says it is during a click.
- That VoiceOver speaks the lit row isn't covered. `focus` proves the name of the field.
