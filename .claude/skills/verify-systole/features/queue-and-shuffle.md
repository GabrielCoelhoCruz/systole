# Queue and shuffle

A song you start brings the rest of its list along. Shuffle mixes what comes next, and turning it off brings the first order back, also after a relaunch.

## Sub-features

- `queue-fill` queues the whole list with the song you picked.
- `queue-next` goes on by itself when a song ends.
- `shuffle-on` mixes the songs behind the one that plays.
- `shuffle-off` brings the first order back and keeps the song.
- `queue-relaunch` has the same queue, place and first order at the next launch.

## How to get to it (user POV)

- Choose **Queue** in the sidebar, or look under **Up next** on the right.
- Shuffle is in the player at the bottom and in the mini player. The **Shuffle** beside a list's title starts that list mixed, which is something else.

## Driving it with verify.py

Preconditions: none beyond the baseline. The second script needs the home of the first.

- **Mix and relaunch.** `$v drive queue-1 < $j/queue-1.txt`, then `$v drive queue-2 --home queue-1 < $j/queue-2.txt`. The second one shows the mixed queue as it was, turns shuffle off, and wants the first order.
- **End of a song.** `$v drive end-of-song < $j/end-of-song.txt`. After Short One, `7` plays, and `queue.plist` has `index` 1.

## Gotchas

- On a list or the queue, `press Shuffle` is the one beside the title. The player's is `press Shuffle #2`.
- Mixing leaves the songs before the current one alone. With three songs behind it, one mix in six changes nothing, and `differs first` fails. Run it again.
- `queue-2` without `--home` starts with an empty queue and fails.
