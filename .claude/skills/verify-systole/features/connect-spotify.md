# Connect Spotify

A card leads through four steps: a key for Spotify's player, a Spotify app of your own, the sign-in, and picking Systole as a device. It takes the key and the Client ID from the clipboard.

## Sub-features

- `connect-steps` shows what is done, what is now and what is left, also after it was closed half finished.
- `connect-clipboard` takes a key or a Client ID that was copied after the page was opened, once the app is in front. Nothing else.
- `connect-uri` puts the redirect URI on the clipboard as the page for the app opens.
- `connect-cancelled` lets you try again right after a no in the browser.

## How to get to it (user POV)

- Choose **Connect Spotify…** at the bottom of the sidebar, or find it with ⌘K.

## Driving it with verify.py

Preconditions: `--spotify --new`, so that nothing is set up. Port 8989 must be free.

- **All of it.** `$v drive connect --spotify --new < $j/connect.txt`.
- **By hand.** `copy TEXT` copies, `away` and `back` go to the browser and return, `opened` and `clipboard` show the last page and what is copied, `agree` and `disagree` answer the sign-in, and `phone pair` picks Systole.

## Gotchas

- The browser is never opened, and the clipboard and the keychain are pretended. Those of this Mac aren't touched.
- The stand-in for Spotify's player has no signature of Spotify's, so that check is skipped here. The real pages, the real key and what macOS asks about the clipboard can't be proved here.
