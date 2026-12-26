# Contract: MuFuse Session Recording Format v1

```
<recordings>/<session_id>/
  manifest.json      # written at start, rewritten atomically (tmp + replace) at finalize
  eeg.f64            # float64 LE, row-major, columns: t, TP9, AF7, AF8, TP10, AUX1..AUX4
  motion.f64         # t, ACC_X, ACC_Y, ACC_Z, GYRO_X, GYRO_Y, GYRO_Z
  optics.f64         # t, OPT1..OPTn (n = 4/8/16 by preset), BATTERY
  eeg.arrivals.f64   # t, package                      (optional; also motion, optics)
  markers.jsonl      # {"t":…, "kind":…, "label":…, "source":…}
  gaps.jsonl         # {"stream":…, "start":…, "end":…, "reason":…}
  reconnects.jsonl   # {"t":…, "what":…, "detail":…}   (optional)
```

manifest.json keys: `format_version` (=1), `session_id`, `started_at`, `ended_at` (null until finalized),
`notes`, `software_version`, `device` {name, address, preset, driver, firmware}, `streams` {kind: {file, columns,
sampling_rate, units}}, `completeness` {kind: {expected, received}} (null until finalized).

Optional key, added without a version change: `clock` {`source`, `epoch`, `retimed`, `gap_threshold_s`}, what `t` is in
every stream. `source` is `host` (the recording computer) or `device` (the headband). `epoch` is `unix` for seconds since
1970, or null when the source does not say. `retimed` is true when the times were evened out from packet arrivals.
`gap_threshold_s` is the longest hole that is not kept as a gap, or null when the source has no such rule. A recording from the headband is `host`, `unix`, true, 0.25: BrainFlow stamps on the computer, so MuFuse has no
device time to store. Readers MUST treat a missing key as "not stated".

Optional key per stream, added without a version change: `lsb`, one entry per column in that column's unit: the size of
one step of the device's own number. Null marks a column without a fixed scale (`t`, and `BATTERY`, which is corrected
while reading). BrainFlow 5.23 and 5.24 give 1450/16383 µV for EEG, 2^-14 g for the accelerometer, 0.007476806640625
deg/s for the gyroscope and 1 count for the optics. BrainFlow does not report these, so a version whose source has not
been read (`SCALE_CHECKED` in `acquisition/athena.py`) gets no `lsb`. The simulator and the public-dataset imports have
none either. Readers MUST treat a missing key as "not stated".

Optional file per stream, added without a version change: `<stream>.arrivals.f64`, float64 LE, row for row with the
stream's own file: what BrainFlow delivered with each sample, before MuFuse evened out the times. The stream's entry
names it as `arrivals` {`file`, `columns`}. `t` is BrainFlow's own stamp in seconds since 1970, unchanged. `package` is
its package number, `(packet counter << 8) | subpacket counter`. Running the retimer over these rows, starting anew after
each `stall` or `disconnect` gap, gives the stored `t` back exactly, so the sample clock can be checked or redone later.
They add 16 bytes per sample, about a fifth to a recording. A crash can leave a few rows more than the stream has: readers
MUST ignore those. Sealed like the stream, bound to `<stream>.arrivals`. Only headband recordings have it. Readers MUST
treat a missing entry as "not kept".

Optional key, added without a version change: `duplicate_share` {kind: share}, the share of samples whose `t` in the
arrivals equals the one before it. BrainFlow stamps packets as they arrive, not samples, so the later subpackets of a
packet repeat its arrival time. Written at finalize, null for a stream without samples.

BrainFlow recordings identify the sample clock's algorithm in `device.extra.timing_version`. Version `"2"`
compares each arrival to the latest host timestamp across reads, so a late packet cannot
create a false pause. The retimed clock preserves gaps over 0.25 s after burst arrivals. Older
recordings lack this field and replay with their stored timestamps unchanged.

Version `"3"` reads holes from the headset's own counters in the package number instead. The clock steps over a hole by
exactly the samples that were lost, so the last sample before a gap and the first one after it are the right ones and the
gap is as long as the loss. In version 2, BrainFlow's stamps put the first subpacket after a hole (2 EEG, 3 motion or 1
optics sample(s) on preset p1041) before the gap, and a hole close to 0.25 s did or did not show depending on when the
next packet came. Packets that arrive late with none missing leave no gap. While no sample is lost and none is that late,
versions 2 and 3 give the same times. If the counters contradict the arrivals, or a pause does not show in them, the
arrivals decide as in version 2.

Ravi and HEROIC imports carry `timing_version` in the session manifest. Compare results
using the same importer version. These files have no counters, so they stay at version 2.
Version 2 places HEROIC markers on the annotated row
when several rows share a timestamp. Preserving a pause can split a block at the existing
2.5 s threshold. For the public timing reference, all 295 pauses longer than 0.25 s across
65 HEROIC and three Ravi traces remained above 0.25 s in the sample clock.
The replay check requires identical timestamps across chunk sizes and exact marker rows.

Optional key, added without a version change: `lost_subpackets` {kind: count}, the subpackets the headset sent that
never arrived, counted from the device's own subpacket counter over every connection of the session. On preset p1041
one subpacket carries 2 EEG, 3 motion or 1 optics sample(s). Written at finalize; absent in older sessions and in
unfinalized ones. Readers MUST treat a missing key as "not measured".

`gaps.jsonl`: `reason` is `stall` or `disconnect` with stream `all` when the signal was away and MuFuse reconnected, or
`timestamp_jump` with the stream's name when samples were lost while the connection stayed up: `start` is the last sample
before the hole and `end` the first one after it, more than 0.25 s apart. Recordings before timing version 3 have no
`timestamp_jump` rows; there the hole shows only in `t`. `end` is null for a gap that was still open when the recording
stopped.

Optional file, added without a version change: `reconnects.jsonl`, one row per step of losing the headband and getting
it back, each with the recorder's clock time `t`. `what` is `lost` (detail: the gap's reason), `released`, `attempt`,
`failed` (detail: the error text), `connected` or `first_sample`. It says where the time of a gap went; the gap itself
is in `gaps.jsonl`. Absent in older sessions. Readers MUST treat a missing file as "no steps recorded".

Readers MUST: derive rows = filesize // (8 × len(columns)); ignore a trailing partial row; treat `ended_at: null` as an
unfinalized (crashed) session that is still valid.
