# vramreport runs (25 Nov, Phase 4 item 1)

Player-save invariance per run. The runner echoed these lines to stdout at run time; the
committed per-run `.log` files hold only the filtered godot output, so the results are
recorded here from the observed session output (the runner was fixed after these runs to
append the line into each log). Play-save md5 at goal start was `9fd23cfa0518f584e0852f6ecefde56b`
(13:12); it moved to `c942334e66d086005ce74716b026eee6` before the first harness run with no
harness in between (treated as gameplay per the goal's working rules). Every run's own
pre/post read below is that same `c942334e...`.

| run | args | save result (runner stdout) |
| --- | --- | --- |
| tablet-full | `--fresh --lane vr --vramreport` | SAVE INVARIANT (c942334e...) |
| tablet-confirm | same | SAVE INVARIANT (c942334e...) |
| tablet-deep | same | SAVE INVARIANT (c942334e...) |
| tablet-free | same (first, buggy-getter build) | SAVE INVARIANT (c942334e...) |
| tablet-free | same (guards build, re-run) | SAVE INVARIANT (c942334e...) |
| tablet-free2 | same | SAVE INVARIANT (c942334e...) |
| tablet-final | same (+atlas_base read) | SAVE INVARIANT (c942334e...) |
| tablet-final2 | same (+walk fix) | SAVE INVARIANT (c942334e...) |