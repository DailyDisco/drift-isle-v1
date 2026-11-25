# Drift Isle 1.0 plan

This is the entry point. The plan is two documents:

- `docs/ROADMAP-1.0.md`: 18 milestones from baseline to launch. Each has work,
  acceptance, stop rules, and a paste-ready `/goal` block.
- `docs/DESIGN-1.0.md`: the cozy slice-of-life design bar, including the ideas
  borrowed from other games.

The only state is the `Current milestone` line in `docs/ROADMAP-1.0.md`. Read it,
then run that milestone's own `Paste as /goal` block. On a fresh checkout it reads
`M0`.

Run it with Hermes:

```
/goal M0 of docs/ROADMAP-1.0.md: baseline, reconciliation, and the 1.0 contract.
```

Or with omp, which takes the same text as one argument:

```
omp --goal "M0 of docs/ROADMAP-1.0.md: baseline, reconciliation, and the 1.0 contract."
```

The full contract (verify, constraints, boundaries, stop when) is in the milestone's own
`Paste as /goal` block.

Read first: `docs/AGENT-RULES.md`, `docs/STATUS.md`, and the milestone's own section.

Rules: one milestone per goal, 20 continuation turns, no publishing or spending,
the player save md5 unchanged, and update `Current milestone` in the same commit.
