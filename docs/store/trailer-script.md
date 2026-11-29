# Trailer script, 40 seconds

Shot on the tablet, captured with the existing scripts, no UI chrome except where noted. The
whole point is the first five minutes: arrive, meet someone, do one small thing.

| time | picture | text on screen | capture note |
|---|---|---|---|
| 0.0 to 3.0 | the title over the harbour at noon, gentle drift | Drift Isle | `--shot` after title, no HUD |
| 3.0 to 8.0 | spawn, walk down to the dock, boat bobbing, lighthouse unlit above | a small island, at walking pace | fixed walk, no cuts |
| 8.0 to 13.0 | the first discovery: a bottle in the grass, its line in the journal | 125 small things to find | discovery toast, then journal page |
| 13.0 to 19.0 | Maren at the harbour, dialogue, her line about the lamp | fourteen islanders | dialogue panel at gameplay scale |
| 19.0 to 25.0 | the soup pot: pick, stir, ladle, steam | one ritual a day | ritual panel, three taps |
| 25.0 to 30.0 | dusk over the lake, stars coming up on the peak | five regions, a full day in eight minutes | two short pans, no speed-up |
| 30.0 to 36.0 | the keepsake shelf, provenance lines readable, a letter on the step | the island remembers | shelf inspect close-up |
| 36.0 to 40.0 | the gull following along the shore, then the game name card | Drift Isle: out now | end card with the name only |

## Rules

- No cutscene voice, no music sting that is not in the game. Use the shipped day and dusk music.
- No speed ramps; the pace is the pitch.
- One capture per beat, at 60 fps where possible, from the shipping build with the parchment
  HUD.
- Keep the on-screen text to eight words or fewer per card, and never over the HUD.

## Capture

1. Frames and short clips come from `scripts/board_shots.sh` and the gate's capture legs; the
   tablet is the source, not the desktop.
2. Record at native tablet resolution, crop nothing, and keep the game's own camera movement.
3. Store raw takes under `build/trailer/` and only the cut under `docs/store/`.
