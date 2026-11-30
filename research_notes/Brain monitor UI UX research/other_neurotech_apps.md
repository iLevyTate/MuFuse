# How consumer and prosumer neurotech apps (other than the official Muse app) present live and historical brain data to laypeople

Scope note: researched 2026-11-29. Several primary pages (Mind Monitor technical manual, Mendi help centre, Cybernews review) returned HTTP 403 to the fetch tool; where that happened the finding is taken from the search engine's extract of that page and is marked "(search extract)". Treat those as slightly lower confidence than fetched pages.

## 1. Mendi (fNIRS prefrontal headband): live feedback, scoring, charts, explanation, claims, reviews

### Takeaway
Mendi hides the raw optical signal completely behind a single game metaphor (a ball that rises when prefrontal activation rises), adds a 0-100 daily "Mendi Score" that blends performance with consistency of use, and explains fNIRS in one plain paragraph about light and oxygenated blood. Its most damaging reviews are exactly about the signal not being what the ball implies: users report raising the score by frowning, by looking down, by touching the band, or with the band off the head, and Mendi's replies cite ambient light and loose fit.

### Cited Findings
**Live view / game**
- Core mechanic: in the app, a ball rises when prefrontal cortex activation increases and falls when it decreases — [Mendi review roundup (search extract)](https://cybernews.com/health-tech/mendi-review/); "when your focus holds, a ball on the screen rises", drifts down when the mind wanders — [Kove Longevity (Mendi reseller, promotional)](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- Sessions are about 5 to 15 minutes; suggested start is three 5-minute sessions a week building to four or five 10-15 minute sessions; "most people find the first few sessions harder than expected" — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- Built-in accelerometer and gyroscope are used so "a fidget doesn't count as focus" (motion filtering) — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- Per-session setup instruction is "rest the band on your forehead, sit somewhere with low light for the cleanest signal, choose a session, and follow the ball"; no calibration step is described — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- App updates added "game skins" and an "8-Week Program with weekly themes, gradually building sessions, and flexible pacing"; the developer recommends daily training for six to eight weeks — [Mendi App Store listing](https://apps.apple.com/us/app/mendi-app/id1548944912)

**Scores and history**
- The daily Mendi Score ranges 0-100 and "combines both performance and consistency in your training"; "the more consistent your sessions and the stronger your focus, the higher your overall Mendi Score"; separately, "three detailed measurements" are shown during and after each session — [Mendi Help Centre (search extract)](https://help.mendi.io/hc/en-gb/articles/23379422651420-Your-Mendi-Score-and-Session-Data)
- Reviewers mention a Mendi score, a session graph, and top-level "performance, commitment, and activity" circles — [Mendi App Store listing](https://apps.apple.com/us/app/mendi-app/id1548944912)
- The app "keeps your scores, so you can watch your trend across weeks" — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)

**How fNIRS is explained**
- Lay explanation: small lights shine near-infrared light into the forehead, sensors measure how much returns; oxygenated and deoxygenated blood absorb differently, so readings track prefrontal activity; contrasted with EEG headbands that read electrical signals; no gels or wet electrodes — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- Store description: fNIRS tracks "changes in oxygenated blood flow in the prefrontal cortex", tied by the developer to focus, memory, emotional balance and decision-making; sessions framed as mental exercise supporting neuroplasticity — [Mendi App Store listing](https://apps.apple.com/us/app/mendi-app/id1548944912)

**Claims and evidence**
- Positioned as "a training exercise, not a treatment"; "does not diagnose, treat, or prevent any condition"; no electrical stimulation or flashing lights — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- Age rating conflict: App Store lists 16+ — [App Store](https://apps.apple.com/us/app/mendi-app/id1548944912); reseller says ages 5 and up — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)
- A validation study against a research-grade fNIRS system reported a group-level correlation of 0.81, but reviewers note potential bias, small sample and lack of independent peer review; no clinical trials published on the Mendi device itself — [Cybernews / wellness review roundup (search extract)](https://cybernews.com/health-tech/mendi-review/), [Wellness Pulse](https://wellnesspulse.com/reviews/mendi-headset-review/)
- Even a reseller notes most fNIRS neurofeedback studies are small, use lab equipment rather than consumer bands, and measure short-term change — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review)

**Praise and complaints**
- App Store: 4.4/5 from 464 ratings; praise for ease of use and perceived focus/stress/sleep improvements — [App Store](https://apps.apple.com/us/app/mendi-app/id1548944912)
- App Store complaints: "still figuring out how to control the ball"; wants "full session numbers and plots, not just partial previews"; asks for neural-activity values on the session graph y-axis, a battery indicator, and what the top circles measure; post-session score often did not appear; wrong session dates — [App Store](https://apps.apple.com/us/app/mendi-app/id1548944912)
- Trustpilot (Mar 2024, 1 star): "the way to manipulate you score is scrunch your brow ... OR looking up vs down"; "whenever you look down your score will be sky high"; improvement score "factors heavily into how OFTEN you use it"; but "music is good, visuals are good, concept it GREAT" — [Trustpilot](https://www.trustpilot.com/review/mendi.io?page=3)
- Trustpilot (Aug 2023): ball moved with the headband off the head; Mendi replied "external lighting can impact readings" and the band must sit firmly on the forehead — [Trustpilot](https://www.trustpilot.com/review/mendi.io?page=3)
- Another Trustpilot reviewer reports fingers on the headband without watching the ball still scored 90 — [Trustpilot (search extract)](https://ca.trustpilot.com/review/mendi.io?page=2)
- Repetitiveness: "it can get a bit boring", wants more game variety — [Trustpilot](https://www.trustpilot.com/review/mendi.io?page=3)

### Inferences
- Mendi's failure mode is the one a forehead fNIRS band is most exposed to: brow movement (frontalis), gaze/head tilt, ambient light and loose optical coupling all move the optical signal, and a single abstract ball gives the user no way to tell a real haemodynamic change from an artefact. A monitor for 4 forehead fNIRS detectors should show ambient light level, motion and coupling quality next to any oxygenation trace, and should openly show "this moved because you frowned / looked down".
- Blending usage frequency into a headline score (Mendi Score) invites distrust once users notice it; keep adherence and signal measures visibly separate.
- Users who stay engaged ask for exactly what Mendi withholds: y-axis units, full session plots, battery. A "show the numbers" layer is a cheap way to win the power-user segment.

### Gaps
- The names and definitions of Mendi's "three detailed measurements" and the session-graph design could not be retrieved (help centre returned 403). The exact two factors of the Mendi Score are not public beyond "performance and consistency".
- No independent peer-reviewed validation of the ball signal found. No evidence of a Mendi discontinuation; App Store version 3.7.0 dated "Nov 16" (year not shown).

## 2. Mind Monitor (third-party Muse app): live views, why power users like it, what confuses beginners

### Takeaway
Mind Monitor is the "instrument panel" counterpoint to Muse's guided meditation app: raw microvolts, per-sensor log band powers, a blue-green-red spectrogram, a horseshoe contact diagram, accelerometer/gyro, CSV/OSC export, and it already supports the Muse S Athena (with "Optics presets"). Power users value unprocessed, complete data and a responsive developer; beginners stumble on log-scale band power values (negative numbers, units that differ between display and export).

### Cited Findings
- Views: spectrogram, discrete frequency breakdown, raw microvolts, absolute wave values, accelerometer/gyroscope graphs; channels can be grouped by left/right, front/back, or individual sensors; CSV and Muse protobuf export; iCloud/Dropbox; OSC streaming to tools like Muse Lab; US price $14.99; 4.2/5 from 77 ratings; "Not an Official Muse app" — [Mind Monitor App Store listing](https://apps.apple.com/us/app/mind-monitor/id988527143)
- Athena: listed as supporting every Muse headband including Athena; release notes mention Athena firmware 3.1.18+ support, "Optics presets for Muse S Athena", Athena reconnection fix; fNIRS/haemoglobin output not described on the listing — [App Store](https://apps.apple.com/us/app/mind-monitor/id988527143)
- Horseshoe: a diagram of the Muse sensors where solid ovals mean good connection, outlines poor, empty space none — [Mind Monitor Technical Manual (search extract)](https://musemonitor.com/Technical_Manual.php)
- Absolute band powers are "the logarithm of the Power Spectral Density (PSD) of the EEG data for each channel"; bands delta 1-4, theta 4-8, alpha 7.5-13, beta 13-30 Hz; spectrogram colours low = blue, medium = green, high = red; an "FFT Components" setting selects which sensors feed the calculation — [Technical Manual (search extract)](https://musemonitor.com/Technical_Manual.php)
- Developer on values: PSD values "are commonly in the {-1:+1} range. For the text value display these are shown in a more legible {0:100} range" via (value+1)*50; negative numbers have "no particular significance, other than the fact that it is a low number"; single displayed values are averages across the four channels — [Mind Monitor forum](https://musemonitor.com/forums/viewtopic.php?p=3246), [forum](https://musemonitor.com/forums/viewtopic.php?p=3779)
- Confusion example: a user saw a 60-90 dB range in the app but 0 to 1 in exported data — [Mind Monitor forum (search extract)](https://musemonitor.com/forums/viewtopic.php?p=3415)
- Why power users like it: the Muse app "makes lots of assumptions" and does not collect data from all sensors for the whole session; this app gives unprocessed data; developer "incredibly responsive" — [App Store reviews](https://apps.apple.com/us/app/mind-monitor/id988527143)

### Inferences
- Mind Monitor proves there is a paying audience for the honest, raw view on the same hardware MuFuse targets; MuFuse's differentiator would be pairing that raw view with judged quality per second and plain-language labels, which Mind Monitor leaves to the user.
- Log band powers shown as signed numbers or rescaled 0-100 confuse non-experts; showing relative shares, or z-scores against the user's own baseline with a written meaning, avoids "is negative bad?".
- Averaging all four channels into one number silently mixes the unreliable ear sensors with the forehead ones; per-sensor display with a quality gate is safer.

### Gaps
- Full text of the technical manual (relative band power view, HSI precision values, blink/jaw indicators, smoothing settings) could not be fetched (403). Whether Mind Monitor shows Athena fNIRS as haemoglobin or only raw optics is unconfirmed. No Reddit threads specifically on beginner confusion were retrieved; forum posts stand in.

## 3. Other products: Neurosity Crown, Emotiv, Flow, Elemind, Dreem/Beacon, FocusCalm, Neurable, Kernel, OpenBCI GUI

### Takeaway
Almost every consumer product converges on the same pattern: one or a few 0-100 (or 0-1) state scores ("focus", "calm", "stress"), normalised to the user's own range, wrapped in a game or a timeline and streaks. The two clear exceptions are the developer/research tools (OpenBCI GUI, EmotivPRO raw views, Neurosity SDK, Kernel) and the sleep/stimulation products (Elemind, Flow, Dreem), which show little or no live brain data at all. The newest design (Neurable One, Nov 2026) is notable for a 60-second eyes-closed check-in as a baseline, comparison to the previous check-in, and a dash instead of a number when the signal is not clean.

### Cited Findings
**Neurosity Crown (8-channel EEG, focus/calm)**
- SDK `focus()` and `calm()` emit probabilities; calm is 0.0-1.0 and "calm over 0.3 is significant"; settings also changeable in a developer console — [Neurosity docs: calm](https://docs.neurosity.co/docs/api/calm), [Neurosity class reference](https://docs.neurosity.co/docs/reference/classes/Neurosity)
- Company guides say the app shows a per-channel signal quality indicator, recommend all channels green before a session, and say scores are relative to a calibration baseline (vendor material) — [Neurosity guide](https://neurosity.co/guides/best-neurosity-crown-settings-deep-work)
- Launch positioning: mute notifications during flow, daily focus "report cards" — [Trendhunter (2021, quoting Neurosity)](https://www.trendhunter.com/trends/neurosity)
- A review notes focus/calm scores are not independently validated and no published study validates the focus score — [Healthcare Discovery review](https://healthcarediscovery.ai/neurosity-crown-eeg-flow-state-productivity/)
- One Product Hunt user (1/5) reports about three hours to get Wi-Fi setup working — [Product Hunt](https://producthunt.com/products/neurosity/reviews)

**Emotiv (Insight, EPOC X, Flex, MN8 earbuds; EmotivPRO)**
- Performance metrics: Stress ("a measure of comfort with the current challenge"), Engagement, Interest, Excitement, Attention/Focus, Relaxation; "Each measure is automatically scaled to suit your normal range and base level of each condition"; graphs of 6 metrics for Insight, EPOC X, Flex — [Emotiv knowledge base](https://www.emotiv.com/knowledge-base/performance-metrics)
- Cognitive Load limited to MN8 + Emotiv App; Cognitive Stress to MN8 + Emotiv App and/or EmotivPRO — [Emotiv performance metrics page](https://www.emotiv.com/pages/performance-metrics)
- A forum answer suggests EmotivPRO output is normalised relative to the rest of the recording (forum, not official) — [Emotiv forum](https://forum.emotiv.com/topic/interpretation-of-performance-metrics/)

**Neurable (MW75 Neuro headphones, legacy; Neurable One, 2026)**
- Legacy MW75 Neuro: Focus Timeline shows a 0-100 focus level per minute; low 0-30, medium 31-70, high 70-100; grey bars mark pauses or recommended Brain Breaks; red dots mark noisy EEG — [Neurable FAQ (search extract)](https://www.neurable.com/faqs)
- Legacy app tracks time in low/medium/high focus; goal "100 minutes of high focus per day"; trophies and fire-icon streaks (reviewer: motivated him "a little bit"); on-ear detection auto-pauses sessions; a session failed to save with "unexpected error" — [SoundGuys](https://www.soundguys.com/mw75-neuro-review-123859)
- Brain Breaks: voice and/or push notifications plus a separate 10-minute break timer — [Engadget](https://www.engadget.com/audio/headphones/neurables-brainwave-tracking-master--dynamic-headphones-tell-you-when-to-take-a-break-120004736.html)
- Before a session the headphones check EEG quality; if poor, the app gives guidance to improve it (movement, electrical interference) — [Neurable FAQ (search extract)](https://www.neurable.com/faqs)
- Neurable One (current FAQ): eight metrics (Brain Battery, Brain Age, Speed, Focus, Alpha Peak Frequency, Load, Stress, Sleepiness); "If the signal isn't clean, the app won't give you a number"; "A dash means the signal wasn't clean enough to report"; fix: "Settle the ear pads and check in again"; a 1-minute check-in "sets your starting point", "Each metric is then compared with your last check-in"; "Break suggestions follow your brain, not a timer"; "Whether you take the break is up to you"; "It's not a medical device ... doesn't diagnose, treat or monitor any condition" — [Neurable FAQ](https://www.neurable.com/faq)
- Neurable One review (Engadget, 17 Nov 2026, $499): day starts with a "60-second scan" with eyes closed; dashboard compares to the day before; journal pane next to scores; Insights and Improve tabs (e.g. "a quick walk in the sun", then re-check); live focus figure during sessions; an in-ear ping when focus drifts that the reviewer called "a harsh noise" (can be turned off); scrubbable timeline; warnings to dry wet pads or move hair; praised "Simple, clear UI" — [Engadget](https://engadget.com/2317916/neurable-one-review-brain-scanning-headphones-eeg)
- IEEE Spectrum: app repeatedly told reviewer to "adjust the fit" even when snug; "brain battery" hovered 50-60%; alpha peak about 10 Hz; company says long-term metrics need about a week to calibrate, APF weeks or months; Arnaud Delorme: "in EEG, it's all about data quality", warns overpromising could damage the field; reviewer doubts a 67% focus gain claim from a 20-person study — [IEEE Spectrum](https://spectrum.ieee.org/eeg-headphones-neurable-one)

**FocusCalm (BrainCo)**
- Real-time 0-100 score where a busy/active mind is low and calm is high; post-session Depth (peak), Consistency (share of time above 65), Speed (time to exceed 65); "Campfire" game toasts marshmallows as the score rises; without subscription only connection and live score are shown — [App Store](https://apps.apple.com/us/app/focuscalm-brain-training/id1512564491), [The Gadgeteer (search extract)](https://the-gadgeteer.com/?p=326976)
- Ratings: iOS 3.92/5 (53), Android 2.50 (46); subscription bugs reported — [AppBrain](https://www.appbrain.com/app/focuscalm-brain-training/tech.brainco.focuscalm)
- BrainCo's Focus 1 was sold to schools as "Focus EDU" letting teachers see if a student is paying attention from an EEG score — [Wikipedia: BrainCo](https://en.wikipedia.org/wiki/BrainCo)

**Elemind (sleep, closed-loop acoustic)**
- EEG detects alpha; bone-conduction pink-noise pulses are timed to the alpha trough to suppress alpha and ease sleep onset; small study: 30 min stimulation cut sleep latency by 10-15 min in sleep-onset insomnia — [MIT News](https://news.mit.edu/index%2ephp/2024/startup-elemind-helps-people-fall-asleep-0925), [IEEE Spectrum](https://spectrum.ieee.org/elemind-neuromodulation)
- App described as "very streamlined, simple, and pretty user-friendly, though maybe a bit basic"; $349 plus optional app membership from $7/month — [GearJunkie](https://gearjunkie.com/technology/elemind-sleep-headband-review), [Sleep Review](https://sleepreviewmag.com/?p=415240)

**Dreem / Beacon Biosignals**
- Consumer sales ended March 2021 (secondary sources) — [LiveWorkSleep](https://liveworksleep.com/muse-s-vs-dreem/); Beacon acquired Dreem's R&D business July 2023 — [BioSpace](https://www.biospace.com/beacon-biosignals-receives-fda-clearance-for-ai-assisted-sleep-monitoring-device-dreem-3s); Dreem 3S renamed "Waveband" as of June 2025 under 510(k) K223539, clinical/research use only — [Beacon Biosignals](https://beacon.bio/news/beacon-biosignals-expands-sleep-analysis-capabilities-with-fda-clearance-of-sleepstageml). Dates conflict across secondary sources.

**Flow Neuroscience (tDCS, not a monitor)**
- FDA premarket approval P230024 on 8 Dec 2025 for FL-100 for moderate-to-severe MDD (prescription), with a companion app that guides, controls and logs use; FDA called the benefit "modest"; a separate wellness brand "Halo" — [FDA summary](https://www.accessdata.fda.gov/cdrh_docs/pdf23/P230024B.pdf), [IEEE Spectrum](https://spectrum.ieee.org/flow-neuroscience-tdcs-depression-fda), [Fierce Biotech](https://www.fiercebiotech.com/medtech/fda-approves-its-1st-non-drug-home-treatment-depression-flow-neurosciences-brain-headset)

**Kernel Flow / Flow2 (research TD-fNIRS)**
- Flow2 combines time-domain fNIRS with EEG; credited with automated quality reports, SDK, real-time capabilities (secondary source); high test-retest reliability in a Scientific Reports study — [NeuroNews International](https://neuronewsinternational.com/kernel-unveils-new-flow2-advancing-neuroimaging-system/), [Scientific Reports](https://link.springer.com/10.1038/s41598-024-68555-9)

**OpenBCI GUI (contrast: research instrument)**
- Widgets: Time Series (one trace per channel, μV, "Railed" when amplitude exceeds scale, Railed Percentage), FFT (log μV by default, traces coloured per channel), Band Power (relative delta/theta/alpha/beta/gamma), Head Plot (deeper red = more activity, contour lines, optional signed blue), dual Spectrogram (default left vs right hemisphere, with disclaimer "should not be used in any serious contexts or diagnosis"), Focus widget (0-1 Relaxation or Concentration with user-selectable classifier: Regression, KNN, SVM, LDA; auditory chord feedback), EMG circles with thresholds, Marker lines, Pulse (BPM, IBI); channel select borders green = streaming, red = not — [OpenBCI GUI Widget Guide](https://docs.openbci.com/Software/OpenBCISoftware/GUIWidgets/)

### Inferences
- The market's standard "score + game + streak" design is the thing critics attack; a research rig that wants trust can differentiate by showing what each number is made of and when it is withheld (Neurable One's dash) rather than adding more scores.
- Neurable One is the closest analogue to MuFuse's baseline-relative approach: short eyes-closed check-in, comparison to the previous one, journal next to the number. Its "Brain Age" and "Brain Battery" are the overclaiming end; its dash-for-bad-signal is the best practice to copy.
- OpenBCI's explicit classifier choice and disclaimers show a developer audience accepts complexity if it is labelled honestly.

### Gaps
- No independent hands-on review of the Neurosity Crown app UI (Wired/Verge) found; Crown's per-channel quality UI is known only from vendor guides. Product status of Crown and FocusCalm in late 2026 not confirmed (no discontinuation notice found; BrainCo now also has a "My BrainCo" app).
- EmotivPRO / Emotiv App visual layouts (chart types for metrics) not retrieved. Kernel's current software UI and any consumer-facing outputs not found.

## 4. Fit/contact checks (non-horseshoe) and calibration/baseline steps

### Takeaway
Designs range from per-sensor colour dots (OpenBCI Ganglion green/yellow/red; Emotiv five-level colour map) to a single overall quality percentage (Emotiv EQ, computed from the three worst channels) to a pre-session gate that refuses to start or refuses to report (Neurable). The best designs separate electrode contact from "is this actually brain signal" (Emotiv CQ vs EQ). Calibration is usually an eyes-closed or resting baseline of about a minute, and most vendors normalise scores to the user's own range.

### Cited Findings
- Emotiv separates Contact Quality (impedance only) from EEG Quality: "Signals that have low impedance are not necessarily brain signals"; EQ per sensor is the lowest of CQ, an ML Signal Quality score over 2-second windows, and Signal Magnitude Quality; colours 0 black, 1 red, 2 orange, 3 light green, 4 dark green; overall 0-100 = sum of the three worst channel scores / 12; a headset on a table can show good impedance with no brain signal; low SMQ points to hydration or scalp contact — [Emotiv CQ vs EQ](https://emotiv.gitbook.io/emotivbci/setting-up-your-eeg-device/contact-quality-map/contact-quality-cq-vs.-eeg-quality-eq)
- OpenBCI Ganglion Signal Check: a circle per channel, green/yellow/red, "Green and yellow values are acceptable, though green is better"; Cyton impedance mode injects 31.5 Hz and tests one channel at a time (cannot stream and measure impedance on a channel simultaneously); live mode shows Railed Percentage for all channels — [OpenBCI GUI Widgets](https://docs.openbci.com/Software/OpenBCISoftware/GUIWidgets/), [OpenBCI docs search extract](https://docs.openbci.com/Software/OpenBCISoftware/GUIDocs)
- Neurable: pre-session EEG quality check; if poor, guidance on fixing it; no number reported when signal not clean (dash) — [Neurable FAQ](https://www.neurable.com/faq); in practice reviewers were asked to adjust fit even when snug — [IEEE Spectrum](https://spectrum.ieee.org/eeg-headphones-neurable-one); warnings to dry wet pads, move hair — [Engadget](https://engadget.com/2317916/neurable-one-review-brain-scanning-headphones-eeg); legacy Focus Timeline marks noisy minutes with red dots — [Neurable FAQ (search extract)](https://www.neurable.com/faqs)
- Mendi: no visible quality check described; guidance is low light and firm contact; motion sensors filter fidgeting — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review), [Trustpilot reply](https://www.trustpilot.com/review/mendi.io?page=3)
- Mind Monitor horseshoe: filled/outlined/empty ovals — [Technical Manual (search extract)](https://musemonitor.com/Technical_Manual.php)
- Calibration/baseline: Neurable One 1-minute check-in "sets your starting point" — [Neurable FAQ](https://www.neurable.com/faq); long-term metrics need about a week, APF weeks to months — [IEEE Spectrum](https://spectrum.ieee.org/eeg-headphones-neurable-one); Emotiv "automatically scaled to suit your normal range" — [Emotiv KB](https://www.emotiv.com/knowledge-base/performance-metrics); Neurosity scores relative to baseline (vendor guide) — [Neurosity guide](https://neurosity.co/guides/best-neurosity-crown-settings-deep-work); typical neurofeedback sessions start with an eyes-open/eyes-closed or task baseline as reference — [Emotiv neurofeedback guide (search extract)](https://www.emotiv.com/blogs/news/what-is-neurofeedback)

### Inferences
- For MuFuse's 2 forehead EEG + 4 fNIRS detectors, the Emotiv model maps well: per-sensor colour = worst of (contact, signal plausibility, amplitude), plus an overall figure driven by the worst sensors, not the average. fNIRS needs its own equivalents (ambient light, saturation, cardiac pulse visible in the optical signal as a coupling check).
- Neurable's "dash, not a number" and "won't start until clean" are user-tested ways to express uncertainty without a confidence interval; the IEEE complaint shows the gate must explain *what* to fix and not nag when the user cannot improve it.
- Status colours should grade the signal, never the person (consistent with MuFuse's brand rule).

### Gaps
- Neurosity's actual in-app quality screen not documented independently. No source on how Mendi or Kernel communicates optical coupling quality to users.

## 5. Raw vs abstracted, uncertainty handling, overclaiming, regulator/critic pushback

### Takeaway
Consumer apps abstract (scores, balls, campfires, brain battery, brain age); prosumer/research tools expose raw traces with disclaimers. Uncertainty is mostly handled by withholding (dash, red dot) rather than showing error bars. Critics (Thibault, Wexler, Delorme) argue the evidence for consumer neurofeedback benefits is weak, that dry/forehead EEG often picks up muscle and eye activity, and that labelling someone "stressed" can itself cause stress. No FTC action specifically against EEG focus scores was found; FDA treats these as general-wellness products.

### Cited Findings
- Thibault reviewed over 3,000 neurofeedback publications: only 11 were double-blind, sham-controlled, and 10 of 11 found no difference between real and sham; "it doesn't matter if you give people real neurofeedback or fake neurofeedback"; consumer EEG may pick up eye and facial muscle signals — [IEEE Pulse](https://www.embs.org/pulse/articles/why-consumer-neurofeedback-devices-are-more-than-hype-for-brain-health/)
- Wexler: consumer devices are "general wellness" under FDA enforcement discretion; FTC is the more relevant body and "could do more", as with brain-training apps; focus/stress claims are "nebulous, vague claims"; if a device says a user is stressed, even incorrectly, it may shift their mindset or cause stress; opportunity cost of displacing effective treatment — [IEEE Pulse](https://www.embs.org/pulse/articles/why-consumer-neurofeedback-devices-are-more-than-hype-for-brain-health/)
- Neurable's CEO counters: "a lot of consumer EEG tech ... doesn't work well or at all", cites a two-year US Army validation study and nine papers — [IEEE Pulse](https://www.embs.org/pulse/articles/why-consumer-neurofeedback-devices-are-more-than-hype-for-brain-health/); Neurable also cites a US Air Force study (vendor-reported) — [Neurable blog](https://neurable.com/blog-posts/real-science-no-mess-how-the-u-s-air-force-validated-neurables-technology)
- Delorme: "in EEG, it's all about data quality"; electrodes over hair give poor data in dry systems; overpromising could damage the field — [IEEE Spectrum](https://spectrum.ieee.org/eeg-headphones-neurable-one)
- Many consumer headbands pick up muscle activity or sit far from the regions they claim to monitor — [University of Groningen Mindwise blog](https://www.rug.nl/gmw/research/psychology/mindwise/mindwise-blog/brain-data-leak-out-how-consumer-neurotech-puts-mental-privacy-at-risk)
- A company can sell an EEG focus tracker without FDA review if it avoids disease claims — [NeurotechMag](https://www.neurotechmag.com/p/7-neurotech-study-hacks-students)
- Disclaimer patterns: Neurable "not a medical device ... doesn't diagnose, treat or monitor any condition" — [Neurable FAQ](https://www.neurable.com/faq); Mendi "a training exercise, not a treatment" — [Kove Longevity](https://kovelongevity.com/blogs/journal/mendi-headset-review); OpenBCI spectrogram "should not be used in any serious contexts or diagnosis" — [OpenBCI](https://docs.openbci.com/Software/OpenBCISoftware/GUIWidgets/)
- Contrast: Flow's medical claim required a randomised double-blind trial and FDA PMA, with the FDA calling the benefit "modest" — [FDA summary](https://www.accessdata.fda.gov/cdrh_docs/pdf23/P230024B.pdf)
- Surveillance pushback: BrainCo's Focus EDU let teachers see student attention scores — [Wikipedia: BrainCo](https://en.wikipedia.org/wiki/BrainCo)

### Inferences
- Labels like "focus", "stress", "brain age", "brain battery" are where overclaiming lives; describing signal changes versus the person's own baseline ("alpha share above your usual") is both what critics ask for and what MuFuse's rules already require.
- Withholding a number when quality is poor (dash) is an established, understood pattern and cheaper than error bars; combining it with a short reason ("brow movement", "light leak") would go further than any product found.

### Gaps
- No FTC complaint, settlement or warning letter specifically about EEG/fNIRS focus or calm scores was found; the claim that the FTC has not acted is an absence of evidence from searches, not a confirmed fact.

## 6. Guided "try it" experiences that teach by doing

### Takeaway
No consumer app was found with a documented "close your eyes and watch alpha rise / clench your jaw and watch the noise" tutorial. The nearest are Neurable One's 60-second eyes-closed check-in (used as a baseline, not a lesson) and professional neurofeedback guidance that explicitly recommends demonstrating artefacts to clients. Users discover artefacts on their own (Mendi brow scrunching, jaw clenching to raise rewards) and then lose trust.

### Cited Findings
- Clinician guidance: "Demonstrate how to create artifacts for your clients using screen displays while they clench their teeth, move their eyes, blink, swallow, and fidget" — [BioSource Software](https://www.biosourcesoftware.com/post/strategies-to-reduce-eeg-qeeg-artifacts)
- "resourceful children soon discovered that simply clenching the jaw muscles caused the reward signal to increase"; muscle artefact appears as a high-frequency "buzz" — [BioSource Software](https://www.biosourcesoftware.com/post/selecting-optimum-neurofeedback-protocols)
- Neurable One: 60-second eyes-closed scan each morning; Improve tab suggests an activity then a re-check to see if the score changed — [Engadget](https://engadget.com/2317916/neurable-one-review-brain-scanning-headphones-eeg); IEEE reviewer used check-ins before/after 10 min of yoga — [IEEE Spectrum](https://spectrum.ieee.org/eeg-headphones-neurable-one)
- Mendi users found brow scrunching and gaze direction move the score — [Trustpilot](https://www.trustpilot.com/review/mendi.io?page=3)
- A remote ADHD study used an in-app neurofeedback tutorial and treated the first seven sessions as tutorial-influenced — [JMIR Formative Research](https://formative.jmir.org/2022/7/e35636)
- OpenBCI's EMG widget visualises muscle activation against thresholds (0 relaxed to 1 flexed), effectively a do-it-yourself artefact demo — [OpenBCI GUI Widgets](https://docs.openbci.com/Software/OpenBCISoftware/GUIWidgets/)

### Inferences
- A short guided "try it" sequence (eyes closed 20 s, blink, clench, raise brows, look down, cover the band from light, hold breath) would teach both the real signals (alpha, HR) and the artefacts users otherwise find on their own; it also doubles as a per-session fit and plausibility check. This appears to be an open gap in the market.

### Gaps
- Could not confirm whether Mind Monitor, Neurosity, Emotiv or Mendi have in-app artefact tutorials; no walkthrough found in reviews or docs retrieved.
