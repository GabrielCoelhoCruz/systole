---
name: project-goals
description: Systole's goals, with the measure, last number and target for each, plus what is out of scope. Load when ranking work, judging whether a change helped, reporting progress, or checking whether an idea is in scope.
---

# Systole's goals

**Whole project:** a Spotify Premium listener on a Mac can use Systole in place of Spotify's app, lose nothing that a
supported route allows, use far less of the machine, and pick it over any other native player.

Measure again before you quote a number, and update it here in the change that moves it. A **working target** is one agents
aim for until the owner changes it. **Owner to set** means report the number and leave the target open.

## Nothing lost by switching

- **Measure:** things Spotify's Mac app does, that a supported route allows, and Systole lacks.
- **How:** Spotify's current app and developer documentation against Systole's code; confirm each on a real account.
- **Last (28 December 2026):** radio and Spotify's own mixes are the largest gap being looked at, not proven on a real account.
- **Target:** owner to set.

## Better than the other native players

- **Measure:** rows of the README's "Systole and Bloodify" table where Systole is behind.
- **How:** build both from source, same Mac, same window, no account. The method is in `bench/2026-12-28.md`.
- **Last (28 December 2026):** behind on start time, ready-made download, sign-in steps, undo, command menu, song radio and
  visuals people write themselves.
- **Target:** clearly better in the first five minutes. Which rows may stay behind: owner to set.

## Light

`bench/bench.swift`, apps in turns, middle of seven or more. Write down the Mac's load: starts at different loads don't compare.

| Measure | Last | Against | Working target |
|---|---|---|---|
| Memory, signed in, Home just opened | 101 MB (24 Dec) | Spotify 951 MB | no higher |
| Memory, no account, window open | 42 MB (28 Dec) | Bloodify 51 MB | stay below it |
| App on disk, without Soloist | 1.2 MB (28 Dec) | Bloodify 7.2 MB | stay below it |
| Start to first window | 727 ms at load 13 to 19 (28 Dec) | Bloodify 600 ms at load 53 to 67 | under 200 ms on a quiet Mac |

An empty AppKit window took about 470 ms at a load of 27 to 64, so test the start target on a quiet Mac before working on it.

## Playback that keeps going

- **Measure and how:** on a real account: next song, past the end of the queue, an episode, a whole playlist, switching devices.
  With the stand-in: the journeys of `verify-systole`.
- **Last:** all worked on a real account on 24 December 2026. **Target:** all, on each version given to people.

## Library changes that are safe and true

- **Measure:** changes proven on a real account, and known cases where Systole says something untrue.
- **How:** a test playlist; then make each request fail, time out, and lose the player midway, and read the message.
  `verify-account-orders` checks the order of accounts and answers.
- **Last:** dragging songs into a new order and changing a cover are proven only against a stand-in.
- **Target:** no known untrue message, and nobody's playlist damaged.

## Private

- **Measure:** addresses the code contacts that the README's "What leaves this Mac" doesn't explain. **Target:** none.

## Open to others

- **Measure:** outside issues and pull requests without an answer. **Target:** none, each answered with thanks.
- **Stars and downloads:** owner to set. There is no ready-made download; when to publish one is the owner's call.

## Out of scope

- Spotify's private APIs, downloading songs, getting around Premium, a web view, Swift in the app, and C beyond what macOS's
  sound threads need.
- Other systems than macOS 15 or newer on Apple Silicon. A port is the owner's decision.
- What Spotify's public tools leave out is **not** out of scope by itself. The README's "What it can't do" lists what no
  supported route was found for. Look again when somebody asks: the equalizer was on that list until macOS's own sound capture made it possible.
