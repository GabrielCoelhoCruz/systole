---
name: empirical-research
description: Procedure to test a new Systole ask or idea cheaply, then build it, drop it or ask the owner. Load when a feature request, issue, suggestion or design idea arrives, or before asking the owner a question.
---

# Test the idea, then decide

## 1. Place it

Load `design-principles` and `project-goals`. Write three lines:

- the principle that decides it, and any principle it conflicts with
- the goal it moves, and that goal's last number or state
- what the listener can do afterwards that they can't do now

Done when all three are filled in. If no goal moves, it closes no gap and it isn't a bug, the default is to drop it.

## 2. Say what would prove it wrong

Write one sentence: "This is a bad idea if ___." Pick the riskiest assumption, usually one of these:

| Assumption | Cheapest check |
|---|---|
| Systole doesn't do it already | Search the code, then try it in the demo |
| Spotify's app does it this way | Do the same click in Spotify's app |
| A supported route allows it | Read the current documentation and the provider's current policy, see how other open players do it, then make one real request |
| Listeners miss it | Look for recent complaints; count them. If you can sample how often the gap occurs, set the number that would stop you first |
| It looks better | Change it on a branch and photograph the demo before and after |
| It stays light | Run `bench/bench.swift` before and after |
| The bug is real | Reproduce it in the running app |
| The contributor's fix works | Run the app before and after the change, with the same steps |

Done when the check has a result that would make you stop.

## 3. Run it

Start with the cheapest check and stop at the first one that settles the question. One dead route settles only that route.

- **Read the result back.** Spotify can accept a request and ignore it, as it does with private playlists.
- **Know what a stand-in proves.** A fake Spotify is right for failures and timing. Only a real account proves that
  Spotify allows something.
- **Isolate test copies.** Give them their own settings and sign-in, so they can't overwrite real settings or send a
  real token to a test server.
- **Protect the music.** Before a check that restarts the app or takes over playback, make sure nothing is playing.
  Afterwards, put back the queue, volume and settings, and delete test playlists.

Done when you can write what you did, what you saw, and what remains untested.

## 4. Decide

**Build it** when the check passed and every item is true:

- a principle settles it without a tie
- it can be undone with a revert
- it uses permissions and services Systole already has

Prove it in the running app, run the project's checks, and re-measure any goal it could move.

**Drop it** when the check failed, no supported route holds after a real look, or it is out of scope. Record the reason where
the next person will look: the issue, the README's list of limits, or your report when the idea came in a conversation. If a contributor suggested it, thank them.

**Ask the owner** in the cases below, also when the same thing fits "decide alone". Otherwise the decision is yours.

## When to decide alone

- Fixing a reproduced bug, including rare ones and wrong messages
- Closing a gap with Spotify or a rival player through a supported route
- The order of work, the technical approach, the tests and the cleanup
- Visual fixes that keep the layout, the red accents and the hearts
- Answering an outside issue with thanks and the result
- Every step you can do yourself

## When to ask

- The name, the icon, or a redesign that changes how the app feels
- Removing something listeners already use
- Anything a provider's current policy may not allow. What Systole already has stays as it is until the owner decides
- A new permission, a new service that receives data, a legal agreement, or a cost
- Merging code from outside the project: test it first and bring the result
- A public post, a release, or a submission to another project
- A new platform, or anything listed as out of scope
- Two principles that conflict with no precedent, or a missing target that would change the answer

Finish every check you can before asking. Then send one question with:

1. what you found, including what is untested
2. two or three options, your recommendation first, and what each one makes happen
3. for anything visible, real before and after pictures of the app
