---
name: verify-account-orders
description: "Formal check that a like in Systole always goes to the Spotify account that made it, in every order of sign-ins, sign-outs, token renewals and answers. Use when a change touches the sign-in, tokens, waiting questions or changes, or the undo of a like: undo, undo_like, forget_undo, token_arrived, part_with_token, last_changes, forget_questions, signed_out, drop_token, store_token, ask_token, ask_spotify, miss_waiting, change, never_sent, end_change, did, on_done, ask_net, send_copy or end_question."
---

# Every order of accounts and answers

**The promise:** a like is sent to Spotify only with a token of the account that made it.
**The harm:** a song you like lands in somebody else's library, or theirs in yours. It happened: see #81.

A token lasts an hour. A like made after that waits for a new one, and meanwhile you can sign out, somebody else can sign in, and Spotify can answer in any order. Tests written by hand cover the orders somebody thought of. This one tries them all.

## Run

```sh
.claude/skills/verify-account-orders/check.sh          # seconds
.claude/skills/verify-account-orders/check.sh wide     # under a minute
.claude/skills/verify-account-orders/check.sh mutants  # about a minute
```

It needs Blood 0.0.25 and nothing else. It works in copies in a temporary folder, never in your checkout. `blood test` doesn't include it. GitHub runs the first form for every pull request.

- After every change to the code in the table below: the first, and `wide` before you merge.
- After a change to `account_orders.blood`, `check.sh`, or code that a mutant swaps: `mutants` too.

A pass says `339 states, 1238 paths` and `Every order keeps the promises.` Other numbers are fine when you changed what the app keeps. Far fewer mean that the search no longer gets where it did.

## What it does

`account_orders.blood` runs the app's own functions, not a model of them. A path is a list of steps: a like, an undo, the end of the token's hour, a sign-out, a yes in the browser, and a yes, a lost answer or a no to any open token request or like. A yes to a renewal comes with the sign-in or without one. Each path starts from a new app. When two paths leave the app in the same state, only the first goes on, so the search ends when there is no new state. Within the bounds that is every order, not a sample.

What people meant is written down before the app has a say: who signed in, and which song each like was for. Spotify's stand-in answers by what a request says. After every step the two are compared:

1. Each request that changes something is a like that somebody made, or the undo of one by who made it and asked for that: that song, with the token of that account, once. Every request that was made ready was really started. A like and its undo are never on their way together.
2. The app's sign-in, its token and the sign-in it keeps for the next launch are those of whoever is signed in, or nobody's.
3. No like ends without a yes from Spotify unless the app says something.
4. The app's list of open requests is right. It goes by that list when the account changes, and then stops waiting for whatever it asked for the account that left.
5. Nothing waits for a token that nobody asked for, and the app knows whether one is on its way and how many likes have no answer.

One step here is one step in the app: all of this code runs on the main thread, and an answer is handled whole before the next (`new_session` in `net.blood` uses the main queue).

The keychain is a stand-in too. In the copy, the three calls that change it lead to `vault_add`, `vault_update` and `vault_delete`. No real keychain is touched.

## Bounds

| Run | Accounts | Likes | Token ends | Other questions | Undos |
|---|---|---|---|---|---|
| plain | 2 | 1 | 1 | 0 | 1 |
| `wide` | 2 | 2 | 1 | 0 | 0 |
| `wide` | 3 | 1 | 2 | 0 | 0 |
| `wide` | 3 | 2 | 1 | 0 | 0 |
| `wide` | 2 | 1 | 2 | 1 | 0 |
| `wide` | 2 | 2 | 1 | 0 | 2 |

Sign-outs have no bound.

**Left out:**

- Redo, and undo of playlist edits; `undo_tests.blood` has tests for them.
- Changes other than a like of one song: unliking, many songs at once, follows, playlists. They go through the same functions, except a new playlist (`did made`) and a move (`did order`), which `last_changes` drops. `outage_tests.blood` has tests for the playlist.
- Answers to questions that change nothing. Those requests are made and stay open, and they count for what is the same state.
- A renewal that comes with another sign-in than before. The stand-in always gives the same one back.
- The second copy of a like after a silent server (`tick_net`), "too many requests" (429), other refusals than 400 for a token and 401 for a like, and real time.
- A failing keychain, and reading the sign-in at launch (`stored_token`).
- The browser and the local address it comes back to (`sign_in`, `tick_login`). The search starts at `ask_token`.
- Whether the hearts on screen are right, and whether the words the app says fit.

`state_now` lists what counts as the same state. If the app gets a new variable that decides about likes or tokens and it isn't in there, the search can skip an order without telling.

## When it fails

It prints the promise and the shortest way to break it:

```
BROKEN: Nobody is signed in, and the app still has a sign-in or a token.
  Account 1 is signed in
  -> the token's hour is over
  -> account 1 likes a song
  -> account 1 signs out
  -> Spotify answers the renewal for account 1: yes
```

Follow the steps in the code, in the table below.

- **A real bug** when each step can happen to a user and the code does what the path says. Fix the code. Write the path as a test of its own in `outage_tests.blood`, where `net_says` and `fake_net` do the same by hand.
- **An error in the check** when a step can't happen, or when the stand-in answers in a way Spotify doesn't. Fix `next_steps` or `spotify_answers`, and say in the PR why the step is impossible.

Never drop a promise or a step to make it pass. If you mean to change a promise, say so in the PR and change it here too.

`this is no longer once in …` means that code which `check.sh` swaps was edited. Update that `mutant` so it breaks the new code in the same way, or that line of `copy`.

A bug that the search let through belongs in `mutants` once the search catches it. Twelve of the twenty came from reviews that found gaps in earlier versions.

## What it covers

| Code | Step or promise |
|---|---|
| `spotify.blood`: `drop_token`, `signed_out`, `forget_questions`, `part_with_token` | an account signs out, or another one comes |
| `spotify.blood`: `ask_token`, `token_arrived`, `sign_in_failed`, `store_token` | sign-in, renewal, their answers, and what is kept |
| `spotify.blood`: `last_changes` | the late token of an account that left |
| `spotify.blood`: `ask_spotify`, `send_spotify`, `miss_waiting`, `miss` | waiting for a token, and going out with it |
| `library.blood`: `change`, `like_on_spotify`, `never_sent`, `end_change`, `did` | a like from its start to its end |
| `undo.blood`: `undo`, `undo_like`, `tick_undo`, `forget_undo` | an undo, now or once the like has its answer |
| `player.blood`: `on_done` | which answer goes where |
| `net.blood`: `ask_net`, `send_copy`, `it_counts`, `end_question` | what is open, and what no longer counts |

**In step with the code at:** `1bde459`

See what changed since:

```sh
git diff 1bde459 -- spotify.blood library.blood player.blood net.blood undo.blood
```

If the diff touches the functions above, read it before you trust a pass: is there a new step, a new variable for `state_now`, a new way for a change to go out? Update the check first. Move the commit in this file forward, in both places, only after you have confirmed that the check describes the code at the new one.
