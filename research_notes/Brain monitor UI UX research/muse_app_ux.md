# Muse app (InteraXon) UI/UX: how it presents brain and body data, and how users react

Scope: the official "Muse: Brain Health & Sleep" app for Muse 2, Muse S (Gen 2) and Muse S Athena, as of late 2026, with older versions noted where the design changed. Many pages could not be fetched in full (Wareable, Cybernews, TechRadar and the Mind Monitor forum returned 403s or truncated pages, and Reddit returned no indexed threads), so some points rest on search snippets. Those are flagged.

Trade-dress flags used below:
- **[TRADE DRESS]**: distinctive to Muse. Do not copy.
- **[GENERIC]**: a common pattern that can be reused in spirit.

---

## 1. Sensor fit / signal quality check (the "horseshoe"), calibration, and signal loss

### Takeaway
Before every session the app shows a sensor-check gauge whose sections map to the physical sensor positions (forehead, ears, plus the PPG heart sensor). Each section fills with colour once that sensor has had a few seconds of good signal. Then comes a fixed one-minute "let your mind wander" calibration that sets the session baseline. Mid-session signal loss is handled very quietly: only Sleep Journeys document an explicit alert, and only in the first two minutes. The horseshoe-shaped per-sensor indicator is Muse's trade dress, and the project's prior research records that Muse's brand guidelines forbid replicating it.

