# Drift Isle: build status

Updated: 2026-11-30, M14d closed (sky and UI polish), gate exit 0, `Current milestone` moves to M15.

**M14d is CLOSED.** Rank 5 of `docs/GRAPHICS-1.0.md`, from the measured numbers in
`docs/UI-SPEC-M14d.md`. The thumb discs rose 96 -> 110 base px (96 was 41.7 dp on the tablet,
under the 48 dp floor), with the gaps reclaimed so the cluster grew only 16 px wide and the
bottom edge did not move; the first-use word row is now text-sized and pinned to the cluster's
right margin growing inward, which kills the recorded JUMP-pill clip at LARGE text; the
TALK/TEND/ACT prompt discs clear the cluster by 40 px and the word row by 20 px, so the old
`TEND`-on-`JOURNAL` overlap is gone; the clock/counter plate hides behind modals alongside the
minimap, discs and pills; cloud deck opacities moved into the spec band (0.82/0.52 ->
0.72/0.60), card shader, counts, heights and drift untouched, no post of any kind. Journal
prose wrap, the darker contour pen and cream-on-dark-`_btn` `NEXT` were already shipped by
M14c and are now measured rather than assumed. New instrument: `--hudfit` prints `HUDFIT rects=N
bad=M` plus one line per overlap or off-screen rect (`scripts/prim_ab.sh` arm `hudfit`) -
`bad=0` at default, LARGE, night, and on the tablet at both text sizes. Device batch (vault ->
build -> soak -> gate -> rank-5 frames -> vault re-check) exit 0: gate **182 PASS, 0 FAIL**,
`[16d]` passed every leg first run (the clipped-sheet hypothesis is dead), soak halves median
**60 / 60** with prims 159,780 / 137,004 and VRAM peak 201.2 MB, `JOURNALFIT ... over=0
hscroll=0` on the tablet, `save_player.json` md5 `487b6576...` unchanged and `VAULT INTACT`.
Contrast clears 4.5:1 on every sampled pair (`NEXT` 5.66 desktop / 5.03 tablet, worst text pair
4.65). 7 sidecar-matched before/after board pairs plus 6 tablet frames:
`docs/evidence/m14d/`, full proof `docs/evidence/m14d/acceptance.md`.

**M14c is CLOSED.** Ranks 3 and 4 of `docs/GRAPHICS-1.0.md`: the mill has a gabled roof with eaves,
framing, plinths, a warm window and a wheel on its pit (the first roof pass crossed above the ridge
in an X; `bb9dcae` makes each panel cover its own half-depth and closes the gable ends); the
lighthouse is tapered stonework with a course band and plinth; the dock is planked with pilings and
a curved-hull boat; the 14 residents have faces (two oval eyes, cheek tint), sculpted boots,
satchels and distinct wardrobe pieces, and the close-up rig now frames the face instead of the sky
above it. 13 sidecar-matched before/after board pairs (`docs/evidence/m14c/`, `frame-review.md`
records how the shifted before-set and one wrong-copy frame were caught and re-shot). Device gate
of record exit 0: **181 PASS, 0 FAIL** on the committed tree, after two gate-instrument fixes the
run itself exposed (`c072612`: cold-boot PERF poll; `[16d]` SPOTB flush fallback - assertions
unchanged, and all three previously-failing legs now pass three for three). Soak PASS both halves
(median 60 / 60, prims 190,790 / 191,916 <= 230k, VRAM 201.2 MB). Carried-save coordinate probe:
`FOOTPRINT player=(28.00, 5.45, -19.25) terrain=5.44 inside=none`; collision shapes and hero
anchors byte-identical to the before-tree. `save_player.json` md5 `487b6576...` unchanged across
all three batches, vault re-checked intact. Two acceptance lines transferred to M14d with their
before-frames (rank 5 journal/HUD items), as the roadmap split says. The art raised draw median
156 -> 239 and prims ~183k -> ~191k: M14d watches the frame contract. Full proof:
`docs/evidence/m14c/acceptance.md`.

**M14b is CLOSED with its gate carried to M14c; `Current milestone` moves to M14c.** Water and ground are implemented, boot clean and
measured. The 30-minute soak closes M14's open frame contract on the new art: half 1 fps median 60.0
(prims 182,714, VRAM 219.9 MB) and half 2 median 60 (prims 201,898, VRAM 219.9), against M14's 51 in
half 2 (`docs/evidence/m14b/soak/soak-report.txt`). The square water lattice is gone (visual crops plus a
3.4x drop in the far-sea periodic peak/median, 198.9 -> 58.8), foam is continuous, sea and sky separate
at noon, and the ground cover is meshes with one batched contact layer (`CONTACT discs=1692 draws=1`).
One acceptance item is open: the device gate FAILED, 186 PASS, 3 FAIL, exit 1, all three from a dropped
wireless-adb install at `[5]` (the later sections ran on the batch's APK), so the gate is not evidence
for this tree (`docs/evidence/m14b/gate-run.log`). The wet-sand band ships and is measured: the slope
gate was widened 0.30 -> 0.60 (2,310 -> 5,238 tinted vertices, nearest 2 m at colour 0.77/0.70/0.52) and
the A/B pair `wetband/beach-wet.png` against `beach-dry.png` at the dock beach differs by 16,519 pixels
over 10 of 255; it is thin at the harbour noon pose, whose sand rim is a few pixels tall. The wade arms
pass on run 1 (base 60/55 against the baseline 60/56) and runs 2-3 are invalidated by the tablet reaching
20% battery: both arms fell about 15 fps together. The tablet was unplugged for the whole batch, 37% ->
~13% at the gate, so a charged-device re-run of `scripts/m14b_batch.sh` is the next step. Saves stayed
md5-verified throughout (`save_player.json` `f3a44787...`, vault intact). Full proof:
`docs/evidence/m14b/acceptance.md`.

**M14's frame contract is now closed by M14b's art**; the M14 entry below is kept as history.

**M14 is NOT complete; `Current milestone` stays M14.** Two 30-minute soaks ran on `05f745b` (game code
byte-identical to the M13 gate commit). Run 1 was invalid as a reading (unplugged at 21%->13%, throttled
before it started, and its harness recorded two clips inside the window because BSD `seq 1 0` prints
`1 0`): fps median 44 then 43. Run 2 ran charging from a cooled start with a 5-minute sanity soak first:
half 1 **met** the floor (fps median 58, prims 202,274, VRAM 223.9) and half 2 **missed** it (fps median
51). Warm-up decay is not the cause: minutes 0-18 read 58 with 199k primitives, minutes 19-30 read 50 with
141k primitives, because the walker pins to the south-west corner. By 30 m cell, `(-150,-90)` holds 188
samples at 90.4% under 55, fps median 48, prim median 138,082 and draw median 134 - cheap in the terms
this project budgets, so geometry and draw count are excluded. Three paired fixed-camera parks in the same
cell (`base` vs `--wateroff`, `docs/evidence/m14/corner/`) read 56-60 and 60-60 with draw 86, while the
walk through it reads 46-53 at draw 117-155 with 138 of its 216 samples wading: the cost arrives with
what a sweeping camera pulls into view, not with the corner's static view and not with the water plane
(its median effect is nil in both water instruments, and its primitive cost is 8,450 and one draw). That
is a located cause whose mechanism is now measured: one spot reads 57 with the camera held and 50 while the
camera is dragged (draw calls fall 637 -> 101), and with `--shadowoff` the same sweep holds 54 with the
under-55 share halved, so the per-frame shadow pass is ~4 of the ~7 fps motion cost and ~3 fps remains
unattributed (`docs/evidence/m14/sweep/`). Every lever on that cost is a look decision, so no optimisation
was made under this milestone's "no art changes" boundary. The device gate was not run: `verify_adhoc.sh` begins with `pm clear`, and a green
suite could not make the milestone pass while half 2 fails. Saves stayed md5-verified through every batch
(`save_player.json` at `f3a44787...`) and the disposable lanes were restored and swept. Analysis:
`docs/evidence/m14/soak-analysis.md`; handoff: `docs/evidence/m14/acceptance.md`.

Updated: 2026-11-29, after M13 (onboarding and the first five minutes).

**M13 complete (roadmap 1.0).** The first five minutes are measured, not assumed. Three
fresh-lane real-touch runs from the title screen: first find 33.9-34.2 s (bar <= 60 s in
all three), first resident 49.1-49.9 s (median bar 180 s), first ritual - Maren met, Pell's
soup pot found by the engine's own lines, pick/stir/ladle completed - 114.7-119.0 s (median
bar 300 s). `ONBOARD first_find|first_resident|first_ritual=<id> t=` ride one tick clock
from process launch and print exactly once per fresh lane (`--obdemo`/`--ob` AB switches,
`prim_ab.sh` arms `ob`/`obdemo`, base rows byte-identical). Boot: first title frame
1.03-1.08 s (bar 3 s), empty-lane `WORLD READY` 7.36-7.71 s (bar 10 s), zero ANR lines.
Three diegetic hints ship (`hint.onboard_walk/talk/pot`, EN+ES), one on screen at a time,
fired only when the beat's progress is absent and retired on the action itself
(`OBNOTE hint=` proof lines); no tutorial menu, no new content. Two additive diagnostics
joined the tree: the pot prompt's exit edge (`RIT far pot`) and `--touchlog`-gated
visibility/hit-test prints - both diagnosis, neither gameplay. The funnel harness
(`onboard_runs.sh`, `audit_probe.sh pot_walk`) went through 16 attributed iterations; every
miss was a harness bug (comma tap, camera-swipe, square-closing walk, grazing chord,
24-step loop cap), and the island's shipped arrival carried the 60 s bar from batch 4 on.
Gate: **185 PASS / 0 FAIL exit 0** (`docs/evidence/m13/gate-run.log`, sha `61c616d3...`,
keepalive heartbeat added for wireless adb after two runs corrupted on dropped installs);
saves md5-invariant through all sixteen batches plus the gate, with the 25 s post-restore
re-check passing (`save_player.json` stable at `f3a44787...`). Full proof:
`docs/evidence/m13/acceptance.md`. `Current milestone` is now **M14**.

Updated: 2026-11-28, after M12b (the warmth pass).

**M12b complete (roadmap 1.0).** The island feels lived in. Fifteen micro-interactions -
three per region across sit/lean/ring/feed/light, validator-enforced standable ground, own
region, HUD verb and one-line text in EN+ES - one prompt pill, one gesture through the
shipped `_animate` rig, no journal entry, no reward, no state. The hut shelf is readable:
every keepsake row carries its provenance line, and provenance rides the save (fourteen
`KEEPSAKE restore ... prov=` rows on relaunch). One harbour gull keeps company: a lagged
point 7 m behind the player, no meter, no mechanics, never in the prompt contest
(`GULL built`, follow `dist=7.3` after a cross-island teleport). Ten letters - one per
original resident - post to the hut door when the story's LAST step settles (additive
`letter:<res>` / `.read` flags), retire to the shelf when read, and restore to the right
envelope before the first frame. Harnesses green headless (`--warmthtest` 15/15 + gull,
`--lettertest` 10/10 delivered with ten restores); validator `VALIDATE OK` with the M12b
rules. Gate: **186 PASS / 0 FAIL exit 0** (`docs/evidence/m12b/gate-verify_adhoc.log`,
sha `4ecae3a62a06...`, 21:27-21:50), leg [27] proving the walk verdict on device and a real
thumb LOOK -> sheet -> READ -> FINISH across a process restart; saves md5-restored with the
25 s postcheck. Two honest failures on the first admitted run and their fixes are recorded in
`docs/evidence/m12b/acceptance.md` (the [27] keepsake-count assertion was mine; the [23]
discover-haptic logcat line was a pre-existing one-per-boot flake that passed on re-run).
`Current milestone` is now **M13**.

Updated: 2026-11-28, after M12 (people and rituals across five regions).

