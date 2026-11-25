# Drift Isle: repository agent instructions

A cozy, no-combat island exploration game for Android tablets (Godot 4.7.2, GDScript, Mobile renderer). The world is assembled procedurally at load from a fixed seed in `game/scenes/world.gd`.

This file is the shared entry point for all coding agents (`omp`, Hermes, Claude Code, Codex) so repo knowledge and hardware rules stay synchronized across sessions.

## Read first (single source of truth)

- `docs/STATUS.md`: master build status, verified metrics, dev switches, and latest `verify_adhoc.sh` run.
- `docs/POLISH-BRIEF.md` and `docs/POLISH-REPORT.md`: active polish work order, owner decisions, and measured tables.
- `docs/AGENT-RULES.md`: project rules and desktop/content commands.
- `~/.hermes/skills/driftisle-frame-budget/SKILL.md`: extended perf history and past falsified hypotheses (when available on this host).

Always update `docs/STATUS.md` (and `docs/POLISH-REPORT.md` during polish passes) at the end of a milestone so the next agent session, whether `omp` or Hermes, starts from disk truth rather than chat memory.

## Target hardware and budgets

- Tablet: Lenovo Idea Tab Pro (`TB373FU`), Android 16 / API 36, Mali-G615, adb serial `TABLET_SERIAL`, 2944x1840.
- Frame budget: 60 fps target (55 fps hard harbour gate), ~230k primitives, ~100 draw calls, <250 MB VRAM, <200 MB download.

## Canonical commands

| Task | Command |
| --- | --- |
| Validate content, script parse, headless world boot | `./scripts/validate.sh` |
| Self-test frame-budget scripts (no tablet) | `python3 scripts/tools_selftest.py` |
| Build debug APK | `./scripts/build_android.sh` |
| Full device verification suite | `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` |
| A/B attribution run on tablet | `DEVICE=TABLET_SERIAL DUR=90 OUT=docs/evidence/polish/<name> W=build/<run> CONFIGS="base ..." ./scripts/prim_ab.sh` |
| 15-min real touch walk on tablet | `OUT=docs/evidence/polish/<name> ./scripts/audit_probe.sh session` |
| Run on Mac (desktop) | `./scripts/run_desktop.sh` |

## Non-negotiable safety and device rules

1. **One process on the tablet at a time.** Never run `adb`, installs, `logcat -c`, or probes while another gate or attribution run is in flight (including across `omp` and Hermes). If a suite step flips PASS/FAIL with no code or save change, suspect a colliding instance and re-run clean before diagnosing.
2. **Save safety is per-run invariance.** Every test launch must use `--fresh --lane <lane>`, prove `SAVE lane=` in logs, and verify `files/save_player.json` md5 before and after (`adb exec-out run-as com.craftdigital.driftisle cat files/save_player.json | md5`). Never delete rescue backups (`scripts/tablet-save-backup-*.json`, `build/save-vault/`). Note that Android can foreground the app after a run and autosave over a restored file; `verify_adhoc.sh` enforces a 25 s post-restore re-check.
3. **Never pipe a gate into `tail`/`head` in a `&&` chain.** Without `set -o pipefail`, `./scripts/validate.sh | tail -1 && ./scripts/build_android.sh` hides failures and installs a stale APK. Redirect to a log file (`> build/v.log 2>&1`) or enable `set -o pipefail`.
4. **One logcat collector per shell command.** Chaining `prim_ab.sh` and `audit_probe.sh` in one command truncates session logs. Always record battery level (`dumpsys battery | grep -m1 level`) and clock alongside perf runs.
5. **Tracked evidence only.** Commit suite logs and attribution tables as text under `docs/evidence/polish/` (never cite gitignored `build/` paths to support a claim). Copy `.tsv` rows verbatim; do not transcribe numbers from memory. Keep videos untracked.
6. **Separate observations from hypotheses.** Report measured values directly; label any unmeasured explanation as an unmeasured hypothesis. After context compaction, re-read exact target lines before patching files or skills.
7. **Do not touch generated or excluded paths.** Never edit `game/.godot/`, `game/android/build/`, `build/` contents by hand, or keystores. Leave the seven pre-existing modified `docs/tablet-*.jpg` files untouched unless explicitly instructed.

## Engine and measurement facts (Godot 4.7.2)

- **Measure on the tablet before cutting.** Static reads missed the biggest wins (shadow pass bills ~64% of in-frame primitives; HUD holds ~133 MB / 62% of VRAM; sky and color grade are negligible).
- **Never guess Godot 4.7.2 API names.** Probe headless with `/opt/homebrew/bin/godot --headless --path build --script x.gd` (or headless `--path game --quit-after 120 -- --fresh --lane <lane>` for world assembly checks).
- **GLSL comments in `.gd` strings:** Shaders embedded in `.gd` strings must use `//`, never `#` (GLSL tokenizer rejects `#`). `validate.sh` boots the scene headless to catch parse/tokenizer errors, while GPU compile errors still require the tablet.
- **Dev switches (`game/scenes/world.gd`):** Every new switch must print a self-verifying `AB <name>` line in the log, have an arm in `scripts/prim_ab.sh`, and leave the `base` row byte-identical when unset.
- **Measurement traps already established:**
  - `--demo` sits stationary at `pos=0,30` after ~10 s; use `scripts/audit_probe.sh session` to test full-island movement and south-coast dips.
  - `--at` slides onto dry standing ground and cannot reach the wading state (`y=-1`); check `DEVAT player=(...)` before comparing frames or parked rows.
  - `--grassoff` hides all MultiMesh layers under 500 instances (including trees); treat it as a cost instrument, not a grass-only toggle.
  - `PERF` lines are integer-valued: `PERF fps=(\d+) draw=(\d+) prim=(\d+) vram=([\d.]+)`.
  - Frame dips are not primitive-bound; distance-culling MultiMesh canopy with `Self` fade was tested and falsified (raised draws and worsened dips).
  - `check_frame.sh day` samples by sky geometry (`sky_high`, `sky_low`, `dome_ramp`) relative to the detected horizon row; missing horizon (`fallback=1`) is an automatic FAIL.
  - Run `python3 scripts/tools_selftest.py` after editing any file in `scripts/`.