### Cited Findings
- Official wording: "Before every session, sensor check will show you if you're wearing your Muse correctly." "Each of the sections corresponds with the physical locations of the sensors in your Muse device": the forehead sensors, a PPG sensor on the right side, and the sensors behind the ears. The screenshot caption calls it the "Sensor Signal Check" gauge. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/); [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Readiness cue for sleep sessions: "the sensor checks and heart rate monitor will be completely full." The gauge fills up rather than showing a number. — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Timing: the check looks for about 3 seconds of good-enough signal per sensor, and the colour fill-in is the visual result. This comes from a search snippet of the Muse S starter guide; I did not see it in the full page. — [Muse S starter guide (snippet)](https://choosemuse.com/blog/muse-s-starter-guide/)
- Fit instructions: extend the band slightly before putting it on, place the forehead sensors mid-forehead and the ear sensors behind the ears, clear hair away, and expect to readjust a few times. "Pause 30 to 60 seconds after each change" so the signal settles. — [Muse 2 starter guide](https://choosemuse.com/blog/muse-2-starter-guide/); [Muse S starter guide](https://choosemuse.com/blog/muse-s-starter-guide/)
- Fixes suggested when the signal is poor: dampen a tissue or cloth and wipe the "beige sensors" or the forehead and behind the ears; remove hair; fully charge the headband. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Calibration: it starts automatically after the sensor check and lasts one minute. Instruction: "allow your mind to wander as it normally would throughout the day." It sets "a baseline of your current brain state" for that session, and results depend on its quality. The Body baseline also defines the Relaxed and Active zones. — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide); [Muse 2 starter guide](https://choosemuse.com/pages/starter-guide-muse-2)
- Signal loss mid-session (Sleep Journeys only): signal loss in the first two minutes triggers "a gentle audio notification and visual instructions." "Any signal quality losses that occur outside the first two minutes of a session" proceed without notification. A dismissed notification does not reappear in that session. — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- No official documentation was found for meditation sessions. A third-party forum reply claims the Muse app "is built for meditation, so if it loses partial signal, it will not tell you and will let you continue to relax." This is unverified; the page returned 403 and the claim is known only from a search snippet. — [Mind Monitor forum (snippet)](https://musemonitor.com/forums/viewtopic.php?p=2970)
- User experience of signal problems: "sometimes it took awhile until it said the device was properly connected to my head"; "the signals would go flat for a few seconds" with a bad-connection icon; "the app did not communicate these things to me." — [selftaughtjapanese.com Muse 2 review, Feb 2026](https://selftaughtjapanese.com/2026/02/10/an-honest-review-of-muse-2-the-brain-sensing-headband/)
- Athena fit complaints: "very challenging to get the Muse Athena head band to pick up the signals" even with a damp cloth or tighter band; "the same fundamental contact flaws with electrodes close to the ears." — [Trustpilot, Muse](https://ca.trustpilot.com/review/choosemuse.com)
- Horseshoe semantics, as documented by the third-party Mind Monitor, which shows the same Muse "horseshoe" data:
  - Sensor order: TP9 = left ear, AF7 = left forehead, AF8 = right forehead, TP10 = right ear.
  - "Solid ovals are good connections. Outlines are poor connection and an empty space means no connection."
  - HSI values are 1 = good, 2 = medium, 4 = bad.
  - An empty black ring means the headband is not detected as on the head.

  — [Mind Monitor Technical Manual](https://musemonitor.com/Technical_Manual.php); [Mind Monitor FAQ](https://mind-monitor.com/FAQ.php); [Mind Monitor forum](https://musemonitor.com/forums/viewtopic.php?p=3103)
- Brand rule: "Muse's brand guidelines forbid replicating their 'horseshoe' contact indicator and ask third-party apps to say 'Not an Official Muse application'." This is recorded in this repo's earlier survey. I could not re-find the guideline text online in this session. — local: `C:/Users/benja/Documents/GitHub/MuFuse/docs/research/2026-11-26-muse-docs-and-oss-survey.md` (line 17); `docs/BRAND.md` line 106

### Inferences
- **[TRADE DRESS]** Muse's distinctive elements:
  - a U/arc-shaped "horseshoe" (the headband seen from above);
  - one segment or oval per electrode, placed in head order (left ear, left forehead, right forehead, right ear);
  - a solid fill for good contact, an outline for poor contact and empty for none;
  - a separate heart/PPG gauge beside it.

  A third-party app should not use an arc of four ovals that fill in, nor the solid/outline/empty encoding on a horseshoe.
- **[GENERIC]** These parts are reusable in spirit:
  - a per-sensor contact check placed before recording;
  - a "hold steady for N seconds" gate before starting;
  - a fixed calibration step with a plain-language instruction;
  - a "wait 30–60 s after adjusting" tip;
  - damp-cloth and hair troubleshooting.

  A different shape would serve, for example a plain labelled list, a head silhouette with dots, or a row of bars.
- Muse optimises for continuity over transparency: it does not interrupt meditation for signal loss. For a research rig, the opposite choice (explicit gaps, visible bad seconds) is a point of difference that users who compare with Mind Monitor explicitly value.

### Gaps
- Exact colours and shapes of the current (v56) sensor-check screen, and whether it still uses the horseshoe or has changed, could not be confirmed from an official source. No full-text description or screenshot was retrievable.
- Whether meditation sessions pause, warn or silently continue on contact loss is not officially documented.
- The actual text of InteraXon's Branding Guidelines was not found online. The SDK terms say developers must follow the "then-current branding guidelines", available on the website or from branding@interaxon.ca. — [Muse Terms of Service](https://choosemuse.com/legal/terms-of-service); [Muse Legal](https://choosemuse.com/pages/legal)

---

## 2. Live, in-session feedback (soundscapes, birds, owl, visuals)

### Takeaway
Classic Muse sessions are audio-first and eyes-closed. A soundscape ("weather") gets louder when the mind wanders and quieter when it calms. Birds chirp for sustained calm, and "recovery stars" mark returning attention. Heart, Body and Breath modes map other signals to the same audio grammar. Muse S Athena added the first eyes-open visual neurofeedback: an owl that flies farther as prefrontal oxygenation (fNIRS) rises.

### Cited Findings
- Mind: the soundscape "weather" gets louder when the mind wanders and quieter when calm. Birds come after about 5 seconds of "deep, restful focus" on the breath. Recovery stars come when you notice wandering and bring focus back, which Muse calls the "mindfulness muscle". — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide); [Muse 2 starter guide](https://choosemuse.com/pages/starter-guide-muse-2)
- Heart: the soundscape responds to heart rate rising or falling. Birds come for a new low or a sustained low HR. Recovery stars come for settling from high to low relative to your usual rate. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Body: real-time feedback on movement and posture shifts. Birds come when relaxed for an extended period. Recovery stars come for moving from active to still. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Breath: "Musical tones confirm when your body and heartbeat are in harmony with the breath guide". A bird comes after 5 s in harmony. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Strength (Athena, fNIRS, eyes-open):
  - "You try to propel an owl toward the horizon through mental effort", using "a new visual neurofeedback experience."
  - "Flight Boosts" reward increased oxygenation, and "Recovery Boosts" reward recovering from a dip in effort.

  — [Muse S Athena What's New (support)](https://choosemuse.my.site.com/s/article/Muse-S-Athena-What-s-New?language=en_US); [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Reviewer descriptions of Strength: "Your focus propels an owl forward… The harder you push mentally, the quicker it flies." One session "I could not get the owl to move no matter how hard I focused." — [Gadgets & Wearables Athena review](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/). Another reviewer struggled to "make the owl fly" over long stretches. — [Outliyr Athena review](https://outliyr.com/muse-athena-review)
- Muse frames the split as Mind biofeedback being "eyes-closed sessions with live audio feedback from EEG" and Mental Strength Training being "eyes-open training… using real-time fNIRS feedback." — [Muse blog, June 23 2026](https://choosemuse.com/blogs/news/consumer-brain-health-wearables-eeg)
- Session types listed by reviewers: Mind, Heart, Body, Breath, Timer, Guided; lengths of about 5 to 45+ minutes. With an "external audio" option you can meditate to silence or your own audio while keeping birds. — [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/); [Outliyr](https://outliyr.com/muse-athena-review)
- Outliyr names Train sub-types as "Clarity (active neurofeedback EEG)", "Strength (active fNIRS)" and "Recovery (active meditation EEG)". These names are not confirmed in official sources. — [Outliyr](https://outliyr.com/muse-athena-review)
- Live view: a reviewer reports a live brainwave visualisation where "each color corresponds to a particular power band (delta, alpha, theta, beta, gamma)" and "any slight bodily movements create large artifacts on the graph." Another says "you can even view a livestream of your brain blood oxygenation." — [Outliyr](https://outliyr.com/muse-athena-review); [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)
- User reactions to the audio:
  - Praise: "happy bird sounds when you kept focus… a great idea"; birds are "never distracting."
  - Complaints: feedback "seemed to be quite random"; "a loud rain sound would suddenly roar out of nowhere"; "was likely a few seconds delayed"; "Acoustic feedback can sometimes be distracting."

  — [selftaughtjapanese.com](https://selftaughtjapanese.com/2026/02/10/an-honest-review-of-muse-2-the-brain-sensing-headband/); [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)

### Inferences
- **[TRADE DRESS]** Muse-specific features include:
  - nature soundscapes such as rain, beach and rainforest, where weather intensity encodes an "active" mind;
  - **birds** as the reward token for sustained calm;
  - "recovery stars";
  - the **owl** flying toward a horizon;
  - "Flight Boosts" and "Muse points".

  Avoid birds as the calm reward, the owl, and these names.
- **[GENERIC]** These patterns can be reused:
  - continuous audio whose intensity follows a measured quantity;
  - a sparse, discrete reward cue after N seconds sustained;
  - a separate cue for "returning" (rewarding the recovery rather than only the steady state);
  - eyes-closed audio for relaxation versus an eyes-open visual for effort tasks.
- The audio-only design avoids having users stare at a screen, but users experience the lag of a few seconds as "random". A transparent lag or smoothing indicator, or a post-hoc replay aligning sound events to the signal, would address that.
- For a desktop app, a quiet visual (or no live visual) for eyes-closed work and an explicit visual only for eyes-open tasks matches Muse's rationale.

### Gaps
- The exact on-screen content during Mind sessions in the current app (dark screen, timer, any animation) was not described in any retrievable source.
- The calm/neutral/active thresholds and smoothing windows that drive audio are undisclosed. Outside Online reports the company "declined to reveal what, exactly, the app is measuring." — [Outside Online (snippet)](https://www.outsideonline.com/health/wellness/can-headbands-help-you-get-better-meditation/?scope=anon)

---

## 3. Post-session results, progress, sleep reports, and Brain Health features

### Takeaway
After each session the app shows a mode-specific report:
- Mind: % Calm / Neutral / Active, with a time graph.
- Heart: an HR graph with session and historical high and low.
- Body: % still against Relaxed and Active zones.
- Breath: harmony level.
- Strength: a Strength Score out of 100 with a Brain Oxygenation graph.

Birds, recoveries and points are also shown. From 2025–2026 the app moved toward "brain health" scores: Alpha Peak (Hz), Brain Recharge (dBx), Cognitive Performance, and Brain Age (Oct 2026). These sit on a Health tab, with streaks and trends on Me, and an AI coach (ENSO).

### Cited Findings
**Meditation and training results**
- Mind results show the percentage of time in Active, Neutral and Calm. "The goal is a greater percentage of calm than neutral or active." The screenshot caption reads "57% Calm." — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide); [Muse 2 starter guide](https://choosemuse.com/pages/starter-guide-muse-2)
- Definitions: Active is a "wandering mind"; Neutral is the "natural resting state"; Calm is "deep restful focus on your breath." Recoveries "celebrate the moment when your mind traverses from active… to neutral." — [Muse blog via search snippet](https://choosemuse.com/blog/what-is-neurofeedback-and-biofeedback/)
- Points: 1 point per second in neutral and 3 per second in calm. This comes from a secondary source (a Google Sites explainer, search snippet) and is unconfirmed by Muse. — [brain-gym-org "What the Data Means"](https://sites.google.com/view/brain-gym-org/muse-2/how-the-process-works/what-the-data-means). Muse's own guide says timed sessions earn "Muse points based on minutes meditated", with awards such as "Bronze Medal for 100 points in a session." — [Muse 2 starter guide](https://choosemuse.com/pages/starter-guide-muse-2)
- Heart: an HR graph with session high and low, historical high and low, and average. — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Body: Relaxed versus Active zones against the calibration baseline, reported as % still (caption: "79% still"). — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Breath harmony is graded Low (50%), Medium (>50% and <90%) or High (≥90%). — [Muse S Gen 2 starter guide](https://choosemuse.com/blog/muse-s-gen-2-starter-guide/)
- Guided meditations with the headband show % Calm, % Still and average HR. — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Strength (Athena): "After each session, you'll receive a Strength Score out of 100", reflecting "your ability to progressively increase mental effort (as measured by oxygenation levels) throughout the session." It has a graph titled "Brain Oxygenation", and the Me tab tracks "% of Session in High Strength Range." — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)

**Sleep**
- Sleep reports show:
  - hours slept;
  - stages (Awake, REM, Light, Deep);
  - HR trend;
  - sleep position;
  - Deep Sleep Points;
  - in bed versus asleep;
  - a Sleep Score "out of 100" where "average users score about 75".

  Sleep sessions have no birds. — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide)
- Sleep features:
  - Digital Sleeping Pill: content fades out as the brain signals readiness for sleep and fades back in on waking, with adjustable fade.
  - Sleep Journeys: voice plus a responsive soundscape.
  - Smart Wakeup: a "brainwave-powered alarm".
  - Deep Sleep Boost: phase-timed audio during slow-wave sleep.

  — [Muse S Athena starter guide](https://choosemuse.com/blogs/news/muse-s-athena-starter-guide); [App Store](https://apps.apple.com/us/app/muse-brain-health-sleep/id849841170); [Muse blog June 2026](https://choosemuse.com/blogs/news/consumer-brain-health-wearables-eeg)

**App structure**
- v47, June 25 2025, was the redesign:
  - New **Health tab** ("your HQ for brain health"): latest Alpha Peak and Brain Recharge scores, trend graphs and curated tips. Captions show "Cognitive Performance: Great", "Alpha peak 9.4 Hz" and "Brain Recharge 48 dBx".
  - **Me tab**: Calm Score %, Body Stillness %, Breath High Harmony %, and % in High Strength Range; Sleep Score with trends (sleep stillness, time asleep, % of time with HR below usual, Deep Sleep Points); streaks (caption "3 current, 12 longest") and "Training Trends Average 67%".
  - **Meditate renamed "Train"**, with a "Good afternoon, Muser" header.

  — [Muse blog, July 3 2025](https://choosemuse.com/blogs/news/whats-new-in-the-muse-app-smarter-dashboard-for-brain-health-and-mental-fitness); [App Store version history](https://apps.apple.com/us/app/muse-brain-health-sleep/id849841170)
- Later versions:
  - v50.0 (Nov 3 2025): "ENSO, an AI Coach".
  - v55.0 (Aug 13 2026): "Today screen improvements and an optional Practice Plan".
  - v56.0 (Oct 19 2026): "New estimate on the Brain Health tab based on meditation sessions and cognitive tests".
  - Latest is v56.2 (Nov 19 2026).

  — [App Store](https://apps.apple.com/us/app/muse-brain-health-sleep/id849841170)
- A 2025–26 reviewer describes four bottom tabs: "Today", "Meditate", "Sleep" and "Me". This conflicts with Muse's v47 post (Health / Me / Train) and likely reflects a different app version. — [Outliyr](https://outliyr.com/muse-athena-review)

**Health scores**
- Brain Recharge: the lifetime average is shown on the Health tab as average Alpha Power (dBx). It needs 10 biofeedback sessions to set the baseline; per-session scores are under Me > Session History. — [Muse help: Understanding My Brain Recharge Score (snippet)](https://choosemuse.my.site.com/s/article/Understanding-My-Brain-Recharge-Score?language=en_US)
- Alpha Peak is "often described as the HRV of the brain". — [Muse blog June 2026](https://choosemuse.com/blogs/news/consumer-brain-health-wearables-eeg). Cognitive Performance "sets a baseline after a few sessions and tracks future scores against it." — [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)
- Brain Age (launched Oct 19 2026):
  - Shown as "a difference in years, never an absolute number" (younger than, aligned with, or older than your age).
  - Inputs are eyes-closed session EEG (sessions of at least 2 min, up to 10 min/day) plus four one-time cognitive tests (processing speed, spatial memory, impulse control, selective attention). The app shows whether a change came from EEG, tests, or both.
  - It updates every Monday and "goes out of date" rather than resetting.
  - The first reading needs 10 qualifying minutes on 7 days.
  - Stated error is about 3.8 years, with about 1.9 years of week-to-week movement; the first reading is free, then Premium.
  - Disclaimer: "isn't a medical test and doesn't diagnose or predict any condition."

  — [Muse blog, Oct 13 2026](https://choosemuse.com/blogs/news/muse-brain-age). Gadgets & Wearables and a press release cite ±7 years instead, a conflicting accuracy claim. — [Gadgets & Wearables Oct 2026](https://gadgetsandwearables.com/2026/10/13/muse-brain-age-eeg-tracking/)

**Paywall**
- Premium covers Alpha Peak, Brain Recharge, weekly Brain Age, 500+ guided meditations and external audio. Prices: US App Store $16.49/month and $109.99/year in late 2026; an earlier listing showed $12.99 and $94.99. — [App Store](https://apps.apple.com/us/app/muse-brain-health-sleep/id849841170); [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)

### Inferences
- **[GENERIC]** These are reusable:
  - a three-state time-share summary with one headline percentage;
  - mode-specific report cards;
  - personal-baseline framing ("below usual");
  - "goes out of date" rather than reset for stale scores;
  - showing which input drove a change;
  - streaks and trend lines;
  - a sleep hypnogram with position.
- **[TRADE DRESS / naming]** Avoid the Muse names "Calm Score", "Muse points", "Recovery stars", "Brain Recharge", "Strength Score" with the owl, "Deep Sleep Points", "Digital Sleeping Pill", "ENSO" and "Brain Age". Also avoid the three-word set Active/Neutral/Calm presented as Muse does, as a bird-and-weather metaphor.
- Muse's direction since 2025 is toward single-number "brain health" scores (Hz, dBx, years). That sits uneasily with MuFuse's rule to describe signal changes against personal baseline. Muse itself hedges ("difference in years, never an absolute number", trend over single reading), which supports showing differences and trends rather than verdicts.

### Gaps
- Colours of the calm/neutral/active timeline and the exact chart form (stacked area, line, bands) in the current app were not retrievable.
- I found no official description of how fNIRS "Brain Oxygenation" is plotted (HbO/HbR lines, single index, units). One reviewer says it "compares… oxyhemoglobin and… deoxyhemoglobin" (search snippet, unverified). — [search summary of Athena reviews](https://www.diygenius.com/muse-s-athena-review/)
- ENSO AI coach UI and wording: no detailed description found. One Trustpilot user says "I really like the AI feedback." — [Trustpilot](https://ca.trustpilot.com/review/choosemuse.com)
- "Mind Battery" or a "Focus sessions" feature: no evidence found that these exist under those names.

---

## 4. Muse S Athena specifics: fNIRS, oxygenation, and the 2025–26 app changes

### Takeaway
Athena (2025) adds a 5-optode fNIRS sensor. The app exposes it through eyes-open "Mental Strength Training": the owl task, Flight and Recovery Boosts, a Strength Score out of 100, a "Brain Oxygenation" graph, and "% in High Strength Range". Muse explains it as "blood oxygenation in the prefrontal cortex as a proxy for cognitive effort". No InteraXon validation paper exists.

### Cited Findings
- Hardware:
  - "first consumer wearable with both EEG and fNIRS";
  - 5-optode fNIRS at 64 Hz;
  - EEG raised from 12- to 14-bit;
  - triple-wavelength PPG;
  - silver-thread sensors;
  - BLE 5.3;
  - USB-C;
  - colours Carbon and Opal.

  — [Muse support: Athena What's New](https://choosemuse.my.site.com/s/article/Muse-S-Athena-What-s-New?language=en_US)
- Muse wording: "fNIRS sensor tracks blood oxygenation in the prefrontal cortex as a proxy for cognitive effort." A reviewer paraphrases: "fNIRS… shows how hard your brain is working." — [Muse product page / search summary](https://choosemuse.com/products/muse-s-athena); [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)
- Claims seen in reviews: fNIRS training "reduced distractibility by 50%". No independent study was found. — [search summary of reviews](https://stopanxiety.org/muse-s-athena-review/)
- This repo's prior research found no InteraXon fNIRS validation paper, and the oxygenation algorithm is closed. — local: `C:/Users/benja/Documents/GitHub/MuFuse/docs/research/2026-11-25-athena-fnirs-resources.md` (lines 107, 430)
- Price context: $474.99 for the device, or $519.98 bundled with 1 year of Premium. — [Outliyr](https://outliyr.com/muse-athena-review)

### Inferences
- The fNIRS user story is "effort" (eyes-open, push harder, owl flies), not "oxygen levels" as a health number. Showing a relative, experimental effort trace with no absolute units fits both Muse's framing and MuFuse's "experimental, relative units" rule.

### Gaps
- No official "Muse app 3.0" branding was found. Changes were incremental: v47 tabs, v50 ENSO, v55 Today and Practice Plan, v56 Brain Health estimate.
- No source showed whether live oxygenation is visible outside Strength sessions; a reviewer claims there is a "livestream", unverified.

---

## 5. Educational content and language

### Takeaway
Muse teaches through onboarding tutorials and per-mode explainers in plain, positive language: "wandering", "resting", "deep restful focus", "mindfulness muscle". The marketing language is wellness and "brain health / mental fitness". Every health score carries a "general wellness, not a medical device" disclaimer. The company does not disclose what "calm" measures.

### Cited Findings
- The app "guides you through setup, the science, each feature & mode, and how to interpret the results of each session"; its tutorials are useful "once you return to them". — [Outliyr](https://outliyr.com/muse-athena-review)
- Onboarding graphs could not be found again later: "nowhere in the app seemed to allow viewing them again." — [selftaughtjapanese.com](https://selftaughtjapanese.com/2026/02/10/an-honest-review-of-muse-2-the-brain-sensing-headband/)
- Language: Active = "wandering mind", Neutral = "natural resting state", Calm = "deep restful focus on your breath"; recoveries train the "mindfulness muscle". — [Muse 2 starter guide](https://choosemuse.com/pages/starter-guide-muse-2); [Muse blog snippet](https://choosemuse.com/blog/what-is-neurofeedback-and-biofeedback/)
- Claims and disclaimers:
  - Muse calls itself "a general wellness product, not a medical device".
  - Sleep staging claims "88–96% per-stage agreement with PSG".
  - Sleep Assist is said to ease toward sleep "55% faster", with no source given.

  — [Muse blog June 2026](https://choosemuse.com/blogs/news/consumer-brain-health-wearables-eeg)
- Opacity: the company "declined to reveal what, exactly, the app is measuring when reporting 'neutral' and 'calm'" (Outside). TechRadar: "presented with numbers and little explanation as to how they compare to anyone else's scores." Both are search snippets. — [Outside Online](https://www.outsideonline.com/health/wellness/can-headbands-help-you-get-better-meditation/?scope=anon); [TechRadar Muse 2 review](https://www.techradar.com/reviews/muse-2-review/2)

### Inferences
- **[GENERIC]** These are reusable: describing states as wandering/resting/focused rather than good/bad, rewarding "returning", and putting disclaimers inline on health-style scores. MuFuse's stricter rules ("signal vs personal baseline", never "you are…") go further than Muse, which does say things like "how calm I was".
- A clear gap to fill: explain the method (which bands, which sensors, baseline, lag) next to each number, which Muse withholds.

### Gaps
- I could not retrieve in-app copy on EEG or alpha explanations, or the Health tab "tips".

---

## 6. User sentiment

### Takeaway
Users praise the simplicity, the bird sounds, fast pairing, sleep tracking (comparable to Garmin), and visible progress over time. They complain about:
- fit and contact (especially at the ears, and on Athena);
- Bluetooth drops mid-session;
- an opaque or inconsistent "calm" score and audio that feels random or delayed;
- the subscription gating cognitive metrics and meditations;
- no raw data or CSV export, which pushes users to Mind Monitor ($14.99) for live brainwaves.

### Cited Findings
- App Store (US): 4.3/5 from about 1.5K ratings. Older reviews ask for CSV or raw export ("would rate 5 stars" with CSV) and report Apple Health sleep sync breaking around v25.1 and fixed in 25.2. — [App Store](https://apps.apple.com/us/app/muse-brain-health-sleep/id849841170)
- Trustpilot: 3.9/5 from 2,464 reviews (5★ 59%, 1★ 14%). Quotes include:
  - "Bluetooth connection is not always stable and keeps disconnecting";
  - "Connection frequently drops out mid meditation";
  - "Software is very limited and feels like locked";
  - "There is a generous free tier";
  - "I really like the AI feedback";
  - complaints about weekday-only support.

  The site's AI summary flags battery life. — [Trustpilot](https://ca.trustpilot.com/review/choosemuse.com)
- Calm score doubts: "I would be sure I was very calm, but it gave me a low number"; posture changed results; graphs "plateau around 4:30". The Muse app "was probably not communicating that to me as honestly as the Mind Monitor app"; Mind Monitor "was $15" and was needed to see live brainwaves; meditations behind a paywall at "around $100 a year." — [selftaughtjapanese.com, Feb 2026](https://selftaughtjapanese.com/2026/02/10/an-honest-review-of-muse-2-the-brain-sensing-headband/)
- Athena reviewers:
  - Outliyr: "The overall user interface and layout is a bit confusing"; "overwhelmed navigating through the vast library"; praise for fast signal lock and session logs.
  - Gadgets & Wearables: sleep stats close to a Garmin Forerunner 955; wishes cognitive metrics were free; the pod "can shift slightly, which might end a session early"; sleep tracking needs the app open.

  — [Outliyr](https://outliyr.com/muse-athena-review); [Gadgets & Wearables](https://gadgetsandwearables.com/2025/04/14/muse-s-athena-review/)
- Mind Monitor is the de facto raw-data companion. Its App Store listing states "Not an Official Muse app". — [Mind Monitor App Store](https://apps.apple.com/us/app/id988527143)

### Inferences
- Opportunities for a third-party desktop tool:
  - honest signal-quality display during the session;
  - raw and derived data export;
  - an explained method behind each number;
  - no paywall on one's own data;
  - gaps shown rather than hidden.

### Gaps
- Reddit r/Muse threads were not returned by search, so no first-hand Reddit quotes are included. YouTube reviews were not examined.

---

## 7. Brand guidelines for third-party developers

### Takeaway
InteraXon requires SDK developers to follow its "then-current branding guidelines", which are not publicly posted and must be requested from branding@interaxon.ca. Muse marks may not be used in products, company names or marketing without written consent. This repo's earlier survey recorded two specific rules: don't replicate the horseshoe, and label apps "Not an Official Muse application". Mind Monitor's listing follows that pattern.

### Cited Findings
- Developers agree to comply with InteraXon's "then-current branding guidelines" (website or branding@interaxon.ca). Marks may not be used "in press releases, products, company names, or marketing without prior express written consent." InteraXon may modify the guidelines at any time. — [Muse Terms of Service](https://choosemuse.com/legal/terms-of-service); [Muse Legal](https://choosemuse.com/pages/legal)
- Official logos and assets are on Brandfolder. — [Muse Brandfolder](https://brandfolder.com/muse)
- Horseshoe prohibition and the "Not an Official Muse application" notice: recorded in the repo, not re-verified online this session. — local: `C:/Users/benja/Documents/GitHub/MuFuse/docs/research/2026-11-26-muse-docs-and-oss-survey.md`; `docs/BRAND.md`
- Precedent: Mind Monitor states "Not an Official Muse app". — [Mind Monitor App Store](https://apps.apple.com/us/app/id988527143)

### Inferences
- Allowed in practice: nominative reference ("works with Muse S Athena") plus the disclaimer.
- Avoid:
  - Muse logos and wordmark styling;
  - "Muse" in the product name (MuFuse's BRAND.md already addresses this);
  - the horseshoe;
  - signature metaphors and names (birds as calm reward, owl, recovery stars, Muse points, Brain Recharge, Brain Age).

### Gaps
- The full InteraXon Branding Guidelines document was not found publicly. Request it from branding@interaxon.ca to confirm the exact wording of the horseshoe rule.
