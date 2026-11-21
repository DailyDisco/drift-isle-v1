# Quality audit brief

Status: ready to execute as one read-only goal. This document is the brief; the goal text points here.

## Objective

Produce one ranked, evidence-backed improvement plan for the whole game, weighted toward physics, controls and UI/UX, plus the first-session and store blockers that decide whether it can reach players. This goal audits. It does not fix.

No audit can guarantee virality or revenue. It can measure and fix the parts you control: first-minute clarity, clip quality, performance and store readiness. Revenue still depends on publishing, positioning and marketing.

## Non-goals

- No gameplay, art, UI, settings or save-format changes.
- No publishing, store submission, spending, accounts or purchases.
- No `pm clear` in the audit probes. The preflight gate runs one with a save rescue; take your own copy and md5 first, and verify the restore. Never leave `save_player.json` changed.
- The only save writes are `--fresh --lane audit`; the player's save is never opened as a test lane.
- Do not redo the harbour art pass; its before/after evidence is committed at `2d49938`.
- Do not try to find all 125 discoveries. Coverage means every region and every system is exercised, not completion.

## Read first

- `docs/STATUS.md`: systems, dev switches, known gaps.
- `docs/PLAY-LISTING.md`: store state and the signing blocker.
- `docs/ART-DIRECTION.md`: visual target; not the audit scope.
- `scripts/harbor_pass.sh`: save-safe device pattern (device state, disposable lane, md5, restore).
- `docs/AGENT-RULES.md`.

## Preflight

Run `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` before any audit probe. Record the check count, PASS count, EXIT code and log path in the audit. If it exits non-zero, stop and report the failure; do not audit an unverified build. The harbour art commit did not re-run this gate, so this is the first proof the audit is measuring the shipped build.

The gate runs `pm clear` and restores the profile save itself. Before it starts, pull `files/save_player.json` to `build/save-vault/audit-pre.json` and record its md5. After the gate, confirm the restored save's md5 matches. If the restore fails, stop and put the copy back. If you are not willing to accept that path, skip the gate, mark the build unverified, and stop.

## Coverage

Five regions: Drift Isle, Greydown Moor, Wren Hollow, Lantern Lake, Old Peak. Ten residents. Four abilities: climb, glide, swim with snorkel, lantern.

1. Continuous session: a fresh save in a disposable lane, normal touch only, at least 15 minutes from spawn. Record 2-3 minute 720p segments at 4 Mbps, or a single 720p/4 Mbps run only if the result is under 200 MB; the engine log is the continuous record. Note time to first discovery, time to first resident conversation, and every moment of confusion or friction. Do not create a 15 minute full-bitrate capture: the harbour clip is about 50 MB for 40 seconds, so the full run would be about 1.1 GB.
2. Coverage pass: the other four regions and the four abilities using the dev switches. A region counts as covered when it has a live frame, a 10 s clip, a `PERF` sample and at least one interaction or discovery.
3. Store pass: cold start, first frame, icon and listing screenshots, without changing the build.

Dev switches that exist: `--fresh --lane audit`, `--hour`, `--at x,z`, `--face x,z`, `--npc N`, `--talk`, `--meetall`, `--journal`, `--demo --abilities`, `--deep`, `--survey 100`, `--aerial`, `--shot`. Region centers are in `Island.REGIONS`. Always use `--fresh --lane audit` and the save-safe pattern; the player's save is not a test lane.

## Evidence

Write under `docs/evidence/audit/`:

- `session/`: at most three short 720p segments, the engine log, timestamps for first discovery and first conversation. Never commit the full run.
- `regions/<id>/`: frame, 10 s clip, `fps.csv` parsed from `PERF` lines.
- `controls/`: short clips for walk/run/stop, jump, climb entry and exit, glide, swim entry and exit, camera drag, talk.
- `ui/`: frames for HUD, journal, atlas, settings, dialogue, discovery toast.
- `store/`: first frame, icon, store screenshots, cold-start log.

Name files by probe. Record device state at the start: `low_power`, battery, charging, `wm size`. Keep the player save md5 before and after and leave the device on the same build it started on.

## Probes

### Controls

- Touch to movement: frames from touch to visible motion at 60 fps; top speed; stop distance; camera settle time.
- Joystick deadzone, radius, handedness; thumb occlusion; button reach; accidental taps; one tap never skips a dialogue line.
- Jump: airtime, coyote time and input buffer from code, jump on slopes, jump while running.
- Climb: entry reliability on a steep face, ledge pull-up, stamina drop, exit.
- Glide: activation window, fall rate, forward drift, landing.
- Swim: waist-deep rule, snorkel, deep-water entry and exit, shore push-back.
- Talk: range, tap target, advance, journal update, relaunch restore.
- Save: autosave feedback, relaunch restore, player save untouched.

### Physics

- Slope and step snags, terrain and prop collision, dock and boat, water edge, region edge.
- Camera wall pullback, clipping through terrain or foliage, auto-level.
- Fall behavior, no death, stamina edges.

### UI/UX

- First 60 seconds: what the player sees, knows and can tap without help.
- HUD: contrast, size, safe areas, overlap, text at 1280x720.
- Journal and atlas: open, scroll, close, back, region clarity, fog-of-war legibility.
- Settings: discoverability, effect, persistence, reset.
- Feedback: discovery toast, chime, save state, load state.
- Phone aspect: only if `wm size 2400x1080` can be restored and verified in a trap; otherwise record that it is untested.

### Performance and product

- Per-region fps (min, median), draw calls, primitives, VRAM, cold start, install size.
- Store blockers: debug signing, missing release keystore, no Play Console account, closed-test requirement.
- Monetization options: premium, free demo plus unlock, ads, IAP. Recommend one with tradeoffs. Do not implement.
- Shareability: the three moments most likely to be clipped, and what blocks a clean capture.

## Deliverable

`docs/QUALITY-AUDIT.md`:

1. Verdict in one paragraph: is the first five minutes good enough to retain a new player, and what is the single biggest blocker?
2. Ranked table of at least 12 issues: rank, area, issue, evidence path, player impact, severity, effort S/M/L, fix sketch, verification.
3. Measured baselines for controls, physics, UI and performance.
4. Store and money readiness: exact human blockers and a monetization recommendation.
5. Next goal: the top three fixes in implementation order.
6. Evidence index.

Commit the brief and the audit with the evidence. Do not change game code.

## Stop rules

- Stop after the audit and evidence are ready. Do not implement fixes.
- Stop if the tablet is unavailable.
- Stop after two failed attempts at the same probe.
- Budget: 20 continuation turns or 90 minutes, whichever comes first.
