---
name: design-principles
description: Principles that settle Systole decisions, with their order when two conflict. Load before choosing what to build, how a screen looks or behaves, which technology or API to use, or how to treat a contributor's issue or pull request.
---

# Systole's design principles

Name the principle that decides, then act on it. When two conflict, the lower number wins.

## 1. Use the official route

Spotify features go through Soloist and the Web API, and the listener's account and history stay protected.

- Decides between: an official route that does less, and a private API or workaround that does more.
- In practice: "Spotify's tools don't offer it" starts a search, it doesn't end one. Try what Soloist accepts, what macOS
  offers and what the listener's own account shows. The work it takes is no reason to stop. Only when no supported route
  holds, say so in the README and offer the nearest thing. Anything new that sends data out starts off and is explained there.

## 2. Build it in Blood

The app is Blood calling Apple's frameworks directly. The launch film and its artwork are Blood too.

- Decides between: writing the piece in Blood, and adopting a ready-made app, library or web view in another language.
- In practice: a good project in another language is a reference for the approach. Soloist is the accepted
  exception, because it is Spotify's own player. Small build and measuring scripts may use other tools.

## 3. Make it work before making more

What is already shipped gets proven in the running app, and known bugs get fixed, before new features start.

- Decides between: testing or repairing what exists, and starting the next thing.
- In practice: fix the whole list of known bugs, including rare ones and misleading messages. A message claims
  success only after the action is confirmed. Review several fixes together as well as one by one.

## 4. Let people switch without losing anything

Someone who leaves Spotify's app for Systole keeps what they did there. After that, add what Spotify lacks.

- Decides between: closing a gap with Spotify, and inventing something new. The gap comes first.
- In practice: rank gaps by how often a listener meets them. Finish an area once you open it: a full artist
  catalogue rather than the first ten albums. Additions answer a real complaint, such as shuffle repeating songs.

## 5. Behave the way a Spotify listener expects

Layout, controls and what a click does follow Spotify's desktop app.

- Decides between: the familiar behaviour, and a more original or theoretically cleaner one.
- In practice: check what Spotify does with the same click, then match it. Apply outside design rules where they
  help, and keep the familiar elements they would remove. Use Apple's fonts and icons.

## 6. Look like Systole

The name, the icon, the black and red, the heartbeat and the invented artwork all come from blood and pulse. They are settled:
a rival, a name clash or a relaunch is no reason to change them.

- Decides between: a themed choice with a reason behind it, and a generic music-app one.
- In practice: principle 5 sets where things are and what they do; this one sets how they feel. Red accents, the red
  Play button and hearts stay through redesigns. Demo and launch material uses blood-themed covers and invented music.

## 7. Start from the best example and beat it

Before building, designing or launching, find the strongest recent work of that kind, rival players included, and set the bar there.

- Decides between: shipping a first version that is fine, and redoing it to match the best in the Blood community.
- In practice: look at several references, say what makes each work, then make something original. Compare them
  side by side before showing it. When a rival has something listeners like and Systole lacks, close the gap and do it better,
  with our own code and art. Put the work in the app: launch films and posts are remade when the owner asks.

## 8. Stay light, and show the numbers

Systole's case against Spotify's app is memory, disk, launch time and CPU, measured the same way for both.

- Decides between: a lighter way and a heavier way to get the same result; a measured claim and an impression.
- In practice: go on making it lighter after the comparison is won, before refreshing its numbers. Re-measure when a
  change could move a published number. Publish the conditions and the unflattering readings with it.

## 9. Welcome contributors

The project is public, and an outside report is treated as a gift.

- Decides between: a quick close, and a tested, thankful answer.
- In practice: test a contributor's change in the real app before and after. Credit them, thank them with
  specifics, and fix what they reported. Keep the demo usable without a Spotify account.

## Conflicts that come up

| Conflict | Outcome |
|---|---|
| A listener wants it, only a private route is known | 4 starts the search, 1 limits it: look for a supported route, then document |
| A rival has it, Systole lacks it | 7: build it, unless 1 forbids it |
| A download could go out, known problems are open | 3: fix first; the owner says when it goes out |
| A new feature is ready to start, a shipped one is untested | 3 over 4: test first |
| A design rule removes something Spotify users recognise | 5 over the rule: keep it |
| A gap with Spotify costs memory or CPU | No precedent. Measure it. If it would break a published claim, ask the owner |
