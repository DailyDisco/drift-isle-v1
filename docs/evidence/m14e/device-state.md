# Device state at the M14e gate

Verified just now, from this workstation:

```
$ adb devices
TABLET_IP:5555   device

$ adb -s TABLET_IP:5555 shell 'run-as com.craftdigital.driftisle md5sum files/save_player.json'
487b6576e92235153253d29f4b56177d  files/save_player.json

lastUpdateTime=2026-11-30 13:36:37
```

## Read this before running the gate

The tablet is attached **wirelessly**, so its serial is the address, not `TABLET_SERIAL`.
`adb -s TABLET_SERIAL ...` fails with `device 'TABLET_SERIAL' not found`.

`scripts/verify_adhoc.sh` resolves `S=${DEVICE:-TABLET_SERIAL}`, so run it as:

```
DEVICE=TABLET_IP:5555 S=TABLET_IP:5555 ./scripts/verify_adhoc.sh
```

and export the same `S` before any batch script (`m14_batch.sh`, `m14b_batch.sh`, `harbor_pass.sh`,
`deploy_tablet.sh`, `feeltest_run.sh`, `audit_probe.sh` all default to `TABLET_SERIAL`).

## Save

`487b6576e92235153253d29f4b56177d` is the expected value. `save_player.json.bak` and the
`save_media.json`, `save_soak.json` lanes are present, so the gate can restore and re-check.
`dev_args.txt` is present; the game will read it on next launch.

## If it drops

`adb connect TABLET_IP:5555`. The adb fork-server itself is supervised as service `adb`.
