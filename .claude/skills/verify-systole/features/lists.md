# Lists, pages and text size

The titles above a list sort it, a filter finds songs in it, keys and the side of a mouse go through pages, and the text can be larger.

## Sub-features

- `lists-sort`: Title, Artist and Length sort. Liked songs and Spotify playlists also have Album and Added. A second click turns the order round, a third gives the list its own back.
- `lists-find`: Option-Command-F goes to the filter. The arrows and Return go to the songs, Escape clears it, and a second Escape leaves it.
- `lists-pages`: Option-Command-Left and Right, the side buttons of a mouse and **View > Back** and **Forward**.
- `lists-text`: Command-Plus, Command-Minus and Command-0, kept for the next launch.

## Driving it with verify.py

- **Sort and find.** `$v drive lists-sort < $j/lists-sort.txt`.
- **Keys and pages.** `$v drive lists-keys < $j/lists-keys.txt`. `key ⌥⌘F` is a key, `keys boats` types, `side 3` and `side 4` are the buttons of a mouse.
- **Text after a relaunch.** `$v drive lists-keys-2 --home lists-keys < $j/lists-keys-2.txt`.
- **Album and Added.** `$v demo likes` takes a picture of them with invented songs.

## Gotchas

- The filter looks at artists too, and inside words: "bo" is also in "Harbour".
- The order of a list lasts until you leave it. Back and forward bring it back, a relaunch doesn't.
- Nobody is signed in here, so sorting by Album and Added is proved in `columns_tests.blood`.
