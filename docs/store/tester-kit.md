# Tester kit: closed test

## What the test is for

Twelve testers, fourteen days, one question: can a stranger who has never seen the game find
something to do in the first five minutes, and want to keep going?

The 14-day closed test is also a Play requirement before production access, so the clock starts
when the build is live in the track, not when it is uploaded.

## How testers join (owner does this part)

1. Closed testing, create track, upload the signed AAB, add the 12 testers by email or by a
   Google Group.
2. Send them the opt-in link Play gives you for that track.
3. Tell them: keep it installed for the two weeks, and update when you push a new build.

## What testers do (send this verbatim)

1. Install from the opt-in link. It is a tablet-first game but works on phones.
2. Play at least twice: once for fifteen minutes, once for a shorter visit on another day.
3. In the first two minutes, notice whether you know what to do. Write down the first thing
   that confused you, if anything.
4. Try: walking off the beach, talking to Maren at the harbour, opening the journal, and
   tending the soup pot. Say if any of those did not work.
5. When you stop, close the app completely and open it again. Your progress should be exactly
   where you left it.
6. When you reach the unlock prompt, buy it once with the test card Play gives license testers
   (you are charged nothing), then close the game completely, reopen it, and check the content
   is still unlocked. If you have a second device or a fresh install, use "restore purchase"
   and check it comes back.
7. Send the answers below. A sentence each is plenty.

## Feedback template

```
Device and Android version:
1. First thing I understood without being told:
2. First thing that confused me:
3. Did the journal, the atlas and the pause menu all open? Any text cut off or overlapping?
4. After reopening, was your progress intact? Anything missing?
5. Would you play another session? Why or why not:
6. Did the unlock work, and did it survive a restart and a restore? Any confusion about the price or what it includes:
```

## What to watch in the answers

- If more than two testers cannot name what to do in the first two minutes, onboarding is
  still wrong even though the funnel numbers passed.
- If anyone reports a lost save or a save that went backwards, that is a P0 and the release
  stops. Ask for their device model and the exact steps.
- Overlapping or clipped text at a large system text size is a P1, not a polish note.
- "It runs hot" or "it stutters after a while" from a mid-range phone is expected and already
  documented; from the tablet it is a regression.

## During the test (owner)

- Push nothing but P0 and P1 fixes, each with a higher version code.
- Keep the tester list, the builds and the answers together; M16 triages them.
- Do not start the production rollout while the 14-day window is running.
