---
id: blood-oxygen
title: Blood oxygen (light)
tier: Experimental
series: hbo, hbr
keywords: blood, oxygen, fnirs, light, hemoglobin, haemoglobin, infrared, detectors, scalp, slow
moves_it: the scalp's own blood flow, posture, breathing, heart rate and bright room light all move it, often more than the brain does.
sources:
- Scholkmann F, Kleiser S, Metz AJ, et al. (2014). A review on continuous wave functional near-infrared spectroscopy and imaging instrumentation and methodology. NeuroImage 85:6-27.
- Tachtsidis I, Scholkmann F (2016). False positives and false negatives in functional near-infrared spectroscopy: issues, challenges, and the way forward. Neurophotonics 3(3):031405.
---
The headband shines near-infrared light into the forehead and measures what comes back at four
detectors. More oxygen-carrying blood under the pad changes how much light returns.

The far detectors reach the outer layer of the brain; the near ones mostly see the scalp. Scalp
blood flow changes with posture, breathing and heart rate, so MuFuse shows the two side by side
and keeps the whole measure Experimental, in relative units. It changes slowly, over seconds.

The live trace uses a filter that only looks backwards in time, so it is a little different from
the one `mufuse fnirs show` draws after a session.
