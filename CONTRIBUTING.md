# Contributing

Thanks for wanting to help. Bugs, ideas and code are all welcome, and you don't need an invite.

## Report a bug or suggest something

[Open an issue](https://github.com/GabrielCoelhoCruz/systole/issues/new/choose). Never paste your Soloist key, and check
screenshots for playlists or names you'd rather keep private.

If it could put someone's sign-in or key at risk, [report it in private](SECURITY.md) instead.

## Change the code

You need an Apple Silicon Mac with macOS 15 or newer, [Blood](https://blood-lang.org) 0.0.26 and Apple's command line tools.
You don't need Spotify: the demo runs with invented music and no network.

1. Fork the repository, clone your fork and make a branch.
2. Build it and open the demo:

   ```sh
   ./build.sh && Systole.app/Contents/MacOS/systole --demo home
   ```

   The other scenes are `forgotten`, `likes`, `artist`, `podcasts`, `top`, `tiny`, the menu bar player, and the
   visualizer's `flow`, `heart`, `groove`, `veins` and `ridges`.
3. Make your change. [How it works](README.md#how-it-works) says which file does what.
4. Run the checks. All three should pass:

   ```sh
   blood check && blood lint && blood test
   ```

   The film is a package of its own, so run them inside `film/` too if you changed it.
5. Open a pull request that says what changed and why. For anything you can see, add a picture from before and one from after.

For something large, open an issue first so we can agree on the direction.

## What fits

- Systole stays small and native: no web view, no Swift, and no C beyond what macOS's sound threads need (`ear.m`).
- It uses only Spotify's public tools: Soloist and the Web API. Changes that call Spotify's private APIs, download songs or
  get around Premium won't be merged. There is one exception and no second: the lyrics of Spotify's songs, which come from a private address after
  a sign-in of their own that is off by default. Nothing else may use that sign-in.
- A song from Spotify is never told to another lyrics library.
- What you listen to stays on your Mac. Anything new that sends data out needs to be off by default and explained in the README.
  One exception is on by default: Made for you asks Spotify's public oEmbed page for the name and cover of each mix, with no sign-in
  and no cookies.

Your contribution is shared under the project's [MIT license](LICENSE).
