# Contract: MuFuse Session Recording Format v1

```
<recordings>/<session_id>/
  manifest.json      # written at start, rewritten atomically (tmp + replace) at finalize
  eeg.f64            # float64 LE, row-major, columns: t, TP9, AF7, AF8, TP10, AUX1..AUX4
  motion.f64         # t, ACC_X, ACC_Y, ACC_Z, GYRO_X, GYRO_Y, GYRO_Z
  optics.f64         # t, OPT1..OPTn (n = 4/8/16 by preset), BATTERY
  markers.jsonl      # {"t":…, "kind":…, "label":…, "source":…}
  gaps.jsonl         # {"stream":…, "start":…, "end":…, "reason":…}
  reconnects.jsonl   # {"t":…, "what":…, "detail":…}   (optional)
```

manifest.json keys: `format_version` (=1), `session_id`, `started_at`, `ended_at` (null until finalized),
`notes`, `software_version`, `device` {name, address, preset, driver, firmware}, `streams` {kind: {file, columns,
sampling_rate, units}}, `completeness` {kind: {expected, received}} (null until finalized).

BrainFlow recordings identify the sample clock in `device.extra.timing_version`. Version `"2"`
compares each arrival to the latest host timestamp across reads, so a late packet cannot
create a false pause. The retimed clock preserves gaps over 0.25 s after burst arrivals. Older
recordings lack this field and replay with their stored timestamps unchanged.

Ravi and HEROIC imports carry `timing_version` in the session manifest. Compare results
using the same importer version. Version 2 places HEROIC markers on the annotated row
when several rows share a timestamp. Preserving a pause can split a block at the existing
2.5 s threshold. For the public timing reference, all 295 pauses longer than 0.25 s across
65 HEROIC and three Ravi traces remained above 0.25 s in the sample clock.
The replay check requires identical timestamps across chunk sizes and exact marker rows.

Optional key, added without a version change: `lost_subpackets` {kind: count}, the subpackets the headset sent that
never arrived, counted from the device's own subpacket counter over every connection of the session. On preset p1041
one subpacket carries 2 EEG, 3 motion or 1 optics sample(s). Written at finalize; absent in older sessions and in
unfinalized ones. Readers MUST treat a missing key as "not measured".

`gaps.jsonl`: `end` is null for a gap that was still open when the recording stopped.

Optional file, added without a version change: `reconnects.jsonl`, one row per step of losing the headband and getting
it back, each with the recorder's clock time `t`. `what` is `lost` (detail: the gap's reason), `released`, `attempt`,
`failed` (detail: the error text), `connected` or `first_sample`. It says where the time of a gap went; the gap itself
is in `gaps.jsonl`. Absent in older sessions. Readers MUST treat a missing file as "no steps recorded".

Readers MUST: derive rows = filesize // (8 × len(columns)); ignore a trailing partial row; treat `ended_at: null` as an
unfinalized (crashed) session that is still valid.
