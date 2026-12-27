# Mini player

A small player opens from the menu bar, with the song, the controls, a search field and the queue.

## Sub-features

- `mini-open` opens and closes it.
- `mini-control` plays, pauses and moves on.
- `mini-queue` lists the queue, with the current song marked.

## How to get to it (user POV)

- Click the heartbeat in the menu bar.
- Press Command-J, or choose **Playback > Mini player**.

## Driving it with verify.py

Preconditions: something plays, or it only says so.

- **All of it.** `$v drive mini-player < $j/mini-player.txt`.
- **Open.** `menu Mini player`, then `expect Open Systole`, which only the mini player has.
- **Pause.** `press Pause`, then `refuse "Pause"` and `expect "Play"`.
- **See it.** `shot open` shows the mini player, not the window, while it is open.

## Gotchas

- While it is open, every command sees and uses only the mini player. Close it with `menu Mini player` to go back to the window.
- The icon in the menu bar itself isn't clicked here, only its menu item.
