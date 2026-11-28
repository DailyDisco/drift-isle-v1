# Drift Isle: slice of life (M11)

The genre decision (roadmap D6, `docs/DESIGN-1.0.md` "The slice-of-life layer, and its
boundary"). This page is the contract for the ritual framework and the harbour ritual. It is
specific enough to implement the other four rituals from without new questions.

## Grammar (one grammar, every ritual)

A ritual is one repeatable thing, not a quest:

- **One daily action** in one place, done in under a minute, requiring no gear and no
  carried item.
- **One line of dialogue**: whoever tends the place says one line about today.
- **One journal note** on the journal's "Today on the island" page.
- **One persistent object in the world** that is only there because you did it today.
- **Resets at in-game dawn** (the day rollover in `world._update_daylight`, the same
  counter the clock and HUD use; never the device wall clock).
- **No currency, no timers, no fail, no buffs, no streak.** Missing a day costs nothing.
  A mistake inside a ritual resets the ritual; it never punishes the player.

### The three states, always

| State | Condition | What the player sees |
|---|---|---|
| `available` | never done, or `last_day != day` | the place looks ready to be tended; the prompt button offers it |
| `done_today` | `last_day == day` | the persistent object of today is in place; the prompt offers only a look; the place starts again at dawn |
| `done_before` | `count > 0` (orthogonal flag, not a fourth state) | the tending place shows signs of habit (worn marks); a **skip** shortcut exists so a repeat day is one press, not a repetition of the lesson |

### What persists and what resets

- **Persists** (save key `rituals`, additive, schema 1 unchanged):
  `rituals: {id: {"last_day": int, "count": int}}`. The count is a warm total ("how many
  soups shared"), never a score; the journal shows it.
- **Resets** (derived, never stored): availability. `can_do(id) == (last_day != day)`.
- **The day boundary is the clock's.** `day` is saved and increments once, at the dawn
  wrap of `world_time`. Because availability compares stored `last_day` to the *saved*
  `day`, reloading cannot repeat today's ritual: a relaunch on the same `day` loads the
  same `day`, and `done_today` reloads as `done_today`. Pausing freezes `world_time`,
  so it cannot roll a day either (M7's clock freeze).

## The five rituals (sketch; only the harbour ships in M11)

| Ritual | Region | One action | One object today | Who notices |
|---|---|---|---|---|
| **Soup pot** (M11) | harbour | choose, stir, ladle at Pell's pot | a bowl set by the pot, steam down, a warm glow | Pell |
| Peat fire | moor | stack and light the evening peat | a low burn and a warm stone bench by the tower | (M12 resident) |
| Mill loaf | hollow | pull the day's loaf from the mill oven | a loaf cooling on the mill sill | (M12 resident) |
| Dusk count | lake | count the lanterns lit at the shore from the jetty | the tally stone gains one chalk stroke | (M12 resident) |
| Observatory log | peak | write the night's weather in the log | the log lies open, ink wet, on the rail | (M12 resident) |

## The harbour ritual, in full: Pell's soup pot

Pell keeps the big pot by the harbour path (stands at his post; the pot stands a few steps
away on its own stone circle, so tending it never blocks his story).

**Entry.** Standing within 3.4 m of the pot and not in a conversation puts the prompt
button over the pot. The button label depends on state: `available` → "TEND"; `done_today`
→ "LOOK". No gear, any hour, from the first minute of the game.

**Available: three steps, borrowed from Coffee Talk's brewing shape, not its ingredients.**

1. **Choose.** A chalk mark on the lid names one of three ingredients (kelp, potato, eel).
   The right answer is deterministic: `day % 3` indexes the list, so today's soup is a
   fact of the day, not a random quiz, and two runs of the same day agree. Three buttons;
   press the one the chalk asks for.
2. **Stir.** A STIR button; three presses. The pot turns a shade warmer each press.
3. **Ladle.** A LADLE button finishes: the bowl appears by the pot, the steam settles,
   Pell says today's line, the toast fires, the journal note lands, `count += 1`,
   `last_day = day`, autosave.

**Mistake resets, never punishes.** A wrong ingredient tips the pot back: the phase
returns to step 1, the chalk mark is still there, nothing is lost, a line says so ("Wrong
for today. Pell tips the pot back in and starts again."). Mistakes are not counted
anywhere and produce no state change at all.

**Skip unlocks after the first time.** Once `count > 0` (you have learned the pot), an
open `available` panel also offers "Do today's soup in one go": one press runs all three
steps. The three-step path stays available forever; skip is the courtesy, not the gate.

**Done today.** The panel reads "Today's soup is already shared. Pell will start again
tomorrow." The bowl and the warm glow stay until the dawn rollover, then the pot returns
to `available` (the bowl node hides; `last_day` stays in the save as history).

**Journal.** "Today on the island" sits at the top of the journal: each ritual in a state
line, plus the total ("Soups shared: N"). When the pot is done today, the journal note is
the done line ("Pell nods. The harbour smells of dinner.").

**Log lines** (the device gate's hooks; one line per observable event):

```
RITUAL harbor_soup state=<available|done_today> day=<N> count=<N>   # at boot
RITUAL open state=<available|done_today> want=<kelp|potato|eel> skip=<0|1> day=<N> count=<N>
RITUAL pick ok=<0|1> want=<kelp|potato|eel> got=<...>
RITUAL mistake -> reset phase=choose day=<N>
RITUAL stir n=<1..3>
RITUAL done id=harbor_soup day=<N> count=<N> journal=1
RITUAL skip day=<N> count=<N>
RITUAL panel closed
RITUAL dawn day=<N> available=harbor_soup
RITPROP bowl=<0|1> glow=<0|1> worn=<0|1> day=<N>        # world objects, at boot/finish/dawn
RITPROMPT tend=<x>,<y> state=<s> day=<N> count=<N>     # real screen px, once per day+state
RITPANEL state=<s> <btn>=<x>,<y> ... close=<x>,<y>     # after two layout frames; every live button
JOURNALTODAY harbor_soup=<state> count=<N>             # journal Today page drew its row
AB ritwalk=1 stage=pot prompt=<x>,<y> verdict=prompt_visible
DAYJUMP day=<N> jumped=<N>
```

`scripts/verify_adhoc.sh` check [25] proves, on the tablet, on lane `m11r`: full pass on a
fresh day (`available` → done), same-day relaunch stays `done_today` with the count
persisting, a `--dayjump` to the next day reopens `available`, a wrong pick logs the
mistake-reset and the ritual is still doable that day, and skip completes a day in one
press. The player save is never touched: every probe runs `--lane m11r`.

## Deliberately not here

No schedules or resident positions, no other four rituals, no rewards beyond line/note/
object, no UI outside the existing HUD button, parchment panel and journal, no new save
file, no new schema version (`rituals` is an additive key; an older build drops it on its
next write, exactly like every other unknown key).