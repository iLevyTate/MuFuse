# 037 More from the ears, without loosening their contact — design note

**Goal.** Usable ear numbers (`ears_*`, `tp9_*`, `tp10_*`) from the fragile contact behind the
ears (issue #12), with the contact rules as they are. On a real head an ear's clean seconds come
one at a time: 002 holds contact for three good stretches, so a short run of good contact gives a
single clean second between "settling" ones. Until now an ear needed two clean seconds in a row (a
512-sample pair) and two pairs within 8 s, so scattered clean seconds gave nothing.

**Gate.**
- A simulated sitting where one ear or the other reads clean in one second of every three, never
  two in a row: no ear numbers before (checked, 0 of 60 frames), ear numbers in every frame from
  35 s on now, with `ears_coverage` ≈ 0.33.
- The forehead measures bit-identical: the regenerated golden frames differ only in `ears_*`,
  `tp9_*`, `tp10_*`, the new `ears_coverage` and the version (every other value of all 90 frames
  is unchanged); the scattered-ears sitting gives exactly the plain sitting's forehead values.
- A recording replayed still gives exactly the live frames. CI green (ubuntu + windows).

## Decisions

1. **Clean is unchanged.** An ear counts in exactly the seconds 002 reads it clean (contact
   `good`, which includes the mains-hum check, and no eye, muscle or movement mark). P0, H8 and the
   three-stretch hold are untouched. What changes is only how the clean seconds are added up.
2. **The ears use 1 s spectra, always** (256 samples, Hann, 1 Hz bins): every second an ear reads
   clean gives one spectrum of its own, whatever its neighbours were. Mixing 1 s and 2 s spectra
   in one average would mix 1 Hz and 0.5 Hz bins, so the ears use 1 s for every second, pairs or
   not; the forehead keeps its pairs and 8 s, unchanged. Every band edge (4, 8, 13, 30, 40 Hz)
   falls on a 1 Hz bin, so theta, alpha and beta split as before. With jitter a second holds 255
   to 257 samples; the last 256 are taken, and a sample borrowed from the second before sits at
   the Hann window's edge, where its weight is zero.
3. **Averaged over the last 30 s** (`ears_window_s`): the spectra of the clean seconds whose end
   lies in the last 30 s are averaged (Welch's method without overlap). An ear's own numbers
   (`tp9_*`, `tp10_*`) need 6 of its clean seconds (`ears_min_clean_s`); the ears' together
   (`ears_*`) need 6 seconds with at least one clean ear, and average every clean ear-second, so an
   ear with more clean seconds weighs more (before: the mean of the two ears' means).
4. **The 1/f slope moves with them.** On the simulator (exponents 1.0, 1.5, 2.0; 8, 10 and 30 s)
   the fit at 1 Hz bins stays within about 0.05 of the 0.5 Hz fit with a similar r², and on the
   golden sitting (truth 1.4) the ears' median moved from 1.392 to 1.414 with half the spread. So
   `ears_exponent` uses the same 1 s spectra; it is now the fit of the pooled spectrum.
5. **`ears_coverage`**, a series of every frame: the share of the last 30 s with at least one
   clean ear, 0 to 1 (judged seconds, capped at 1). It is also the least the ears' numbers come
   from: they need 6 s, 20%. No baseline, no usual range.
6. **The window.** `monitor_second` carries `ears_coverage` and `ears_now`. Live's "Brain rhythms"
   card says "Behind the ears · from 40% of the last 30 s" under the ears' bars. An ear's numbers
   outlast its contact, so `counted` (head drawing "reading") now names an ear only when the newest
   judged second reads it clean and it has numbers, not whenever its numbers exist.
7. **Try it keeps whole blocks apart.** Eyes closed vs open runs 20 s blocks; a 30 s average would
   reach across them. Each frame carries `ears_now`, the ears' theta, alpha and beta from that
   second alone (not a series, not stored), and Try it averages those within each block.
8. **Versions.** `FEATURES_VERSION` 5, new golden frames. Rules unchanged (v2).

## Open questions
- **Older ear minutes.** Usual ranges draw on minute medians of the last 14 sessions. Ear shares
  at 1 Hz read a little lower than at 0.5 Hz on the simulator (beta 0.143 against 0.161 on the
  golden sitting: slow power leaks into the 2 Hz bin and grows the 2-40 Hz total), so ear usual
  ranges that mix v4 and v5 minutes are slightly off until v4 minutes age out. Left as is: the
  ears' usual range is rarely ready yet on the owner's unit.
- **Linear detrend** of each second, instead of only its mean, would cut that leakage further.
  Not done: the forehead's pairs remove only the mean, and the bias is steady.
- **30 s and 6 s** are first choices; the owner's next sittings with the ears should say whether
  the ears' numbers now come often enough and steadily enough.

## Done
- [x] Tests first: `test_scattered_clean_ear_seconds_add_up_over_half_a_minute`, coverage, too
  little signal, forehead unchanged, `ears_now`, 1 Hz band split, `counted` from the clean second
- [x] Engine: `_ears` (1 s spectra, 30 s, 6 s, coverage, `ears_now`), params, features v5, golden
  frames, report unit
- [x] `monitor_second`: `ears_coverage`, `ears_now`, `counted`; message examples
- [x] App: caption on Live's rhythms card, Try it from `ears_now`, `ears_coverage` in All data

## Constitution Check
I: nothing leaves the machine. II: the caption describes how much signal the numbers come from,
never the person. IV: features v5 with new golden frames; the forehead's are unchanged. VII:
tests written first and seen failing. IX: the contact rules stay as they are; the ears still work
alone and never touch the forehead's measures.