**M12 complete (roadmap 1.0).** The island has people everywhere. Four new residents land in
the empty regions - moor: Callum (flock) and Rowan (peat), hollow: Mael (mill) and Odla
(orchard blossom) - taking the roster to **14 across all five regions**, and four new daily
rituals join the soup pot on the same grammar: moor peat fire, hollow mill loaf, lake dusk
count, peak observatory log (five total, `day % 3` ingredient rotation, no currency/timer/fail;
`docs/SLICE-OF-LIFE.md` rules held). All new dialogue varies by day bucket (dusk/night sets)
and quest step; the last line stays the journal note. Validator raised: residents >= 14, one
per region (lake/peak/moor/hollow), every stand standable + in-region, ritual/gift ids exist,
one ritual reachable with no gated ability (`validate.txt` `VALIDATE OK`); headless proof
covers the rest (`desktop-schedtest.txt` every resident on every scheduled stand,
`desktop-atlascensus.txt` residents listed=14, landmarks=14 isle=6 moor=2 hollow=2 lake=2
peak=2). Gate: **169 PASS /
0 FAIL exit 0** (`docs/evidence/m12/gate-verify_adhoc-final.log`, sha `72191493...`), new
check **[26]** re-runs the schedule walk on device (verdict PASS, 6
steps), proves bucket dialogue differs and the journal Today page carries all five rituals,
real taps on lane `m12r`; `save_player.json` stable at `b651f589...` throughout. The
knowledge-free bar passed: a 15-min no-fast-travel real-touch walk met **2 residents**
(`res_odla`, `res_moira`; M0 baseline met 0, `session/milestones.txt`), `found=28`, zero
script errors, perf inside budgets (fps p5=45 median=57, prim median 200,646 <= 230k, vram
223.8 MB < 250; the walk's sub-55 share stays report-only for M14). Getting there cost six
probe-harness iterations - the logcat-tap loop now wakes before first press, accounts presses
by delta, and steps toward the voice on a stale pill instead of giving up
(`docs/evidence/m12/acceptance.md`, "Probe history"). `audit_probe.sh session` carries that
fix; `tools_selftest` 26/26. Full proof: `docs/evidence/m12/acceptance.md`. `Current
milestone` is now **M12b**.

Updated: 2026-11-28, after M11 (slice-of-life framework).

**M11 complete (roadmap 1.0).** The island now has a today. `docs/SLICE-OF-LIFE.md` fixes the
grammar (one daily action, one line, one note, one object; reset at dawn; no currency, timers,
fail or buffs). The framework: `Rituals` data class (`game/scripts/rituals.gd`, `day % 3` names
today's ingredient so the chalk is a fact of the day) + `SaveService.rituals` (additive key,
schema v2 unchanged; `ritual_state/can_do_ritual/do_ritual/ritual_count` decide availability
from the day counter, so a relaunch cannot re-spend today - proven, not asserted). The one
shipped ritual: Pell's harbour soup pot - TEND pill -> parchment sheet -> choose (kelp/potato/
eel), stir x3, ladle; a wrong pick tips the pot back to step one and is logged as a mistake,
never a punishment; `skip` appears once the pot is a habit (count > 0) and runs the day in one
press; `done_today` opens a LOOK sheet and keeps bowl + glow until dawn. The journal's "Today
on the island" page states each ritual, the warm total and the note; `RITPROP` receipts prove
the world objects flip. The full log contract (`RITUAL/RITPROMPT/RITPANEL/JOURNALTODAY/
RITPROP/DAYJUMP`) is in the design doc. i18n: every ritual string EN+ES. Gate: **164 PASS /
0 FAIL exit 0** (`docs/evidence/m11/gate-verify_adhoc.log`, sha `efe2406c...`), new check
**[25]** lands 19 real-thumb taps on lane `m11r` (fresh-day do, same-day `done_today`, LOOK
close, mistake-reset still doable, dayjump reopen + one-press skip to count 2, journal Today
line, zero script errors); `save_player.json` stable at `b651f589...` through vault, restore
and the 25 s recheck; battery 54->47%. Headless two-day chain in `docs/evidence/m11/`. `prim_ab.sh`
gained the `ritwalk` staging arm (base row unchanged). Note for the next agent: M9's acceptance
checkboxes in the ROADMAP were left unticked at its close (pre-existing, untouched here).
Full proof: `docs/evidence/m11/acceptance.md`. `Current milestone` is now **M12**.

Updated: 2026-11-28, after M9 (audio director).

**M9 complete (roadmap 1.0).** The island has a voice: five buses (Master, Music, Ambience,
SFX, UI) registered at boot (`AUDIO INIT buses=5`, `game/scripts/audio_dir.gd`), six new
additive settings rows - five bus levels OFF..FULL plus island-wide MUTE - that a real thumb
taps on the tablet, that persist in the lane file and move the live mix
(`SETTINGS set vol_*` + `AUDIO why=setting:* ... db_*`, gate `[16d]`), three procedural
music beds (`gen_audio.py`, zero paid assets) crossfaded day->dusk->night, region/time
ambience (ocean/wind/forest/pad), four placed one-shots (gull/fire/mill/lighthouse),
footfalls on all five surfaces, dialogue blip, UI click, discovery chime, and dialogue duck
`AUDIO duck=1 base_db=0.00 duck_db=-6.00` with an honest restore. Runtime proof runs the
real director on both targets (`--audio-selftest`): device verdict
`cues=4 missing=none foot=wood:27,sand:3,water:18,grass:13,rock:5 duck=1`. The rock leg
matters: two device runs lost their rock footfalls because a straight 6 s stick push drifts
off the few-metre steep band; the harness now re-anchors every ~0.9 s (`AUDSELF rockleg=`)
and the walk is deterministic (`plays=4`). Listening evidence: `audio_check.py` 19 files
`fails=0` worst peak -3.1 dBFS; `mix_review.py` shows all seven loop seams click-free and
the day->dusk crossfade floor -3.0 dB, rendered to `mix_review_day_dusk.wav`. Gate:
**173 PASS / 0 FAIL exit 0** (`docs/evidence/m9/gate-verify_adhoc.log`, sha `315bd637...`);
every `save*` md5-verified (`save_player.json` stable at `b651f589...`). Full proof + the
recorded gate-wrap deviation: `docs/evidence/m9/acceptance.md`; owner ear still holds the
last word on taste (listening check listed there). `Current milestone` is now **M11**.

Updated: 2026-11-28, after M10b (HUD rebuild).

