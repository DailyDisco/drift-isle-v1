# Drift Isle 1.0 plan

This is the entry point. The plan is two documents:

- `docs/ROADMAP-1.0.md`: 18 milestones from baseline to launch. Each has work,
  acceptance, stop rules, and a paste-ready `/goal` block.
- `docs/DESIGN-1.0.md`: the cozy slice-of-life design bar, including the ideas
  borrowed from other games.

Read `Current milestone` in `docs/ROADMAP-1.0.md`. It is the only progress marker.
Start at [M0](docs/ROADMAP-1.0.md#m0-baseline-reconciliation-and-the-10-contract)
if it still reads `M0`.

From this repository, start a fresh terminal session with your local model
(`hermes --cli` for the classic Hermes terminal). Stop any active Hermes `/loop`
with `/loop stop`. Paste the current milestone's entire **Paste as `/goal`** block
as one message. Do not paste the Markdown fences. `/goal show` displays the contract.

In omp, use one fresh interactive goal from this directory, with your configured
local model selected:

```sh
omp --goal "Execute M0 only. Read PLAN.md and docs/ROADMAP-1.0.md sections 0, 2 and M0. Apply every M0 acceptance and stop rule; do not start M1."
```

Read first: `docs/AGENT-RULES.md`, `docs/STATUS.md`, and the milestone's own section.

M0 needs an idle USB tablet and verified save backups before the device gate, which
clears app data. No gameplay edits, publishing or spending. Stop after 20 continuation
turns. Advance `Current milestone` only after the acceptance evidence is complete.
