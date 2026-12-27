---
name: verify-account-orders
description: "Formal check that a like or other change in Systole always goes to the Spotify account that made it, in every order of sign-ins, sign-outs, token renewals and answers. Use when a change touches the sign-in, tokens, waiting questions or changes: token_arrived, part_with_token, last_changes, forget_questions, signed_out, ask_token, ask_spotify, miss_waiting, change, never_sent, end_change, on_done, ask_net or end_question."
---

# Every order of accounts and answers

**The promise:** a like is sent to Spotify only with a token of the account that made it.
**The harm:** a song you like lands in somebody else's library, or theirs in yours. It happened: see #81.

A token lasts an hour. A like made after that waits for a new one, and meanwhile you can sign out, somebody else can sign in, and Spotify can answer in any order. Tests written by hand cover the orders somebody thought of. This one tries them all.

## Run

```sh
.claude/skills/verify-account-orders/check.sh          # seconds
.claude/skills/verify-account-orders/check.sh wide     # about a minute and a half
.claude/skills/verify-account-orders/check.sh mutants  # about half a minute
```

It needs only Blood 0.0.22. Run the first after every change to the code below; plain `blood test` runs it too. The first has only one like, to stay quick on a slow Mac. Run `wide` before you merge such a change, and `mutants` after you change `account_tests.blood` or the code that a mutant swaps.

A pass ends with `182 states, 474 paths` and `passed=1 failed=0`. Other numbers are fine when you changed what the app keeps. Far fewer mean that the search no longer gets where it did.

## What it does

`account_tests.blood` runs the app's own functions, not a model of them. A path is a list of steps: a like, the end of the token's hour, a sign-out, a yes in the browser, and a good answer, no answer or a refusal to any open request. Each path starts from a new app. When two paths leave the app in the same state, only the first goes on, so the search ends when there is no new state. Within the bounds that is every order, not a sample.

A stand-in for Spotify gives each token to the account that the app's own request names. After every step `broken_promise` checks:

1. Each like went out with the token of the account that made it.
2. No like was sent twice.
3. The app never has the token of an account that isn't signed in.
4. Nothing waits for a token that nobody asked for, and the app knows whether one is on its way.
5. Each like is waiting, with Spotify, or ended. None is lost without a word or counted after its end.

One step here is one step in the app: all of this code runs on the main thread, and an answer is handled whole before the next (`new_session` in `net.blood` uses the main queue).

## Bounds

| Run | Accounts | Likes | Token ends | Other questions |
|---|---|---|---|---|
| plain | 2 | 1 | 1 | 0 |
| `wide` | 2 | 2 | 1 | 0 |
| `wide` | 3 | 2 | 1 | 0 |
| `wide` | 2 | 2 | 2 | 0 |
| `wide` | 2 | 2 | 1 | 1 |

Sign-outs have no bound.

**Left out:**

- The keychain. The stand-in gives no new refresh token, and the test puts the account in place itself. So `store_token` and what a first sign-in loads (`load_rail`, `load_saved`) don't run.
- Changes other than likes. They take the same way, except a new playlist (`did made`) and a move (`did order`), which `last_changes` drops. `outage_tests.blood` has tests for the playlist.
- The second copy of a like after a silent server (`tick_net`). It reuses the first request, token included.
- "Too many requests" (429), real time, and Spotify itself.
- Whether the hearts on screen are right.

`state_of_account` lists what counts as the same state. If the app gets a new variable that decides about changes or tokens and it isn't in there, the search can skip an order without telling.

## When it fails

It prints the promise and the shortest way to break it:

```
BROKEN: The app has the token of an account that isn't signed in.
  Account 1 is signed in
  -> the token's hour is over
  -> account 1 likes a song
  -> account 1 signs out
  -> Spotify answers the token of account 1 (renewal): yes
```

Follow the steps in the code, in the table below.

- **A real bug** when each step can happen to a user and the code does what the path says. Fix the code. Write the path as a test of its own in `outage_tests.blood`, where `net_says` and `fake_net` do the same by hand.
- **An error in the check** when a step can't happen, or when the stand-in answers in a way Spotify doesn't. Fix `next_steps` or `answer_step`, and say in the PR why the step is impossible.

Never drop a promise or a step to make it pass. If you mean to change a promise, say so in the PR and change it here too.

`mutant …: its code is no longer once in …` means the code that a mutant breaks was edited. Update that `mutant` in `check.sh` so it breaks the new code in the same way.

## What it covers

| Code | Step or promise |
|---|---|
| `spotify.blood`: `signed_out`, `forget_questions`, `part_with_token` | account signs out, or another one comes |
| `spotify.blood`: `ask_token`, `token_arrived`, `sign_in_failed` | sign-in, renewal and their answers |
| `spotify.blood`: `last_changes` | the late token of an account that left |
| `spotify.blood`: `ask_spotify`, `send_spotify`, `miss_waiting`, `miss` | waiting for a token, and going out with it |
| `library.blood`: `change`, `like_on_spotify`, `never_sent`, `end_change`, `did` | a like from its start to its end |
| `player.blood`: `on_done` | which answer goes where |
| `net.blood`: `ask_net`, `it_counts`, `end_question` | what is open, and what no longer counts |

**In step with the code at:** `9895b65`

See what changed since:

```sh
git diff 9895b65 -- spotify.blood library.blood player.blood net.blood
```

If the diff touches the functions above, read it before you trust a pass: is there a new step, a new variable for `state_of_account`, a new way for a change to go out? Update the check first. Move the commit in this file forward, in both places, only after you have confirmed that the check describes the code at the new one.