**M10b complete (roadmap 1.0).** The HUD now speaks the journal's language: every persistent
plate is translucent parchment with dark-brown ink (16 sampled text/backdrop pairs, minimum
**9.036:1**, day and night; `docs/evidence/m10b/hud-contrast.csv`), `Found 0 / 125` became a
discovery-stamp glyph plus a bare count, the corner minimap is a parchment map with a
facing-driven ink chevron (heading 112deg at spawn vs -73deg mid-demo,
`m10b_arrow_walk.png`), soft fog edge, `N` tick and discovery stamps, the thumb cluster is
four discs (X gone, atlas folded into the journal, `UPOINT atlas=-1,-1`) each proven by a real
tablet touch, the caption bar shrinks to its text, and the joystick has a dark rim and stays
hidden until first touch. Redraws are change-driven: device `REDRAW pad=0 map=0 stam=0`
across the still windows, with the only repaints attributed to the first-use label fade and
pause open/close; gate world.gd prints now sit behind `--devprint` (a boot without it logs
zero STARS/MARK/PERF). Gate: **150 PASS / 0 FAIL exit 0** (`gate-verify_adhoc.log`, sha
`a475e6a3...`); every `save*` including `.bak` md5-verified after restore with the 25 s
recheck (`save_player.json` stable at `b651f589...`). Not re-run this milestone: the 15-min
real-touch session and a VRAM re-sample (M8's 0.0 MB HUD figure stands until M14). Full
proof: `docs/evidence/m10b/acceptance.md`. `Current milestone` is now **M11**.

Updated: 2026-11-27, after M10 (character, pose rig, beveled rocks, hero-prop detail).

**M10 complete (roadmap 1.0).** Character rebuilt for readability (warm coat, scarf,
brimmed hat, face, boots, rim light), seven procedural poses on the existing pivot
(`--pose` rig through the same `_animate` path play uses), rocks beveled in three sizes,
and a detail pass on boat/mill/lighthouse/dock/wreck. Before/after board captured 8/8
both sides (`f12ffa8` vs `e384df6`), plus close-up and all seven poses at gameplay
distance. Gate: **135 PASS / 0 FAIL exit 0**; 15-min session median **61 fps** (floor
58), prims median **154k** (<=230k), VRAM **219.9 MB**; draw reported (median 120).
The under-55 share rose vs M0 (24.9% -> 46.6%) with prims +0.3%: same dip shape as M8,
carried in M14, not a new regression claim. Two harness bugs fixed on the way:
`board_shots.sh` predated the M7 title boot (needed `--skip-title`; all 8 baseline
frames FAILED before the fix), and a fresh worktree needs one `godot --headless
--import` or `save_service.gd` fails to parse (class-name cache). Save safety: 13
vaulted saves md5-verified after gate and session (`save_player.json` stable at
`b651f589...`); two accidental parallel gate launches were cancelled, saves restored +
re-verified before the clean run. Owner board judgment still open (roadmap: not a
gate). Full proof: `docs/evidence/m10/acceptance.md`. `Current milestone` is now M11.

Updated: 2026-11-27, after M8 (accessibility, layout, contrast; perf item carried into M14).

**M8 complete (roadmap 1.0), one item carried.** The device gate found the settings sheet
could not be scrolled by finger at all: a `ScrollContainer` does not drag-scroll on touch, so
the drag fell through to the view rig and the seven clipped rows (camera speed down to map
marks) were unreachable on the tablet. A second defect hid the first: a caret keep-in-view
loop re-scrolled the sheet to the top every frame. `ui_layer.gd` now scrolls the sheet from
`_input` and consumes the drag, the caret correction runs only when the caret changed rows,
and only rows a finger can reach report tap positions (`_spot_hittable`), so a gate tap can no
longer land on CLOSE. Gate: **134 PASS / 0 FAIL**, including `SPOTB` re-reporting 89 row
positions and all five clipped rows applying by touch and persisting. HUD holds **0.0 MB** of
video memory (panels 0.8 MB, total 219.9 MB), contrast is **4.787:1** at its lowest panel
sample and **6.354:1** at its lowest HUD sample, and the three-aspect device set (2944x1840,
1280x720, 2400x1080, `wm size` restored after each) is clean on all six frames. `vramreport_run.sh`
had been returning nothing since M7 because it still booted to the title screen; it now passes
`--skip-title`. The perf floor **missed twice** (median 55 then 53 against `>= 58`, M0 was 60)
with draws and primitives unchanged and the water path byte-identical to M0; dips are 91-94%
in water against 54% at M0. The owner advanced M8 with that item open, and it is now carried in
`docs/ROADMAP-1.0.md` M14. Evidence: `docs/evidence/m8/`.


**M7 complete (roadmap 1.0).** The game boots into a title shell and pauses like
a product. `game/scenes/title.gd` (+ `title.tscn`, `project.godot` boot change)
brings Continue/New-Game/Settings/Credits/Quit, a New-over-save confirmation
sheet (decline writes NOTHING — proven by save md5 before/after the whole walk
on desktop AND on-device md5 `0507c93a...` on lane `m7gate`), a credits sheet,
and a title settings sheet (text size, locale, haptics) that live-applies,
repaints every meta-tagged label in the new language (device frame: `AJUSTES` /
`CERRAR` / `ESPAÑOL` selected) and merges into the existing save atomically. The
pause panel (`ui_layer.gd`) saves the moment it opens, mutes the `Master` bus,
and freezes the world clock (`hour=` on PAUSE lines, 8.30 both sides of a 4 s
real-time gap); Quit-to-title returns to the shell and CONTINUE resumes the
exact saved position (`-115.1083,10.69639,-66.77526`). Haptics fire 25–30 ms on
pause/discovery/talk (`VIBRATE ms= reason=`), respect the OFF setting (0 lines),
and the new VIBRATE permission is in `export_presets.cfg`. All three input paths
navigate the title (kbd/pad/touch asserts every =1; Godot's `ui_accept` has no
pad buttons, so `title.gd` maps pad A→press / B→safe-exit itself). The gate grew
device checks **[19]–[24]**; the harness now seeds `--skip-title` for world-bound
probes (the title boot would otherwise eat them), TPOINT/SETPOINT report PHYSICAL
pixels (`scale=2.300` on the tablet; the old `content_scale_factor` read 1.0 and
aimed adb taps 2.3× inside), panel point reports wait for the panel to settle,
and world.gd gained `--pausequit`/`--pauseopen`. Device gate exits 0: 123 PASS,
0 FAIL (`build/gate-m7e.log`; M7 block copied verbatim into
`docs/evidence/m7/acceptance.md`, frames `tablet-title.jpg`,
`tablet-title-es.jpg`, `tablet-m7_title/credits/confirm.jpg`,
`tablet-pause.jpg`; the seven tracked `docs/tablet-*.jpg` returned to pre-gate
bytes). Save safety: gate run 2's `pm clear` wiped the profile; all 9 vault files
restored + md5-verified; at close every device `save*` md5-matches
`build/save-vault/pre-gate-*` (8 checked, 0 mismatches). Desktop: validate OK,
selftest 23/23, titletest walk 14/14 incl. `--tt-noloc` md5-invariant +
`--tt-essave` variants. Full proof: `docs/evidence/m7/acceptance.md`.
`Current milestone` is now M8.

Updated: 2026-11-26, after M6 (controller release checks).

**M6 complete (roadmap 1.0).** The injected gamepad path is now a full release instrument, and
the two camera preferences a pad player expects shipped with it. The `--padtest` harness grew
camera-settings, invert-Y and dialogue phases on top of movement/run/look/jump/panels/families:
it walks the eight-row settings panel by caret confirmation (the press-walker re-reads `_pad_fi`
after every injected DPAD_DOWN — a measured ~1-in-6 macOS drop rate made fixed-rhythm injection
a liar), proves `cam_sens=1.50` scales stick yaw (dyaw 1.34 -> 1.98/2.01, `scaled=1`) and that
invert Y flips pitch sign (`look_invert=1 dpitch=2.000`), and stages the NPC to prove Y opens
and A advances dialogue (`dialogue_open=1 dialogue_adv=1`; base runs print `dialogue=skip`,
honest). The walker takes its own evidence frame at the exact caret-on-camera-row tick:
`tablet-settings-caret.png` shows the caret, the pad footer glyph and the full eight-row panel;
the first frame showed the two tail lines clipping the 800-high tablet viewport, so the panel
tail was trimmed (separation 10->4, CLOSE 50->44, note 18->16; row pitch stays ~52 px > 48 dp)
and the re-taken frame fits. A concurrent-load probe at 8 fps exposed the walker's re-press race
(caret overshot row 6 -> 7); presses are now strictly serialized on observed caret movement and
the same 8 fps run passes 28/28. `cam_sens`/`invert_y` are appended settings — defaults multiply
the shipped arithmetic as IEEE-754 no-ops, old SETTINGS-line greps still match, and gate check
[14] now taps all eight rows and proves seven values apply, persist (`cam_sens=1.50
invert_y=true` across relaunch) and reset (`cam_sens=1.00 invert_y=false`). Device gate exits 0:
103 PASS, 0 FAIL (`docs/evidence/m6/verify_adhoc-2026-11-26.log`, frames in `gate-frames/` with
the seven tracked `docs/tablet-*.jpg` returned to pre-gate bytes). Save invariance held every
run (`b8383871...`; vault `build/save-vault/m6-2026-11-26/`, both files md5-verified against the
device before any write). Physical Bluetooth walkthrough: no controller available at milestone
time — recorded as pending M15 work item 4, NOT passed. Full proof:
`docs/evidence/m6/acceptance.md`. `Current milestone` is now M7.

Updated: 2026-11-26, after M5 (touch verification and remaining input gaps).

**M5 complete (roadmap 1.0).** The one touch path polish Phase 3 could not stage is now proven
twice, with the conversation itself as the verdict. `--twotalk` (the `--feeltest` pattern, staged
with `--npc 0`) holds the stick on pointer 0 at the scripted `ui_move=0.78` while pointer 1
taps the live TALK Button: the dialogue opens and a line advances past the 300 ms guard, on
desktop headless and on the tablet (`TWOTALK done pass=1`), and the same case ships as device
gate check **[13b]**. Real OS injection closed the Phase-3 gap directly
(`touch2_p3_run.sh` `talk` target aimed at the engine's own `TALKPOINT`, `--npc 0` staging):
`NPC open res_maren lines=5` then `2/5`, `3/5`, under a held walk finger
(`docs/evidence/m5/touch2/`). Regressions held: walk+look `INPUT WORKS` (yaw 4.2383->4.0714),
second-finger jump `TOUCHLOG tap jump` 3/3. The TALK pill measures **144.9 x 112.5 dp** (new
`size=` field on `TALKPOINT`); cluster tuning and the gamepad path are byte-identical (no
shipped input change, so the 15-min perf floor clause is not triggered). Device gate exits 0:
94 PASS, 0 FAIL, gate stdout archived at `docs/evidence/m5/verify_adhoc-2026-11-26.log`, its
frames under `docs/evidence/m5/gate-frames/` with the seven tracked `docs/tablet-*.jpg` returned
to pre-gate bytes. Save invariance held throughout: `save_player.json` md5 `b8383871...` before,
after, and across all six probe runs; every save rescued md5-verified before any device write.
The gate is now a 19-label check suite. Full proof: `docs/evidence/m5/acceptance.md`.
`Current milestone` is now M6.

Updated: 2026-11-26, after M4 (release engineering and CI).

**M4 complete (roadmap 1.0).** The release path is now reproducible and the checks are
device-free. `scripts/ci.sh` is the one-command gate: validate (content + M2 string guard +
headless boot), `tools_selftest.py`, the M1 save suite, and `check_frame.sh night/moon/day`
on the committed frames `docs/tablet-night-after.png` + `docs/tablet-gameplay.png`; it exits
0 on a clean tree (`ci-clean.log`) and 1 on a deliberately broken script
(`ci-broken-script.log`, reverted clean). `scripts/build_aab.sh` was replaced: debug-only
packaging is gone, and it now requires `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD`
(missing -> exit 2 with the owner commands, `no-credentials.txt`), exports with
`--export-release`, signs the bundle container with the upload key, and verifies:
`jarsigner` jar-verified, signer SHA-256 == keystore certificate, `bundletool validate`,
ELF `PT_LOAD p_align` >= 16384 on every native lib (Godot 4.7.2 templates are 16 KB-page
aligned; libs are deflate-stored inside the AAB per spec), and all 87 APKs generated from
that exact bundle pass `apksigner verify -v` (v1+v2+v3 true, signer matches),
`zipalign -c -P 16 -v 4`, and the in-APK ELF check. Proven end to end with a throwaway
keystore in gitignored `build/` (`throwaway-build-run.log`, `aab-verify.log`,
`artifact-hashes.txt`; AAB sha256 `b4777801...f1b0`); no password or key ever entered git
(worktree + tracked scans clean). `scripts/version.sh bump patch|minor|major` updates
`version/code` + `version/name` and prepends `CHANGELOG.md`; the M4 commit carries the real
bump (0.2/2 -> 0.2.1/3). `.github/workflows/ci.yml` exists for the day a remote exists and
says plainly that it has never run; `docs/RELEASE.md` is the owner's sign-and-upload
checklist (upload itself stays M15 work). No tablet was touched; no remote, account,
spending or publishing. Full item-by-item proof: `docs/evidence/m4/acceptance.md`.
`Current milestone` is now M5.

Updated: 2026-11-26, after the M3 device gate (owner-released tablet).

**M3 complete (roadmap 1.0).** Spanish ships: `strings.csv` is `keys,en,es` (525 rows,
zero blank ES, per-row placeholder parity enforced by the guard; EN column byte-identical
to M2 on all shared rows), `language: system|en|es` is an additive `SaveService.settings`
key applied before first paint with an in-place repaint of every visible surface on live
switch, and the bundled **Open Sans SemiBold** covers every Spanish glyph. The
owner-released tablet gate (TABLET_SERIAL, 15:44-16:39, battery 42->41%) proved on the final
build: ES in all five surfaces (settings, atlas, journal, dialogue, toast) at text 1.0 and
1.3 on 2944x1840 plus a 1280x720 leg, edge-ink scan clean on all 13 frames (residual edge
pixels are the atlas panel's side rails, glyph-complete by vision check), and
`SETTINGS loaded ... language=es` after relaunch on lane `m3es1` (`dev-final-relaunch.log`);
the EN control stays `active=en`. The device pass caught two text-fit defects static review
and headless boots had missed — ES `AJUSTES` clipping the HUD cluster's bottom-right anchor,
and the Spanish move-hint running off the right edge at 1.3 — both fixed in `ui_layer.gd`
(labelless icon circles + `_fit_hint()` word-wrap above a 1232 px safe width) and re-proven;
EN is visually unchanged. The live player save was never written (md5 `b8383871...` before
and after, mtime predates the gate; per-save settings keep ES in the disposable lane).
Evidence, the two-defect writeup and the 17-row [REVIEW] handover: `docs/evidence/m3/`.
`Current milestone` is now M4; M3's open items are owner review opinions, not blockers.

Updated: 2026-11-26, after the M3 Spanish pass (code complete, device proof pending).

**M3 status: implementation complete and locally verified; device acceptance pending a
free tablet.** `strings.csv` is now `keys,en,es` (525 rows, zero blank ES, per-row
placeholder parity enforced by the guard); `language: system|en|es` is an additive
`SaveService.settings` key applied before first paint via `Strings.apply_language()`, with
a sixth settings row and an in-place repaint of every visible surface on live switch
(`EventBus.locale_changed`); the engine's bundled **Open Sans SemiBold** covers every
Spanish glyph the catalog uses (`docs/evidence/m3/font-proof.log`); headless boots prove
ES renders (`active=es`, Spanish atlas footer) and that a fresh lane stays English
(`language=system active=en`). `validate.sh`, the save suite (15 cases) and the tools
self-test (23/23) all pass with the M3 changes. What remains is roadmap work item 4 —
device frames in ES at text 1.0/1.3 on both resolutions, and `SETTINGS loaded ...
language=es` after a device relaunch. The tablet could not be used this run: the game was
hand-launched 09:04 without dev args and the live save kept moving (md5 drift across
sample windows), which ROADMAP 2.1 and the goal constraint define as do-not-touch; the
owner confirm went unanswered. Full state, the [REVIEW] handover list and the exact device
procedure: `docs/evidence/m3/acceptance.md`. `Current milestone` stays M3 until those
frames exist.

Updated: 2026-11-26, after the M2 string-extraction pass.

**M2 complete (roadmap 1.0).** Every player-facing English string now resolves through one
catalog, `game/content/i18n/strings.csv` — 521 unique keys (451 content: 125 discoverables
name+text, 10 residents' names/roles/notes/every greeting and step ask/reply/keepsake,
5 region names+blurbs; 70 UI/hint/atlas/settings/journal). `strings.gd` (autoload) builds
a `Translation("en")` from the CSV at boot and the project pins `fallback_locale="en"`, so
an English island renders identically under any device locale (verified: `tr()` resolves
under `locale=en_US`). Content arrays carry keys, not prose; all display sites in
`world.gd`/`ui_layer.gd` wrap them in `tr()`. The string guard in `validate_content.gd`
fails the build when content references an unknown key or when player prose survives in
`ui_layer.gd`/`world.gd`/`island.gd` — a complete classification of literals (structural,
format, dev/log allowlists), not a space heuristic; 6/6 mutation tests rejected. English
unchanged: all 451 content values byte-identical to pre-M2 `island.gd`, 70 UI values
verbatim M0, gate frames vs M0 references ≤0.36% pixel AE (sky shimmer). Packaging is part
of the contract: `strings.csv` is not an imported resource, so the first M2 APK shipped
without it (boot aborted, `tr()` would return raw keys); fixed via
`include_filter` + an `importer="keep"` sidecar (keeps the CSV raw, no compiled
`.translation` duplicate), and gate check [5] now fails if a boot log lacks
`I18N en rows=521`. Device: `verify_adhoc.sh` 18 checks, EXIT 0, 84 PASS / 0 FAIL
(07:39-07:57 CST, battery 54->59%); all saves md5-invariant end to end from
`build/save-vault/m2-pregate-20261126T071921/`. Full log paths in
`docs/evidence/m2/acceptance.md`. `Current milestone` is now M3; M2 does not start it.

Updated: 2026-11-26, after the M1 save-integrity pass.

**M1 complete (roadmap 1.0).** The save can no longer be lost to a kill. Writes go through a
same-directory temp that is flushed, closed, re-read and re-parsed before one rename replaces
the live file; the previous known-good save rotates to `.bak` (a corrupt payload can never
overwrite a valid backup); a truncated live file self-heals via `SAVE recovered from backup`
and the recovered bytes are written back; a both-corrupt pair is quarantined as
`.corrupt.<epoch>` and only then does the game start fresh; an explicit `schema` key with a
migration table refuses a newer save outright and freezes that lane's bytes against every
later write (all: `docs/SAVE-FORMAT.md`). Android Auto Backup is on (`user_data_backup/allow=true`,
asserted in the built manifest by the gate; the measured save is 5,351 B against the 25 MB
cap). Tests: `./scripts/test.sh` (new) drives the real `save_service.gd` headless in a
throwaway user dir, 15 cases, exit 0. Device: `verify_adhoc.sh` now runs 18 checks and
passed EXIT 0 with 81 PASS / 0 FAIL (2026-11-26 02:09 CST, battery 55%) - check 18 truncates
a disposable lane's live file on real Android and proves the relaunch restores the actual
found count, the exact position, and the file bytes, not just a log line. The gate's save
rescue was rebuilt around this: it discovers every `save*` file (`.bak`, quarantines,
recorded absence), refuses poisoned reads, restores and 25 s re-checks every one by md5, and
sweeps test litter the run created. Player invariant held through everything
(`save_player.json` md5 `6ea909bd…`, `save.json` `5febc100…`, `save_m0base.json` `fbad447e…`
unchanged from M0). Two gate-script bugs were found by the runs and fixed, both narrated in
`docs/evidence/m1/m1-notes.md`; evidence there plus `test-save.log`, `verify_m1.log` and the
two recovery engine logs. `Current milestone` is now M2 (string extraction).

Updated: 2026-11-26, after the M0 baseline pass.

**M0 complete (roadmap 1.0).** `main` fast-forwarded from `gfx/harbor-first-five-minutes`,
`release/1.0` cut at the clean gameplay commit `0aec9c1`. Full device gate PASSED 2026-11-26
00:22-00:32 CST (EXIT 0, 73 PASS / 0 FAIL, battery 48%->45%, both saves restored and
md5-verified, `dev_args.txt` cleared). `audit_probe.sh store` + a 15-minute `session` walk ran on
disposable lane `m0base`: n=457 PERF samples, median fps 60, p5 50, min 47, under-55 24.9%,
draw 113/369, primitives 153,540/256,770, VRAM 199.3 MB; cold start fresh 7.6 s, restored-lane
8.8 s (`WORLD READY found=34 loaded=true`); debug APK 80,682,870 B, debug-signed AAB
28,777,195 B (nothing uploaded). All numbers with their log paths are in `docs/BASELINE-1.0.md`;
evidence under `docs/evidence/m0/`. Harness fix shipped with the pass: `audit_probe.sh` store now
extracts the launcher icon from `res/mipmap*/icon.webp` (the Godot 4.7 template ships no
`ic_launcher*.png`, so the old patterns silently produced no icon evidence). Player save invariant
held through every run (`save_player.json` md5 `6ea909bd…`, `save.json` `5febc100…`). Tag
`m0-baseline` names this evidence commit; `Current milestone` is now M1 (save integrity).

Updated: 2026-11-25, after the Phase 4 close-out attempt.

**Phase 4 close-out, current facts (see `POLISH-REPORT.md` "Phase 4 item 5").** Cold start into an
empty lane measures 7702 ms against the 10,448 ms reference - pass. The amended session floor is
MISSED and confirmed: under-55 share 27.0%/32.9% on the same build (clause <=12.3%), with median 59,
primitive counts and VRAM passing. Both allowed corrections are spent (water-shader dead-arm removal
`aa041dc`, look-identical; full phase-2-look-off session still 30.9%). Owner decision 25 Nov: the
under-55 clause is WITHDRAWN (with the <=5% stretch target and the fps-minimum gate) - the metric's
observed spread on the same walk is 8.4-45.0% across look-only variants, so no session pair can pass
or fail on it. Hard gates now: fps median >=58, primitives median <=230k, VRAM <250 MB; p5 (41-44),
minimum (39-41) and under-55 share (27.0-36.3%) are reported numbers only, not gates, and a miss there
is not to be called noise. The final `verify_adhoc.sh` gate PASSED: EXIT 0, 73 PASS / 0 FAIL at `9f5d404`
(first attempt caught a real regression - see the report's journal-hook section), with the seven
tablet jpg re-captures committed inside the gate commit and the save invariant held throughout.
Phase 4 items 1-4 shipped
(`e2dcd2d..904f12a`): HUD holds ~0.6 MB (the old 132.8 MB finding does not reproduce), round icon
buttons + stamina ring priced free, parchment atlas/journal shipped, before/after board in
`docs/style/before-after/` (desktop comparison, after side re-shot at the shipped commit `9f5d404`).
What a player notices (verdict, `POLISH-REPORT.md`): median 59 fps, roughly one third of frames
below 55 in shore-facing views, cause not yet established. The goal is closed.

## Next-goal candidates (2026-11-25)

- **Settle the under-55 metric.** Today's 27-36% sits far outside the 8.0-12.3% band the withdrawn
  clause was written around, but row-4 arms read 8.4% and 30.4% on near-identical code: a real cost
  from the shipped canopy or water shader terms is neither proven nor excluded (the phase-2-off
  session exonerates only the switches, not the compiled shader). Method: three sessions per side on
  a paired build, or a fixed-camera frame-time metric - the `--wade` park instrument with repeats -
  instead of the wandering walk.

**Current state in one paragraph.** Five regions on one walkable landmass - Drift Isle (21
discoveries), Greydown Moor (22), Wren Hollow (23), the Lake (29) and the Peak (30), 125
hand-written entries in total, with the validator refusing any region under 20 or any entry whose
anchor drifts into a neighbour. Ten residents with authored dialogue, five of them in the harbour,
saved in the existing save file. Settings for text size, joystick size, handedness, reduced motion
and 30 fps, applied under your finger and read back after a relaunch. Version 0.2 / code 2. Harbour
frame rate on the scripted spawn-to-dock-and-back touch walk, measured on the tablet with power save
off: median 60.0 fps before the art pass (clean worktree at 9813214) and 59.0 after it (13 and 14
samples, min 55, max 61), so the whole look pass costs one frame against a 55 fps gate.
`verify_adhoc.sh` last recorded 73 PASS, EXIT=0 at `80e88e4` (2026-11-25, the Phase 3 exit
gate: touch fix, feel, gamepad maps and glyph switching all shipped; play save byte-identical
at both ends plus the suite's own 25 s re-checks; battery 57 -> 54%;
`docs/evidence/polish/p3exit/`). The run before it recorded 72 PASS, EXIT=0 at `391215d`
(2026-11-24, over the rebuilt sky-geometry day gate, play save byte-identical at both ends of
the run, battery 52 -> 54%); the run immediately before it
failed two steps and both failures were agent interference, recorded in `POLISH-REPORT.md`. An AAB builds
end to end but is debug-signed, because there is no release keystore: see "Play internal-track prep".

## Polish pass: phase 2 row status (2026-11-25)

Row-by-row, so the next session can read the state off this file instead of chat memory. Full measurements
for every line live in `docs/POLISH-REPORT.md`, evidence under `docs/evidence/polish/`.

| row | what it was | state | shipped? |
|---|---|---|---|
| 1 | rim light + depth haze | measured, kept | yes, both free on the attribution table |
| 2 | vignette, tonemap, FOV | measured | no: vignette off by default (costs 12-33 points), Filmic kept, FOV stays 62 - 56 passes the day gate and misses the floor |
| 3 | noon horizon ramp + zenith | measured | no: buys no dome spread at the spawn framing and the sea/land bands pay ~0.7 points |
| 4 | storybook material (wrap, gradients, per-instance noise) | attributed per material family, decided on the look read, shipped arm session-measured twice - floor not established | 2 of 5: canopy gradient and per-canopy value break ship; terrain wrap, terrain vertex gradient and prop wrap stay switchable at default off |
| 5 | water and the sea-line merge | fix pass measured: cost nil on every counter (5 arms x 60 s, identical 84476 prim / 43 draw / 60-59 fps, 0 shader compile errors on the Mali), **sea-line repaired by `--seamerge`** (8.4x step at y=468 gone; the 3.8x edge that remains is the coast and exists in the shipped frame), lattice reads as gone to the eye but my one-pixel metric could not show it, **wet band still absent - the switch prints its self-check but the pixels did not move** | wet-band counters added and read headless (tinted=984 of 42384 calls, so the flag does reach the bake - the tinted vertices are simply not in the cropped cove); locate them by position before touching the thresholds, price the new terms in a moving session, then decide the defaults |

Row 4's look decision is settled and its shipped arm is now measured over a full walk - and it goes over the
floor bar: 450 samples, median 58 fps, **30.4% under 55**, prim med 138,189 (max 257,946), draw med 109 (max 294),
212.8 MB. The rejected row-3-look arm on the same build gave 8.4% under 55 with *more* primitives (161,508) and
*more* draws (138), so the miss is not this row's five material terms - it also differs in shape (67% of its
dipping samples were in the water, and it dipped most while standing still). The confirm session (lane `p4keep3`)
also missed - 18.4% under 55, n=450, median 60 - but the same build measured earlier in this pass spread 8.3% to
17.8% across repeat sessions and the touch route is not reproducible, so the floor is recorded as **not
established** rather than as this row's failure, and the dip cause stays closed by owner decision. Row 5 (water and
the sea-line merge) is next. Earlier in the same pair, the first shipped-look run lost its log 46 s in when the
session's `adb logcat` collector died silently (cause unidentified); the re-run used a second, poll-based collector,
and the two collectors agreed to within 1% (450 vs 455, and 450 vs 456 samples on the two sessions). All runs held
the player save at `20d6580533e3ac9e6a62ed5a01e0e379`. Full tables and the sample-count check every session log now
needs: `POLISH-REPORT.md`, section "Row 4 confirmation sessions".

Also open, filed mid-pass by the owner and belongs to phase 3: **"I can't look around while walking at the same
time."** The thumb cluster covered 1332x345 px of the camera half on the panel (the HUD redesign
shrank the bounding box to about 1228x276 px), and every control over the touch
pad stops input there; `--touchlog` / `--hudpass` and `scripts/touch2_probe.py` exist to settle it on the tablet,
not on an argument. Phase 3 (touch, gamepad) and phase 4 (UI, opening with the HUD video-memory breakdown) have
not otherwise started.

The sections below are in the order they were verified, so the newest work is at the bottom and the
summaries near the top describe the pass they were written in.

## What exists and is verified

**Sky rework (new this pass; built on 2e801e5, art direction unchanged):**
- Sky is a `shader_type sky` program instead of `ProceduralSkyMaterial`, so the whole palette is
  ours: readable night ramp, a horizon glow band, a tight sun bloom, a moon disc plus halo, a
  milky-way band, and dithering so the dark gradient cannot poster.
- Cloud puffs shade their alpha by chord length through the sphere (`1 - exp(-k*mu)`), so density
  resolves analytically to nothing at the silhouette instead of ending on a geometry edge, with
  per-puff noise, a top/underside gradient and a key light that follows the sun by day and the
  moon by night.
- The moon punches a soft lane through the deck (puffs fade inside ~12 degrees of it). Before
  this the moon hid behind the cloud layer all night and read as a shapeless glow.
- The hard mesh sun/moon balls are gone; the sky shader draws both. That faceted ball was the
  "hard white disc" the art pass kept tripping over.
- Stars: 170 faceted balls replaced by 2200 round additive billboards in one draw call,
  magnitude-weighted with the faint tail suppressed, drawn *behind* the cloud deck so they no
  longer paint on top of puffs.
- `moon_light` (shadowless DirectionalLight3D along the real moon vector) lights the ground at
  night; previously the sun lamp sat below the horizon and the ground had no light source.
- Camera can look up (pitch to -0.90) by raising what it aims at instead of driving the camera
  body underground, so the moon is watchable from gameplay.
- Tablet evidence: `docs/night-sky-before-after.jpg` (before `docs/tablet-night-before.png`,
  after `docs/tablet-night-after.png`), daytime `docs/tablet-day-after.png`. Measured on the
  same metrics: star blobs 4-6 to 798, horizon/zenith brightness 0.33 to 0.85, engine star count
  in view 593 of 2200, night fps 57.

**Traversal (stamina-gated, never death-gated):**
- Stamina 0-100: regen 17/s while idle, 24/s standing still; cost 13/s running, 19/s climbing,
  11/s gliding. Running out mid-climb drops you to the ground, it does not kill or damage.
- Climbing: press a face steeper than the walkable slope (`Island.climbable()` probe) and climb at
  2.8 m/s, with a ledge-overhang pull-up at the top.
- Gliding: hold while falling, fall rate clamped to ~2.3 m/s with 8.4 m/s of forward drift.
- Both are **findable gear** (`can_climb`, `can_glide`), not starting abilities, so the moves are
  discoveries rather than a tutorial.
- HUD: stamina ring hugging the jump button, hidden while full, warm amber as it drains to
  hot orange (phase 4 item 2; `--hudclassic` restores the old detached band + text pills).
- `--demo --abilities` drives the whole ladder unattended and prints `DEMO`/`TRAVERSE` lines.

**Art / water pass:**
- Water: depth sampled from the island height map inside the shader (no raycasts, one draw call),
  shallow-to-deep colour, shoreline foam ring, specular sun glint, and a sub-pixel dither so the
  8-bit height map cannot poster into contour bands. Split into a detailed near layer (2400 m at
  64x64 quads) plus a cheap specular-free far sheet to the horizon; fine ripple detail now fades
  out past ~110 m because beyond that it aliased into a sparkle lattice.
- Campfire with flame plus a flickering light. Clouds and stars exclude distance fog (they sit
  past the fog horizon).
- Foliage sway per instance via `INSTANCE_CUSTOM`; fire and fireflies unshaded and fog-excluded so
  they read at night.
- Material bug fixed: `_multi_mesh()` never applied its material argument, so every instanced prop
  (trees, rocks, grass, flowers, clouds, stars) had been rendering default grey.
- Mobile 3D scaling: FSR at 0.78 on the 2944x1840 tablet (`--fullres` opts out).

**Core loop on the tablet (Lenovo Idea Tab Pro, serial TABLET_SERIAL), all still green:**
- Floating touch joystick (left half) + camera drag (right half) + four round icon buttons:
  journal (page), atlas (map with X), settings (gear), jump (double chevron) - drawn icons, no
  labels (the bundled font has no dingbats; measured 120 base px = 130 dp on the tablet, floor
  48 dp; phase 4 item 2, `docs/evidence/polish/hud/notes.md`).
- Walk/run/jump, camera-relative movement, camera with wall pullback and calm auto-leveling.
- **Gamepad mapping (Phase 3 row 3, shipped default; `--nopad` arms the key/touch-only build
  back).** Registered at runtime by `world._register_pad_maps()`; every row below is exercised
  on-device by `--padtest` (`scripts/padtest_run.sh`), indices are the Godot 4 unified mapping
  probed against this engine build (A/B/X/Y=0/1/2/3, BACK=4, START=6, L1=9, R1=10, dpad 11-14).

  | Action | Touch | Keyboard | Gamepad |
  | --- | --- | --- | --- |
  | Move | left-half stick | WASD | left stick |
  | Look | right-half drag | mouse drag | right stick (2.3 rad/s full) |
  | Jump / glide | JUMP | Space | A (hold off-ground = glide) |
  | Run | stick past 0.75 | Shift, or stick past 0.75 | hold X, or stick past 0.75 |
  | Talk / dialogue next | TALK / NEXT buttons | E | Y |
  | Journal | JOURNAL | J | LB (L1) |
  | Atlas | ATLAS | Tab | RB (R1) |
  | Settings | SET | - | Start |
  | Close / back | CLOSE buttons | Esc | B |
  | Menu focus | direct tap | arrow keys | dpad (row up/down; on settings rows left/right picks the value) |
  | Accept | direct tap | Enter | A |

  Focus is a manual caret (`ui_layer._pad_nav`), because every HUD button is `FOCUS_NONE` by
  design (no click-focus rings for touch) and that mode refuses even programmatic focus; the
  highlight is a stylebox moved by the caret. While any panel or dialogue is open, A is accept
  and never a jump (`player.ui_modal`). B closes innermost-first (settings > atlas > journal);
  a dialogue is advanced by Y and cannot be backed out mid-line.
- **Prompts follow the last device used (row 4).** The move-hint and a one-line footer in each
  of journal / atlas / settings switch to pad wording when a pad is used - with the glyph set
  read from the pad itself: `Input.get_joy_name` matching sony / dualsense / dualshock /
  "wireless controller" / playstation gets ✕ ○ □ △ (and L1/R1), anything else gets
  A B X Y (and LB/RB). The first finger tap switches everything back to the touch wording,
  which is byte-for-byte the pre-pad string; the pad footers are invisible in touch mode, so
  the touch layout never moved. `--noglyph` pins prompts to touch on a pad build (the A/B
  back-arm); `--padtest` phases 29-33 measure both family branches and the live switch.
- 61 hand-named discoveries across Places / Views / Curios / Creatures in three regions; crystals
  and light shafts mark them, rabbits wander and are discovered by proximity. The journal and the
  atlas are organised region first, and each region names itself and its own progress.
- Fog-of-war atlas: parchment hides the island, walking punches clear patches, found items stamp
  the map, live minimap top-right (draws the chart beneath explored fog), full atlas panel drawn as
  a chart on paper: 3 m ink contours, coastline stroke, round red player pin with a white keyline.
  Journal and atlas headers sit on a paper border with an ink rule; hooks `--mapclassic`,
  `--revealall`, `--mapopen`, `--journal` (evidence: docs/evidence/polish/atlas/).
- Look board: `docs/style/before-after/` - the eight Phase 4 shots side by side, baseline
  `756cc41` vs HEAD, all desktop captures (`scripts/board_shots.sh`; refresh the after side at the
  final commit).
- Field Journal lists found entries with their text and "???" for the rest.
- Versioned JSON save in `user://`, autosave a few seconds after a discovery and on Android
  pause/focus loss; verified surviving `pm clear` reinstalls and force-stops.
- Day/night cycle (8 minute day): sun arc, sky/fog palettes, sunset tint, moonlight floor,
  warm window and lighthouse lamps, fireflies at night.
- Procedural ambient audio (ocean, wind, pad) plus a discovery chime, generated by
  `scripts/gen_audio.py`.
- World: 340 m island, procedural heightmap terrain with vertex colors + heightmap collision,
  ~150 trees / 90 rocks / 420 tufts / 150 flowers via MultiMesh, lighthouse, hut, windmill with
  turning blades, standing stones, dock with boat, shipwreck.

**Measured on the tablet:** 56-58 fps in daylight and 57 fps at pinned midnight with the new sky,
57-60 draw calls at night, 274k-306k primitives, ~208 MB VRAM. Desktop (M1 Max): 45-57 fps at
1280x720. A/B flags: `--skioff --wateroff --grassoff --cullback --shadowoff --norim --tonemap --novig --nofog --fov --ramp --zenith --fullres`.

**Build pipeline:** Godot 4.7.2 + Gradle AAB-capable debug APK (80 MB, arm64-v8a), target SDK 36,
min SDK 24, app category Game, 16 KB page alignment verified (`zipalign -c -P 16` passes).

**Harbor residents (this pass):** five named regulars stand on the harbor - Maren the
Lamplighter, Osric the Dockwright, Pell the Soup-Keeper, Bram the Rope-Climber, Nettle of the Gull
Whistle (`Island.RESIDENTS`). Each has four authored lines, and the last line is what the Field
Journal keeps as their note. Walking within about 4 m raises a TALK button; the button becomes
NEXT, and the panel also advances on a tap anywhere on it, all feeding one state machine
(`world.on_talk_pressed`), debounced on ticks so a single tap can never skip a line. Meeting
someone is saved in the existing save file as an extra `met` map (version unchanged, older saves
load). The journal gains a RESIDENTS MET section that lists `???` until you meet them, and their
warm floating mark goes out once met. `validate_content.gd` fails the build on a resident with
fewer than three lines, an empty line, a line long enough to overflow the panel, no journal note,
no standable ground, or standing more than 70 m from the dock, so a resident cannot rot into a
stub. Evidence: `docs/tablet-npc-dialogue.jpg`, `docs/tablet-npc-journal.jpg`.

## Verification (ad-hoc, not a test suite)

`./scripts/verify_adhoc.sh` (override the device with `DEVICE=<serial>`); writes
`hermes-verify-driftisle.log` / `.png` beside itself. 17 checks, all green on the current
build (EXIT=0, 68 PASS, 2026-11-19, tablet `TABLET_SERIAL`, log `build/verify_item8d.log`). Items 1-14 are the original
checks, 15 the moor, 16 the hollow, 17 the script-error sweep; the list below keeps the wording of
the run it describes and the numbers come from the newest log.

1. `./scripts/validate.sh` parses every script, proves all discoverables stand on ground, and boots the
   world scene once headless so a shader that lives inside a `.gd` string has to compile.
2. Traversal demo: climb gained **8.2 m**, glide fall rate **2.28 m/s** (free fall would be ~45),
   demo ran to completion.
3. Clean Gradle APK build (80 MB).
4. `zipalign -c -P 16` passes (Play 16 KB page requirement).
5. Install + cold start: `WORLD READY`, mobile 3D scaling active, **fps=57**.
6. Touch joystick drag moves the player (104,2,88 -> 124,-0,91).
7. Stamina drained to **68** while running, recovered to **100** at rest.
8. Reaching a discovery increments the counter (found=1).
9. `am force-stop` then relaunch: `loaded=true found=1` and the player position is restored
   (autosave debounced to 0.5 s after a discovery, 4 s otherwise; pause/focus loss saves at once).
10. Screenshot capture returns a real frame (1.18 MB).
11. Night sky on device: the panel is proven live first, dev args reached the debug build, the
    clock is pinned (`CLOCK pinned hour=24.00`), **593 of 2200 stars in view**, and the captured
    frame passes `check_frame.sh night` and `check_frame.sh moon`: `FRAMECHECK night stars=863 moon_area=595077 zenith=0.584399 horizon=0.520873 glow_k=0.89 OK (night ramp + star blobs)`.
12. Daytime no-regression: `check_frame.sh day` requires the sky to still brighten toward the
    horizon **and** the star field to be provably off (cap 60 blobs). Day fps=57, the day frame
    differs from the pinned-night frame by ~0.9M px, and the panel is proven live first (a 400 px
    camera drag must move the frame, or the run stops rather than judge stale pixels).
    **Rebuilt 2026-11-24 (owner decision 2): the day mode now samples by sky geometry.** The old
    version cropped fixed frame bands (y 5%..62%) and called the top band `zenith`, the bottom band
    `horizon` and their ratio `glow_k`. On these downward-pitched capture poses the top band landed
    on near-horizon sky and the "horizon" band landed on **sea and land below the water line**, so
    the labels were misnomers, `glow_k` was really sea-over-sky, and the verdict moved with FOV
    (the same reverted palette read 1.02 at FOV 62 and 0.99 at FOV 56 with no palette change).
    It now locates the horizon row from the smoothed luminance profile and measures `sky_high`
    (0.30H..0.22H above it), `sky_low` (0.085H..0.030H above it) and `surface` (below it), reporting
    `dome_ramp` = sky_low/sky_high (the quantity the gate always meant, floor still 1.00),
    `surf_over_sky` (reported, never gated), `clip` over the **sky region only** (cap still 0.15)
    and `stars` in that same region (cap still 60). A day frame whose horizon the profile cannot
    find **fails outright** with `fallback=1`: "horizon line invisible" is the defect the gate exists
    to catch, so it is not scored against a box that would only guess where the sky ended. Current
    day frame: `FRAMECHECK day stars=0 sky_high=0.719801 sky_low=0.891386 surface=0.866703
    dome_ramp=1.24 surf_over_sky=0.97 clip=0.00671304 horizon_px=613 horizon_pct=33.3 fallback=0 OK`.
13. Harbor residents: five placed, one detected in earshot, the engine reports where the TALK
    button really is (`TALKPOINT x y`), a tap opens the dialogue, the panel provably draws over the
    world, four more taps finish the conversation (`FRAMECHECK day stars=22 moon_area=30467 zenith=0.841713 horizon=0.897429 glow_k=1.07 OK (ramp + stars off)`), the JOURNAL button opens the journal
    and it lists the meeting, and a clean relaunch restores `met=5`.
14. Script-error sweep: every logcat slice captured above must contain zero `SCRIPT ERROR` /
    `Invalid assignment` / `Nonexistent function` lines.

### Correction to the first night-sky claim

The pass recorded at commit `a133714` was partly measured on a build that never drew the star
field: `render_priority` is a `Material` property, not a `MeshInstance3D` one (probe under this
project's Godot 4.7.2: `render_priority=false, sorting_offset=true`), so building the stars threw,
the node was never added, and `_update_daylight` then failed every frame. The "593 stars in view"
figure counted a CPU-side list of intended directions and some of the pixel blobs came from sky
dither. Fixed by using `sorting_offset`, and `_stars_in_view()` now returns 0 unless the star mesh
exists and is visible, so that gate cannot pass on an invisible field again. Check 14 exists
because of this: it failed on the old logs (340-757 script-error lines per run) and passes now.
`build_android.sh` also refuses to export a tree that `validate.sh` rejects, which previously let
a build with an uncompilable UI script ship.

The frame the corrected build actually draws is `docs/tablet-night-after-starfix.jpg` (device
`TABLET_SERIAL`, `check_frame.sh night stars=863`), against `docs/tablet-night-before.png` from before
the sky rework.

`scripts/check_frame.sh` is the objective half of the sky gate (ImageMagick only, no new
dependencies): `moon` (moon-sized blob + 100+ star blobs), `night` (100+ star blobs, ramp must
not invert), `day` (brightens to the horizon, stars off). The pre-rework frames score 4-6 star
blobs and a 0.33 horizon ratio, so the gate fails the old build hard.

Traversal is exercised through the desktop demo because it teleports the player to a cliff face;
the same code path runs on the tablet, where stamina, the HUD band, movement and saves are checked
directly. On-device manual climb/glide with touch is still unverified.

## Dev switches on device

The launcher cannot pass user args and Android 16 refuses `am start` for the non-exported
`GodotApp`, so a debug build also reads dev switches from `user://dev_args.txt`:

```sh
adb -s TABLET_SERIAL shell "run-as com.craftdigital.driftisle sh -c 'echo \"--lookmoon --hour 24.0\" > files/dev_args.txt'"
```

`--npc N` stands you next to resident N, `--talk` opens their conversation and leaves it up,
`--meetall` drives every resident through the real conversation path, `--journal` opens the Field
Journal, and `--lookmoon` frames the moon. The look pass added `--norim` (pillar 2's rim light off, so the
same build prices it in the attribution table) and `--tonemap linear|reinhard|filmic|aces|agx` (the engine's
`TonemapMode`, printed as `was=/now=` because this engine has no Neutral and a mis-read enum must not pass
unnoticed). Phase 2 row 2 added `--novig` (the pillar 9 vignette, now disabled by default), `--nofog` (the
depth haze off, the haze's own floor row) and `--fov <n>` (any vertical FOV on one build, printed as
`AB fov=`), each with an arm in `scripts/prim_ab.sh`. Phase 2 row 3 added `--ramp <exponent>` (the sky
shader's horizon-to-zenith `pow()`, authored 0.450) and `--zenith <0..1>` (darken the noon zenith toward
itself, weighted by `day_k` so the dusk and night ramps are untouched), also armed in `prim_ab.sh`. Both are
measured and **not shipped** - at the spawn framing they buy no dome spread at all, and the sea and land
bands lose about 0.7 points paying for it. Phase 2 row 4 added the storybook material terms: `--terwrap` and
`--propwrap` put the terrain and prop material families on the engine's wrap diffuse
(`diffuse_mode = DIFFUSE_LAMBERT_WRAP`; prints `AB terwrap diffuse=2` and `AB propwrap cached=71 wrapped=57`,
the 14 emissive props excluded as the rim light excludes them), `--folgrad` / `--foljit` turn the canopy
shader's vertical gradient and per-instance value break (`AB folgrad=1 foljit=0 canopies=12`), and
`--tergrad` re-colours the terrain mesh's vertex colours, which is why it is read **before**
`_build_terrain()` - baked colours cannot be changed afterwards. All five default to off, and each has an off
direction (`--nowrap`, `--nofolgrad`, `--nofoljit`, `--notergrad`, printing `AB nowrap diffuse=0`,
`AB nofolgrad=… nofoljit=…`, `AB notergrad`) so a kept look and the row-3 look can be priced against each
other in **one** build instead of two; `scripts/prim_ab.sh` arms each term individually and `row3look` runs
all four off directions together. The build also prints `UPOINT journal=x,y ...` and
`TALKPOINT x y`: the HUD is authored in a 1280x720 base space and stretched by Godot, so the only
reliable tap coordinates are the ones the engine reports (a `wm size` calculation tapped 600 px
away from the button on the first attempt).

`--hour` **pins** the clock every frame (seeding it in `_ready` was gone before the first frame
rendered, which is how several "night" captures turned out to be daytime). `verify_adhoc.sh`
writes and then deletes that file, so a normal launch is never affected.

## Known gaps

- Cloud puffs still show faceted silhouettes at tablet resolution; the alpha fade softened the
  interior, but a genuinely soft outline wants higher-segment puffs or a sprite puff.
- Night reads as bright twilight rather than deep night; the moonlit cloud deck carries most of
  that brightness.
- No bloom or SSAO (mobile renderer defaults); lantern and window lights stay dim at night.
- The distant sea is deliberately detail-free (a mirror), which looks flat in the high aerial dev
  view even though gameplay-distance water reads correctly.
- Trees are cones and rocks are faceted primitives; no authored meshes.
- Bloom is measured and rejected, not untried: `--glow` on the tablet costs 7 fps off a 55 gate
  (56 to 56/49 median, same args, minutes apart) and takes the night star count from 881 blobs to 94
  with the moon dissolving. Details and both frames in `docs/ITEM9-SPEC.md`; `--glow` stays in the
  tree as the instrument that produced the number, off by default and untested by the gate.
- A small white cube was seen floating at the foot of a discovery light shaft in the hollow. It is
  not built by the region code, it was not reproduced deliberately, and it is not fixed - it is an
  open visual question, recorded here so the next pass looks for it instead of assuming the region
  work is clean.
- Journal panel and atlas are functional but visually plain.
- Three regions of place content (61 discoverables against ~125 planned). The harbour has five
  residents with dialogue; Greydown Moor and Wren Hollow have their authored discoveries and
  landmarks but nobody who lives in either of them yet - per-region residents are the next content
  axis, ahead of a fourth region.
- Settings and accessibility exist now (see below); still no pause screen, no localization
  keys, no haptics.
- Store prep is done as far as it goes without a human: listing copy in `docs/PLAY-LISTING.md`,
  five fresh frames in `docs/screenshots/`, version 0.2 / code 2, and `scripts/build_aab.sh`
  producing a 27M debug-signed AAB. What is missing is a release keystore (`keystore/release` is
  empty in `game/export_presets.cfg`), a Play Console account, and a listing. Nothing was submitted,
  bought, or created.
- **Device trap:** the tablet runs on battery, so `svc power stayon` does nothing. When the panel
  sleeps, adb, logcat and fps all keep answering while `screencap` returns the *last composited
  frame*, so screenshot gates can pass on stale pixels. `verify_adhoc.sh` now wakes the panel and
  refuses to judge any frame unless a drag provably moves it (`display_live`).
- **Save trap (found 2026-11-24, cost a player 24 finds for two minutes):** a run's end-of-run
  `force-stop` + restore + md5 check is true for about one second. Android brings the game back to the
  foreground afterwards, `dev_args.txt` comes back empty, and whichever instance is then alive autosaves
  its in-memory state into `files/save_player.json` - which can be a `--fresh` state written over the save
  that was just restored, or a lane session's progress written into the play slot. `verify_adhoc.sh` now
  waits 25 s, force-stops, re-reads `md5sum` inside the profile, and repairs plus `WARN`s if anything
  moved. The rescue copies taken at run start (`./scripts/tablet-save-backup-*.json`,
  `build/save-vault/pre-<TAG>-save_player.json`) are what make it recoverable, which is why they are never
  deleted. Do not run the harness while the tablet is being played by hand.

## Settings and accessibility (verified on tablet `TABLET_SERIAL`)

Five settings, one panel (`SET` in the thumb cluster), saved into the existing save file under a
new `settings` key - format and version unchanged, so older saves still load with defaults:

| Setting | Choices | What it changes |
| --- | --- | --- |
| Text size | small / normal / large | every label in the HUD and panels, scaled from the size it was authored at, so it never drifts |
| Joystick size | small / normal / large | the movement stick's radius, drawn and hit-tested |
| Move with | left / right thumb | which half of the screen drives movement; the thumb cluster and the on-screen hint both swap sides |
| Motion | full / reduced | stills the marker bob, resident sway, birds, lighthouse beam, toast fade and the camera's drift back to level |
| Frame rate | smooth 60 / gentle 30 | `Engine.max_fps`, the battery-and-temperature switch |

Proof, all from one `verify_adhoc.sh` run (`build/verify_item4d.log`, 49 PASS, EXIT=0, check 15
reports zero `SCRIPT ERROR` lines):

- `SETTINGS loaded text=1.00 joy=1.00 right_hand=false motion=false fps=60` at boot; after five
  taps `SETTINGS set fps30 text=1.18 joy=1.20 right_hand=true motion=true fps=30`.
- The panel is proven drawn, not just opened: 1650790 px changed against the same launch's frame
  from one tap earlier, with 13 row buttons reported by the engine; the chosen row visibly
  changed state (242792 px).
- Handedness is behaviour, not a label: `right-thumb mode moves the player from the right side
  (pos=108,2,88 -> pos=124,0,84)` and `left half no longer moves the player
  (pos=124,0,84 -> pos=124,0,84)`.
- Persistence: a relaunch with no dev args boots
  `SETTINGS loaded text=1.18 joy=1.20 right_hand=true motion=true fps=30`, and the reset path
  boots back to defaults afterwards.
- Frames: `docs/tablet-settings.jpg` (panel as opened) and `docs/tablet-settings-changed.jpg`
  (all five changed).

Reduced motion stills the loops that exist to look alive. It never touches movement the player
drives, the day cycle, or anything that carries information, so it is an accessibility mode and
not a quality switch.

## Second region: Greydown Moor (verified on tablet `TABLET_SERIAL`)

A second region exists on the same walkable landmass, north-east across the island's own ridge: a
heather table ringed by its own rim with a single gap, the pass, and a loch scooped out of its
south side. It is reached by walking - no loading screen, no new scene - because every system that
matters (terrain mesh, base map, atlas fog of war, discovery crystals, the journal) already
derives from `Island.height()` and one content array, so the region is geography plus content, not
a new code path.

- `Island.REGIONS` names the regions; `Island.region_at(x, z)` is the single authority for
  membership, asked by the game each frame, by the journal, and by the validator, so the three
  cannot drift apart.
- Twenty hand-written discoveries: the round tower with its top fallen in, the heather circle, the
  shepherd's bothy, the peat fire that has never been let go out, Lochan Grey, the lantern
  causeway, plus views, curios and creatures. `validate_content.gd` now fails a build
  where any region has fewer than 20 discoveries, or where an entry's anchor falls inside someone
  else's region - which is how two island entries (Cliff Edge and the Climber's Gloves) ended up
  walked back to the island side of the rim rather than being quietly mislabelled.
- Authored landmark groups built from the same cylinder/cone/box kit as the harbour's, plus the
  heather field, so the region is recognisable from the rim and does not fork the art direction.
- The Field Journal is organised region first ("Greydown Moor - 0 / 20 found") and every entry now
  says which region it belongs to; the atlas footer names where you are standing and how much of it
  you have recorded.

Device proof, one `verify_adhoc.sh` run (57 PASS, EXIT=0, check 16 still zero `SCRIPT ERROR`):

- `40 entries (isle 20, moor 20), 5 residents, 0 errors`
- the moor's landmarks are in the scene (11-19 03:42:22.151  8559  8599 I godot   : MOOR landmarks=7 heather=281 tufts)
- the game knows the player is standing on the moor (11-19 03:42:24.534  8559  8599 I godot   : REGION here=moor name=Greydown Moor found=0/20)
- a moor discovery actually landed (1 -> 2 found)
- the Field Journal lists the moor and its progress (11-19 03:42:47.578  8559  8599 I godot   : JOURNAL regions isle=1/20 moor=1/20 rows=40)
- the atlas names the region you are in and how much you know (11-19 03:42:56.403  8755  8805 I godot   : ATLAS footer="Greydown Moor  -  1 of 20 found.  Heather upland behind a single pass. Colder, quieter, older.")
- the moor looks like somewhere else (2850170 px differ from the harbour at the same hour)

Harbour frame rate with all of this in the build: fps=57.

Frames: `docs/tablet-moor.jpg` (standing at the round tower) and
`docs/tablet-moor-journal.jpg` (the journal listing the moor). Validator line: `40 entries (isle 20, moor 20), 5 residents, 0 errors`.

## Performance at the harbour with everything in the build (verified on `TABLET_SERIAL`)

Measured on the same tablet as the rest of this file (2944x1840, landscape, arm64, 30 fps mode off),
after the night sky, the five residents, the settings layer and the whole of Greydown Moor were in
the build. The device gate reads `PERF` lines out of the game's own log and fails the run if the
harbour sample drops below 55 fps, so this number is re-measured on every future change rather than
being a note that goes stale:

- harbour, daytime, all effects on: **57-58 fps**, sampled twice per run (the boot `PERF` line and
  the daytime check after the sky relaunch), measured the same way on the moor build, the
  version-0.2 build and the three-region build. Target 55+, gate threshold 55.
- **The daytime gate was raised from 50 to 55 on 2026-11-19, not loosened.** The contract says the
  harbour holds at least 55 and the committed check was enforcing 50; observed values across the five
  green runs before the change were 58, 56, 57, 58, 56, so the check now enforces the number the
  contract names. Margin is 1 fps, which is written into the script comment along with the instruction
  that a FAIL here is a regression to fix rather than a threshold to lower.
- The boot `fps=` sample is **not** a performance gate: it is taken while the world is still streaming
  in and only proves the engine is running (threshold 30). The harbour number the contract cares about
  is check [12]. Both are labelled in `scripts/verify_adhoc.sh` so the two numbers cannot be confused.
- The moor was not sampled separately: the contract names the harbour, and that is what the gate
  measures. What the region adds is build-time geometry (one more height field, static meshes from
  the existing kit), not per-frame work, so it is not expected to move the number - but that is an
  expectation, not a measurement, and it is written as one.

No optimisation pass was needed, which is worth stating so nobody goes looking for a commit that
does not exist. What keeps the cost flat is structural: the terrain and the moor's landmarks are
static meshes merged at build time, the sky is one surface with a shader, stars are a single
MultiMesh, heather and grass are MultiMesh instances, and reduced motion multiplies existing
animation rates instead of adding a second code path.

## Play internal-track prep (0.2, code 2) - packaging proven, upload blocked

`scripts/build_aab.sh` runs the content/script validator first and refuses to package a broken
build, flips the preset to AAB for one export and restores it afterwards, caps the export at 12
minutes so a hung export cannot stall the pipeline, then opens the bundle and reports what is
actually inside it:

- artifact: `game-release.aab` (27M, 28,654,979 bytes, 158 entries, `BUNDLE-METADATA` present,
  `base/manifest/AndroidManifest.xml` present), **debug-signed**, native libs: arm64-v8a.
- **The artifact was rebuilt from current HEAD (`045e492`), and it had to be.** The AAB described
  when store prep was committed was produced at 03:57, which predates Wren Hollow: the documented
  artifact did not contain the third region, and the docs did not say so. `build/aab_rebuild.log` is
  the rebuild - validator first (`61 entries (isle 20, moor 20, hollow 21), 0 errors`), then export,
  then the self-report above. What is *not* claimed: any proof read out of the bundle itself. Poking
  at it with `unzip -p ... | grep` for "Wren Hollow" or `hollow_mill` finds nothing, because the
  exported scripts and PCK payload are packed, not plain text, so that probe is inconclusive rather
  than reassuring. The guarantee is procedural: the same tree that validate.sh and the device gate
  just passed is the tree the exporter read.
- Installed on the test tablet and verified there: `adb -s TABLET_SERIAL shell dumpsys package
  com.craftdigital.driftisle` reports `versionCode=2 minSdk=24 targetSdk=36 / versionName=0.2`. That
  dump is from the store-prep run, when the gate had 16 checks and gave 57 PASS. The gate is now 17
  checks and the newest green run on this same tree is `build/verify_gate55.log` (68 PASS, EXIT=0,
  day fps 56 against the enforced 55); the version on the tablet has not needed to change since.
- The same APK measured with `aapt2 dump badging` declares **no `uses-permission` entries at all**,
  which is what makes the privacy declaration in `docs/PLAY-LISTING.md` ("data is not collected",
  nothing transmitted) a fact about the artifact rather than an intention.
- `version/name` 0.1 to 0.2, `version/code` 1 to 2: an internal track
  refuses to replace a build with the same or lower version code, so this is the step that makes a
  future upload possible rather than cosmetic.
- `docs/PLAY-LISTING.md`: title, short and full description, category, IARC self-assessment,
  privacy declaration ("data is not collected": no analytics, no ads, no accounts, no network
  permission, saves in app-private storage) and internal-track testing notes. Every claim there is
  behaviour the tablet build has today, with the device gate as the evidence.
- Four fresh frames for the listing in `docs/screenshots/`: `harbor-day.jpg`, `night-sky.jpg`,
  `greydown-moor.jpg`, `settings.jpg`.

**The exact blocker, and it is a human step:** `game/export_presets.cfg` has no release keystore
(`keystore/release`, `keystore/release_user`, `keystore/release_password` are all empty) and the
only key on this machine is `~/.android/debug.keystore`. So the bundle above is signed with
the debug key and Play would reject it. Producing an uploadable artifact needs a release keystore
created and backed up outside the repo, with the passwords injected at export time rather than
committed. No Play Console account was created, nothing was submitted, nothing was bought, and the
debug-signed artifact is left in `build/` (gitignored) rather than handed round as if it were
shippable.

## Third region: Wren Hollow (verified on tablet `TABLET_SERIAL`)

A low freshwater bowl on the south-west flank, thirty-two metres of its own ground with the island's
only fresh water in the middle of it. Where Greydown Moor is upland you climb onto through one gap,
the hollow is ground you walk down into from any side: wet floor, bracken, hazel and alder on the
slopes, and the nine sour apples of an orchard nobody drinks the juice of. It is the third region,
built on the same machinery as the second: `Island.REGIONS`, one `region_at()` authority, the same
content array, the same journal and atlas - so the work was geography, twenty-one authored places
and seven authored landmark groups, not a new code path.

- Twenty-one hand-written discoveries (`region: "hollow"`), placed on two rings around the tarn -
  eight at 16 m, thirteen at 30 m - so spacing comes from construction rather than from eyeballing a
  map, and the one exception is said out loud in the data: the pool's own crystal is hand-set on the
  shore, because a ring position put it sixteen metres up the bank.
- The validator caught the collision the moment the region existed: three island entries (Standing
  Stones, the Cloak, Pip's Rabbit) had anchors inside the new boundary. Rather than loosen the rule,
  the region's membership radius was cut to 32 m while its flattened floor reaches 42 m, so the
  places stand on the floor and no entry belongs to two regions.
- Landmarks from the same kit as the harbour and the moor: a mill whose wheel still hangs on its
  axle with every other paddle missing and its sluice still oiled, a staithe leaned over the water,
  nine stones with the cart track through the ring, a cold forge, the orchard, the owl oak, a well
  head with a cup nobody takes, a log bridge, stones at the water's edge, 761 bracken puffs that
  sway, and 148 alder crowns ringing the tarn. The wheel is deliberately incomplete because the
  discovery text says half its paddles are gone: the first pass built a whole wheel, which made the
  sentence wrong on screen, and the 900 bracken asked for in the code becomes 761 on the ground once
  the lake and the banks clip them.

Device proof, one `verify_adhoc.sh` run (68 PASS, EXIT=0, 17 checks, zero `SCRIPT ERROR`):

- `all three regions carry their content (11-19 05:13:55.134  4472  4517 I godot   : REGIONS isle=20 moor=20 hollow=21)`
- the hollow's landmarks are in the scene (11-19 05:13:55.134  4472  4517 I godot   : HOLLOW landmarks=9 bracken=761 tufts alder=148 crowns)
- the game knows the player is standing in the hollow (11-19 05:13:57.785  4472  4517 I godot   : REGION here=hollow name=Wren Hollow found=0/21)
- the hollow had nothing recorded before this walk (11-19 05:13:57.785  4472  4517 I godot   : REGION here=hollow name=Wren Hollow found=0/21)
- a hollow discovery actually landed (2 -> 5 found)
- the hollow looks like somewhere else (2876830 px differ from tab_set_base.png); the hollow looks like somewhere else (3485510 px differ from tab_moor.png)
- the Field Journal lists the hollow and its progress (11-19 05:14:42.197  4662  4707 I godot   : JOURNAL regions isle=1/20 moor=1/20 hollow=3/21 rows=61)
- the atlas names the hollow you are standing in (11-19 05:14:51.963  4844  4895 I godot   : ATLAS footer="Wren Hollow  -  3 of 21 found.  A wet, wooded bowl with the island's only fresh water in the middle of it.")

Harbour frame rate with all three regions in the build: day fps=58 with the new sky.

Frames: `docs/tablet-hollow.jpg` and `docs/tablet-hollow-journal.jpg`.

A third frame was taken on purpose at the mill (`--at -76.8,60.0`, the discovery's own anchor, in
`docs/tablet-hollow-mill.jpg`) because the tarn-shore teleport the gate uses never puts the mill in
shot, and looking at it found two real defects, both now fixed: the wheel's lowest spoke sank into
the bank, so the wheel hangs at 2.02 m instead of 1.7 m over a pit that stayed in the build - two stone cheeks and a dry bed, because a wheel raised off bare ground with nothing under it reads as a floating bug rather than a machine that stopped, and the discovery text still said the wheel
was gone when the build had just grown a whole one - the text now says half its paddles are missing
and every other rim slot really is empty on screen. The same review saw a small white cube floating
at the foot of a discovery light shaft. That marker is not built by the region code and was not
chased in this pass, so it is written down as an open visual question in Known gaps rather than
claimed fixed.

Honest ending on the mill itself: three corrections in a row (whole wheel -> contradicted the text,
raised off the bank -> read as floating, raised plus a stone pit -> the wheel still reads from the
standing angle as stuck into the corner of the box rather than turning in a pit) is my stop rule, so
placement work stops here. What is committed is device-verified (`build/verify_item8h.log`: 17 checks,
68 PASS, EXIT=0, no `SCRIPT ERROR`, harbour 58 fps) and no longer contradicts its own text; what is
left is a placement pass done *with the camera moved* - wheel further off the wall and down toward its
bed - which is geometry judgement, not a check the gate can decide. `docs/ITEM9-SPEC.md` carries it.

## Next steps, in order

1. Keep `./scripts/verify_adhoc.sh` green on every build from here. Newest run: 17 checks,
   68 PASS, EXIT=0 (`build/verify_item8h.log`).
2. ~~Soft clouds and a real night sky~~ done; the star field that claim rested on was rebuilt
   properly this pass, and check 14 now guards every future build against that class of error.
3. ~~Residents + dialogue for the harbor (5 NPCs)~~ done, tablet-verified.
4. ~~Settings + accessibility~~ done, tablet-verified: text size, joystick size, handedness,
   reduced motion and a 30 fps mode, saved in the existing save file and re-applied on boot.
5. ~~Grow content toward 60+ discoverables~~ done: 61 entries in three regions (Drift Isle 20,
   Greydown Moor 20, Wren Hollow 21), each region validator-gated at 20 and each entry checked that
   its anchor really sits in the region it claims.
6. Next content axis is people, not a fourth region: the moor and the hollow have nobody who lives
   in them, so `RESIDENTS` needs to become per-region content with the same validator rules.
7. Store: the human step is a release keystore outside the repo (see "Play internal-track prep").
   Play Console internal track, then the 12-tester closed test (needs 14 days).
8. Remaining art axis (authored trees, bloom worth paying for) is specified in
   `docs/ITEM9-SPEC.md`, including the measurement that has to happen before any bloom is enabled.
   Update: the bloom half of that has since been measured on the tablet and rejected (56 to 49 fps
   median, night stars 881 to 94), so what is left of item 9 is the authored-trees half and, if the
   lamps still need a read, a cheap emissive sprite instead of glow.

## Four-ability progression: swim and lantern (code complete, tablet proof pending)

The plan's four abilities were climb and glide with gear in the world, and nothing else. This
pass adds the other two as carried gear and the rules that make them matter.

* **Snorkel / swimming.** Water depth is read from the height field, not from trigger volumes, so
  every channel and reef on the island obeys one rule: waist-deep is walkable, deeper is either
  swimming (with the snorkel) or being put back on the shore with a reason said out loud.
  Swimming costs no stamina and floats the chest at a fixed line, so looking down at a reef is
  what you are doing, not surviving. Nothing can drown you here.
* **Lantern.** One warm short-range light, deliberately dim, that lights itself at dusk, in deep
  water and under a roof of rock. No screen switch competing with the joystick.
* **Finds can now require an ability** (`needs: "swim" | "lantern" | "climb" | "glide"`). The
  requirement is tested before anything is recorded, and the player is told what they are missing
  in the island's language, so a locked find teaches instead of frustrating.
* **Saved state.** Gear, per-resident story steps and world flags now persist as new keys in the
  same version-1 save. Old saves simply have none of them; a save from this build still loads in
  an older game. Values are type-checked on load, as the settings already were.
* **Six stamina capacity upgrades** (+12% each) exist as finds; a restored save cannot buy one
  twice.
* **`Atlas.region_pct(region)`** is the number the summit gate will read. It samples the fog mask
  inside each region's disc and only counts a pixel when `region_at()` agrees it belongs there, so
  overlapping discs cannot double-count ground.
* **`survey_complete()`** (every region past 60% mapped, lantern in hand) is one function, read by
  the summit gate, the boot report and the atlas footer, because a second copy of that rule is how
  a gate gets quietly loosened.

Evidence: `docs/evidence/progression-systems.txt` (validate green, survey percentage starting at
zero and rising only where ground was walked, one `TRAVERSE deep-block` on the shore without the
snorkel, one `TRAVERSE swim` at the float line with it, zero script errors).

Bug worth remembering: the first version of the percentage compared fog pixels with an
approximate colour match. RGBA8 quantises the parchment fill, so *every unread pixel counted as
explored* and a brand-new save printed `mapped isle=100% moor=100% hollow=100%` - the summit gate
would have been standing open. It now compares packed bytes against the fill pattern read back
from the image, and `game/tools/depth_probe.gd` is the regression check.

Not claimed: that a player can find the snorkel or swim a real route (the lake region does not
exist yet), and nothing in this section has been run on the tablet.

## Harbour: the first five minutes (2026-11-20, commit a150031, device TABLET_SERIAL)

Art direction pass only: no new gameplay, no new regions, global bloom still off, save format and
progression untouched. Evidence in `docs/evidence/before/harbour/` and `docs/evidence/after/harbour/`,
each with a `build.txt` naming the exact APK it came from.

**What changed and why.** Filmic tonemap plus a contrast 1.06 / saturation 1.14 adjustment pass; warm
horizon palette with the sunset window driven by the sun's own elevation; sun energy 0.55..1.35 with a
golden-hour lift and an ambient dip so the warm key lands on the ground; shadow disc 5 to 2 degrees
(the old shadows were "ambient-occlusion smudges"); grass `0.40, 0.53, 0.25` with `0.10` mottle split
across two wavelengths; a new harbour lamp at 113,90 with one warm light; Maren moved to 110,91, beside
the lamp she keeps; the spawn heading turned from the hillside to the dock, the wreck and the sea; the
moored boat seated on the water with a small cream sail on its existing mast; find markers sized by
kind and light shafts gated to 46 m (109 visible shafts at spawn became 4); touch look 0.0055 to
0.0032 rad/px, so a 180 degree turn costs a third of the 2944 px panel instead of a fifth.

**Maren's position was decided by the harness, not by taste.** At the first attempt, 112,91, the
knowledge-free clip walk - a player who does not know where anyone is, walking forward and turning -
ran the whole 80 seconds and reported `no 'NPC met'`. At 110,91 it meets her inside the first rounds.

**Measured on the tablet, `low_power=0`, same scripted touch walk (spawn to dock head and back, camera
heading pinned by `--face 122,96`):**

| | samples (streaming excluded) | median | min | max | route |
|---|---|---|---|---|---|
| before (9813214 worktree) | 13 | 60.0 | 59 | 61 | 105,2,88 -> 104,2,88 |
| after (a150031) | 14 | 59.0 | 55 | 60 | 104,2,88 -> 104,2,88 |

The whole pass costs one frame; the gate is 55. The fullscreen grade is separately priced at 1 fps by
the new `--noadjust` switch, which is the only reason it is allowed to stay.

**Clip gates, both beats, both builds.** Before: `NPC met res_maren total=1/10` (tap proof
`NPC open res_maren`) plus the engine's `found` counter rising 0 -> 1. After: the same meeting plus
`FOUND dock total=1/125`. The check FAILS without an `NPC met` line; `found=1` alone is not a
conversation, and the first version of the clip used horizontal swipes, which - the stick being
screen-relative - meant the harness had been *strafing* for weeks and calling it a walk.

**Frames.** Day and dusk from the same standing spot on both builds, every shot asserting
`SAVE lane=harborpass` and its `CLOCK pinned hour=`. The dock pair is mechanically matched in heading
as well as position: both builds log `FACE at=(122.0, 0.0, 96.0) yaw=4.275..4.281 pitch=0.30`. The
spawn pair deliberately differs in heading - turning that first view toward the harbour *is* the
change - so it is a composition comparison, not a lighting one. A blind read of the matched dusk pair
confirmed: long directional shadows now ground every object, the lamp reads as a light instead of a
grey pole, the eye lands on one lit cluster instead of wandering, and the warm key reaches the ground
instead of staying in the sky.

**Still wrong, and worth the next pass.** The broad ground plane is still a flat, cool matte sheet:
the lamps cast no visible warm pool or falloff onto the sand, so at dusk the point lights read as
emissive stickers above an unlit floor and the frame keeps a colour-temperature split (warm sky, muddy
foreground). Warm bounce or a lamp light-pool is the highest-value remaining change. Separately, and
measured only on the after build: **standing in the sea at the dock head drops to 46-52 fps**
(`draw=377`, camera at water level) where the planks hold 60. Not attributed to this pass, but the
harbour invites players to that water.

**Player save: what happened, and the guard that came out of it.** Reinstalling a pre-change build to
measure the baseline overwrote the play save once - that build has no `--lane`, so its `--fresh` test
run was the player lane, and 17 finds and 74 days became a 2-find test save. It was restored from a
copy the harness had already pulled (`found=17, day=74`, device md5 back to
`a4c22fadab8e0b081908f0e26e55242a`, verified by pulling the file back). `scripts/harbor_pass.sh` now
rescues the save to `build/save-vault/` before it touches the device, launches once *without* `--fresh`
to probe whether the installed build honours `--lane`, and aborts - restoring the save - if it does not.
That probe fired for real on the pristine 9813214 build today and refused the capture; the run in the
table above is from the same worktree plus boot-time argument scaffolding, documented in
`docs/evidence/before/harbour/build.txt`. Since then every pass reports `PASS player save untouched`.

**Not done, corrected 2026-11-24 (owner, round 2):** the hazard described below was **fixed in
`d65a9aa`** (11-23 20:13). `scripts/verify_adhoc.sh` now loops `for SV in save.json save_player.json`,
backing up both before `pm clear` (lines 29-35) and restoring both with an md5 verify plus a 25 s
re-check (lines 434-470). The suite has since run twice in this goal with `VERIFY_EXIT=0` and both saves
restored md5-matched, so `verify_adhoc.sh` is **not blocked** and is scheduled for the Phase 3 exit with
the tablet idle. This paragraph is kept as history because the comment inside the script still narrates
the old bug. Also untouched by request: night sun and moon behaviour.


## 2026-11-24 evening - phase 2 row 5: one look fix shipped, one mechanism measured dead

- **Shipped:** the sea-line merge. `seam_k` defaults to 1.0 in the water shader, so the unflagged build
  carries it; `--noseamerge` (arm in `scripts/prim_ab.sh`) A/Bs back to the authored snap. Proved on the
  tablet from a run with **no** row-5 flags: the y=234 row step falls from 2.46 (8.4x the frame median)
  to the frame's ordinary 1.18 (3.8x), matching the `--seamerge` capture to two decimals. Evidence
  `docs/evidence/polish/p2row5shipped/`.
- **Measured dead:** wet sand in the terrain's vertex colours. The band paints 2,310 of 42,384 vertices
  with one tinted vertex 0 m from a camera parked on the beach, and the ground under that camera moves
  0.19 grey levels. Forced to full weight (`--wetbold`, albedo 0.90 -> 0.44) it moves 1.11 near and 2.58
  mid-frame, and the near band's mean colour changes by one grey level. The vertex-colour path has about
  two grey levels of headroom at this exposure, so no authored band there can read; the next attempt
  belongs in the water shader, where the same pixels already move by up to 61. Evidence
  `p2row5wet-wetflat/`, `p2row5ctl-wetflat/`, `p2row5bold-wetflat/`, `p2row5wetband2/`.
- **Measured, not shipped, owner's eye:** `foam_k` (the shoreline lattice). It removes the lattice and
  leaves the foam line broken instead of continuous. Default stays 0.0.
- **Gates:** `./scripts/validate.sh` exit 0 `VALIDATE OK`; `scripts/tools_selftest.py` 23/23;
  `./scripts/build_android.sh` exit 0 `BUILD OK`; five device runs this pass, save md5
  `20d6580533e3ac9e6a62ed5a01e0e379` unchanged on each, `dev_args` cleared, no mp4 staged.
- **`verify_adhoc.sh` is not blocked (owner ruling, round 2).** I recorded it as blocked on the hazard
  note above and that was wrong: the note is stale, the two-save rescue landed in `d65a9aa`, and the suite
  has already passed twice in this goal with `VERIFY_EXIT=0` and both saves md5-matched. Corrected above.
  It runs at the Phase 3 exit with the tablet idle. If the rebuilt day gate (`391215d`) moves the clip or
  ramp verdict, fix the gate or record the number; do not report EXIT 0 as blocked.
- **Owner decisions, round 2 (24 Nov).** `foam_k` is not shipped and organic continuous foam is deferred to
  the next milestone. Both open look items in `docs/QUESTIONS.md` - the canopy `light()` wrap and the
  vertex-coloured prop mesh rebuild - are declined for this goal and kept as milestone-2 candidates. The
  player save reference is now `20d6580533e3ac9e6a62ed5a01e0e379`, moved by the owner playing 15:23-16:40 (day
  76 to 81, found 17 to 24, met `res_nettle`, quest `res_nettle/reading_the_air`, ability `stamina_2`);
  nothing to restore, per-phase md5 check continues. The untracked root `AGENTS.md` belongs to another
  session and stays uncommitted. Phase 3 then 4 in the owner's order (camera-while-walking and two-finger
  taps; coyote time, stick deadzone, run threshold or toggle; gamepad through `InputMap` with focus
  navigation; controller glyph switching; HUD legibility; parchment/journal and phone-aspect last), one
  commit per item, with a fit report for items d-f at turn 15.
