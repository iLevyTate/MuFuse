---
id: blood-oxygen
title: Blood oxygen (light)
tier: Experimental
series: hbo_far, hbo_near, hbo, hbr
keywords: blood, oxygen, fnirs, light, hemoglobin, haemoglobin, infrared, detectors, scalp, slow
moves_it: the scalp's own blood flow, posture, breathing, heart rate and bright room light all move it, often more than the brain does.
sources:
- Scholkmann F, Kleiser S, Metz AJ, et al. (2014). A review on continuous wave functional near-infrared spectroscopy and imaging instrumentation and methodology. NeuroImage 85:6-27.
- Ajra Z, Vergotte G, Perrey S, et al. Multimodal dataset from the CMx7-MM Experiment. OpenNeuro ds007554 (CC0).
- Tachtsidis I, Scholkmann F (2016). False positives and false negatives in functional near-infrared spectroscopy: issues, challenges, and the way forward. Neurophotonics 3(3):031405.
---
The headband shines near-infrared light into the forehead and measures what comes back at four
detectors. More oxygen-carrying blood under the pad changes how much light returns.

The far detectors reach the outer layer of the brain; the near ones mostly see the scalp. Scalp
blood flow changes with posture, breathing and heart rate, so MuFuse shows the two side by side
and keeps the whole measure Experimental, in relative units. It changes slowly, over seconds.

How far to trust it: on a public set of research-grade forehead recordings (30 people, mental
arithmetic and a memory task), MuFuse's method showed the expected rise at the start of a task
in about half of the blocks, no more often than chance. A single reading says little; what it
means for you can only be learned by repeating the same thing on your own head.
