# 042 — Say when the headband's battery is low

**Goal.** On the owner's sitting (2026-12-02) the band dropped twice and would not reconnect; it
needed charging, and nothing said so.

**Gate.** The status carries the band's battery; the strip shows "battery 18%" in amber at 20% or
less and in red at 10% or less; the window's top bar shows the same pill; while it reconnects with
a low battery the line says "headband reconnecting · battery was 8%".

## Decisions
1. The battery is the optics stream's last column (023's `battery_pct`); it reads 0 until the
   band's first status packet, so 0 is not a reading. `status.battery` is the last reading, rounded.
2. Thresholds 20% (amber) and 10% (red), the status colours: they grade the headband, never the
   person. Nothing is shown above 20%.

## Done
- [x] Engine: `status.battery`, the reconnecting line (test with a simulated 8% band)
- [x] Strip chip, window pill, state from status (tests)

## Constitution Check
About the device only; no new data leaves the machine.
