# Run the plan with a local Qwen Flash Next

This is the working method behind Drift Isle 1.0. A larger model wrote the plan; a local model executed it one roadmap milestone at a time through omp goal mode. This document records what was used and how to point omp at an equivalent local endpoint.

The plan itself is [PLAN.md](../PLAN.md), [ROADMAP-1.0.md](ROADMAP-1.0.md) and [DESIGN-1.0.md](DESIGN-1.0.md). The game is described in the [README](../README.md).

## What was used

| Item | Recorded value |
|---|---|
| Model | `Qwen3.8-Flash-Next` |
| Quant | EXL3 `4.18bpw_h6_ng8` |
| Server | ExLlamaV3 through TabbyAPI |
| Hardware class | Four RTX 3090s, tensor parallel |
| Context | 262,144 tokens |

Sources: the annotated tag `qwen-flash-next-bpw4.0` is the historical M14d marker; the machine notes for the 2026-11-30 runs record the loaded build as EXL3 `4.18bpw_h6_ng8` on four RTX 3090s with a 262,144-token context; and [evidence/m14d/acceptance.md](evidence/m14d/acceptance.md) and [evidence/m14e/acceptance.md](evidence/m14e/acceptance.md) both name the executor as omp with local Flash-Next only.

That was the setup for this project. Any OpenAI-compatible server that can hold a long context and call tools can be used instead. Results will differ.

## Where the weights come from

The weights are not shipped in this repository. The model is `Qwen3.8-Flash-Next`; the quantized build used here was EXL3 `4.18bpw_h6_ng8`. This repository records no public download location for those exact weights, so obtain the model from its publisher and produce or obtain an EXL3 build of comparable size with your inference stack. Do not treat the quant name as a download URL.

## Serve the model

Start TabbyAPI with ExLlamaV3, load the EXL3 model, and expose its OpenAI-compatible API. Use TabbyAPI's own documentation for its configuration file and launch flags; this repository does not pin them.

The endpoint must answer `GET /v1/models` and accept `POST /v1/chat/completions`. The examples below assume it is reachable at `http://localhost:5000/v1`. That URL is a generic placeholder, not a recorded address.

## Point omp at the endpoint

omp reads custom providers from `~/.omp/agent/models.yml`. The syntax below is the keyless local provider form from omp's provider documentation.

```yaml
# ~/.omp/agent/models.yml
providers:
  local-qwen:
    baseUrl: http://localhost:5000/v1
    api: openai-completions
    auth: none
    models:
      - id: Qwen3.8-Flash-Next
        name: Qwen3.8-Flash-Next (local)
        contextWindow: 262144
        maxTokens: 65536
```

The model `id` must match the id the server reports. If your server requires a bearer token, replace `auth: none` with a key entry that names an environment variable, and set that variable before starting omp.

Check that omp can see the model:

```sh
omp models find Qwen3.8-Flash-Next
```

Then start a session on it:

```sh
omp --model local-qwen/Qwen3.8-Flash-Next
```

The recorded client default was a 65,536-token output reserve. The `maxTokens` value above records that; lower it if your server or hardware needs a smaller ceiling.

## Run the plan, one milestone per goal

[PLAN.md](../PLAN.md) is the entry point. The only progress state is the `Current milestone` line at the top of [ROADMAP-1.0.md](ROADMAP-1.0.md). When a milestone passes, the executor changes that line to the next milestone and commits it with the milestone. Do not keep state anywhere else.

Start with M0. This is the command PLAN.md gives, with the model added:

```sh
cd cozy-explorer-game
omp --model local-qwen/Qwen3.8-Flash-Next \
  --goal "Execute M0 only. Read PLAN.md and docs/ROADMAP-1.0.md sections 0, 2 and M0. Apply every M0 acceptance and stop rule; do not start M1."
```

`--goal` starts a fresh interactive goal. Keep one milestone per goal and never ask for two.

Every milestone section ends with a **Paste as `/goal`** block containing `verify`, `constraints`, `boundaries` and `stop when` lines. Those blocks are written for a terminal that accepts a multi-line goal contract. In omp, pass one objective that names the milestone, points at sections 0, 2 and the milestone section, and asks for the full acceptance and stop rules, as the M0 command above does. Do not paste the Markdown fences.

After a milestone passes:

1. Confirm every acceptance item has evidence.
2. Update `docs/STATUS.md` and set `Current milestone` to the next milestone.
3. Make one commit on `main`.
4. Start a new goal for the next milestone.

The standing rules in roadmap section 2 apply to every milestone:

- **Save safety.** Back up the player save and the legacy save before any device work. The device gate runs `pm clear`, so verify the vault copies first and their MD5s again afterward.
- **Performance floor.** Measure on the same device and route with the same settings. The hard gates are fps median at least 58, primitive median at most 230k, and VRAM below 250 MB. A 30-minute soak is the release check.
- **Scope discipline.** One milestone, no extra features, no new content outside the milestone.
- **Evidence.** Put device evidence under `docs/evidence/<milestone>/`. Every number in a report names the log or frame it came from.
- **Stop rules.** Stop if the tablet is unavailable, if the player save MD5 changes and the restore fails, after two failed corrections to the same issue, or at 20 continuation turns. Write the handoff instead of claiming done.

The roadmap also asks for an artifact on every continuation turn and a reachability report at turn 10. In omp, `--max-time` caps elapsed time, not turns; the 20-turn cap is the executor's rule.

## Device and owner boundaries

M4 is the only milestone in the index marked as needing no device. Every other milestone names an Android device, and the device gate is not optional evidence.

- **M0 through M3 and M5 through M14e** need an Android tablet on adb. M0 is the first gate; it clears app data, so back up saves first.
- **M6** includes a physical controller walkthrough. In this project it was deferred to M15 because no controller was paired; the injected gamepad path and the padtest still ran.
- **M15 and M16** need the owner as well as the device. M15 needs an upload keystore and a Play Console account, then a closed test. M16 needs the owner to submit the production release.

Do not let the executor invent credentials, create a Play account, spend money, or publish. Those are owner actions.

## Replay from the start

The tag `m0-baseline` is a lightweight tag on commit `062c83a`, the commit where M0 closed. At that commit the roadmap reads `Current milestone: M1`. The tree before M0 is its parent, `a96091d`, where the roadmap reads `M0`.

```sh
git cat-file -p m0-baseline     # the M0 completion commit and its message
git show m0-baseline^:docs/ROADMAP-1.0.md | head -6
```

To replay the whole sequence, check out `a96091d` in your own clone and run the M0 goal. To replay from M1 onward, check out the `m0-baseline` tag. The M14d tree is tagged `qwen-flash-next-bpw4.0`, and the later milestone commits are on `main`.

## Honest caveats

- Results depend on the model, the quant, the server and the hardware. A smaller context, a smaller quant, or fewer GPUs will change how much a single goal can finish.
- The device milestones need a real Android tablet on adb. Emulators were not used as evidence here.
- The model does not replace the acceptance bars. Each milestone is done only when its gate, frames, logs and numbers exist.
- Agent runs can fail in ordinary ways: a dropped wireless adb connection, a sleeping tablet, a stale save lane, or a harness bug. The evidence files record those failures instead of hiding them.
