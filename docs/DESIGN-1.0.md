# Drift Isle 1.0: design bar

Status: the experience the roadmap builds. Execution order and acceptance live in
`docs/ROADMAP-1.0.md`; this file is what the game is supposed to feel like, so a content or
art decision has a tie-breaker that is not taste.

## One line

A quiet island where you arrive as a visitor and leave, eventually, as a regular.

## Core fantasy

Not saving the island. Not becoming the best at anything. Being expected somewhere.

The player is not a hero, a chosen one, or a shopkeeper. They are a person who keeps showing
up, and the island slowly treats them as one of its own. Every system in 1.0 serves that
sentence or it is cut.

## Pillars

1. **Nothing can hurt you.** No combat, death, fail screen, timer, or energy meter that can
   stop you. Stamina gates a climb, never the game. Falling means walking back. Deep water
   means the island says why, not that you drowned.
2. **Every detour pays.** Anything that looks reachable is reachable, and the reward is a
   view, a creature, a line, a shortcut, or a note. Never a currency.
3. **The island keeps time without you.** Residents move, rituals become available, light
   changes. The world is not paused waiting for the player.
4. **People remember.** A resident's lines change by story step and by day. They reference
   what you did, not what you are.
5. **Small actions leave visible marks.** A keepsake on the shelf, a lit lamp, a bowl on the
   table, a line in the journal. The save file is an emotional record, not a score.
6. **The map is a by-product.** The atlas fills because you walked, not because filling it is
   the objective. Completion is a symptom of curiosity, never a checklist to clear.

## The day

Drift Isle's day is 480 seconds (8 real minutes), already implemented.

- **Morning.** Wake at the hut. The journal's "today" page says who is where and what is
  ready. No notification badges, no list of chores.
- **Day.** Pick a direction. Walk, climb, glide, swim, find, meet, help. One region at a time.
- **Dusk.** One ritual is available. It takes 60 to 90 seconds. It is the reason to be
  somewhere at a particular hour.
- **Night.** Return to the hut. The keepsake shelf has something new, or it does not. The
  journal writes the day down.
- **Tomorrow.** One thing is different: a line, a position, a bowl, a lamp, a note.

## Session shape

- 10 to 30 minutes. Resume at the exact spot, with the exact clock.
- No fail state, no energy, no streak, no daily-login reward. Missing a day costs nothing;
  the ritual waits.
- The first five minutes: one person, one place, one thing to do.
- The tenth hour: the journal reads like a record of a stay, not a checklist.

## Content map for 1.0

| Content | Target | State |
|---|---|---|
| Regions | 5 | exists |
| Discoverables | 125 hand-written | exists |
| Residents | 14: harbour 5, isle 1, moor 2, hollow 2, lake 2, peak 2 | 10 exist, moor and hollow empty |
| Daily rituals | 5: soup pot, peat fire, mill loaf, dusk count, observatory log | 0 exist |
| Abilities | 4: climb, glide, swim, lantern | exists |
| Ending | summit and aurora, then free roam | exists |
| Length | 3 to 4 hours to the ending, 8 to 10 to 100% | design target, not measured |

## The slice-of-life layer, and its boundary

What it is in 1.0:

- One daily action per region, reset at dawn, available again tomorrow. One action, one line
  of dialogue, one journal note, one persistent change in the world.
- Residents hold 2 to 3 positions by time of day, so the harbour at noon is not the harbour
  at dusk.
- Dialogue varies by story step and by a coarse day bucket, so a resident who has heard about
  your week does not repeat the first hello.
- The keepsake shelf in the hut fills as stories end. It is the emotional save file.
- The journal has a "today" page: who is around, which ritual is ready, what changed.

What it is not in 1.0:

- No farming, crafting trees, currency, shop, inventory management, seasons, marriage, sleep
  meter or relationship grind.
- No streak, no daily-login reward, no "come back in 4 hours" gate.
- No new regions. The five that exist get people first.

That boundary is deliberate. This is a cozy **exploration** game with a daily-life layer, not
a life sim. A full life-sim restructure (home routine, seasons, economy, activities) is a
different product and needs its own plan; it would also discard most of what the island
already does well.

## Tone rules

- Warm, specific, plain. No whimsy for its own sake, no irony, no grimness.
- Names sound like places and people, not brands. "Greydown Moor", "Pell the Soup-Keeper".
- Every line says one concrete thing. No lore dumps, no worldbuilding as exposition.
- Humour comes from character and specificity, not from jokes about being a game.
- No em dashes in player-facing text.
- The game never congratulates the player for playing. It notices them instead.

## Presentation bar

- Storybook low-poly, no outlines, no hard cel bands, one palette.
- The character reads at gameplay distance: face, hat or hair, scarf, boots, warm colours.
- Hero props are authored, not naked primitives. Trees are layered, rocks are beveled.
- The atlas is parchment and ink; the journal is paper; the HUD is small and quiet.
- Text contrast at least 4.5:1 day and night; touch targets at least 48 dp; text scale 1.3
  without clipping.

## Audio bar

- Ambience carries the island; music is a guest.
- Nothing loops audibly at the seam. Silence is allowed and used.
- Five buses (master, music, ambience, SFX, UI) and the player controls all of them.
- One cue per meaningful event. No reward jingles stacking on a discovery.
- Footsteps change by surface; the world sounds different at dusk.

## Onboarding

- No modal tutorial, no text wall, no arrow.
- The first frame shows one person and one unlit thing worth walking toward.
- First find under 60 seconds, first resident under 3 minutes, first ritual under 5.
- Hints are diegetic, one at a time, and fade on action.

## Accessibility

- Keep the existing five settings: text size, joystick size, handedness, reduced motion, 30 fps.
- Add colourblind-safe marker shapes (shape plus colour), captions for sounds that matter,
  hold-or-toggle run, and UI scale.
- Reduced motion covers camera and HUD animation.
- No timed inputs anywhere, in any mode.

## Anti-goals

- No combat, death, fail screens, timers, energy, or stamina that can strand a player.
- No ads, IAP, accounts, network permission, analytics or crash SDK.
- No procedural filler content attributed to no one.
- No giant anime eyes, chibi proportions, neon, grimdark or photoreal.
- No fourth region before the five that exist have people and a reason to return.

## Definition of done (experience)

- A stranger can describe the game in one sentence after five minutes.
- After one day, the player can name three residents and what each is doing today.
- After ten hours, the journal reads like a record of a stay, not a list of collectibles.
- Nothing in the game punishes putting it down, and nothing guilts the player for coming back.

## How this file is used

- M11 writes `docs/SLICE-OF-LIFE.md` against this bar. If the spec contradicts this file,
  this file wins.
- M12 checks every resident and ritual against the tone rules and the boundary above.
- M8 and M10 check the presentation bar; M9 checks the audio bar; M13 checks onboarding.
- A proposed feature that serves none of the pillars is cut, whatever it costs to build.
