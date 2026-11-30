# UI/UX patterns in physiology and wellbeing apps (Oura, WHOOP, Apple, Garmin, Fitbit/Google, Calm/Headspace/Endel) as models for a brain/body self-understanding desktop app

Research date: 2026-11-29. Scope: about 17 searches and fetches. Primary sources were vendor help centres (Apple, Google/Fitbit, Oura, Garmin), vendor blogs, and two academic papers. Some pages could not be read: WHOOP's own insights page and a WebPronews piece on Oura both returned HTTP 403, so the WHOOP details come from search-result summaries of WHOOP pages. Samsung Health was not researched (no budget left). Claims not supported by a source I actually saw are in the Gaps sections.

## Baseline-relative framing: how leading apps phrase deviations and set "your usual" ranges

### Takeaway
All the leaders compare each reading with a personal baseline, not a population norm. Each has a stated learning period: Apple Vitals 7 nights, Oura up to 2 weeks with 14-day weighted averages measured against a 2-month long-term average, Fitbit Body Response about 1 month. Deviations appear as categories (High / Typical / Low; "outside your typical range") and come with possible everyday causes, not diagnoses. A single deviation is not raised; Apple waits for at least two metrics to deviate together before it notifies.

### Cited Findings
- **Apple Vitals (watchOS 11+).** The user must "Wear your Apple Watch to sleep for 7 days to establish your typical range". The app "establishes a typical range for each" overnight metric (heart rate, respiratory rate, wrist temperature, blood oxygen, sleep duration). — [Apple Support 120142](https://support.apple.com/120142)
- Apple raises a deviation only when it is corroborated: "If multiple metrics are outside of your typical range, you get a notification the next morning". By default this means at least two overnight metrics. — [Apple Support 120142](https://support.apple.com/120142); [Apple Watch User Guide, Vitals](https://support.apple.com/en-au/guide/watch/apd15aa7ed96)
- Apple's notification "tells you possible factors that may have caused the outliers", naming "your medications, elevation, alcohol intake, or even illness". These are everyday explanations, not a diagnosis. — [Apple Support 120142](https://support.apple.com/120142)
- Apple's look-back view: the States view shows "the number of days your vitals were within a High, Typical, or Low range during the selected timeframe", and the Metrics view shows an outlier count per metric. Apple uses three plain bands and counts, not z-scores. — [Apple Support 120142](https://support.apple.com/120142)
- Apple's disclaimer: "Vitals app measurements are not intended for medical use… consult your healthcare provider prior to making any decisions related to your health." — [Apple Support 120142](https://support.apple.com/120142)
- Search snippets of Apple's guide say HRV replaces sleep duration in Vitals on Series 12 / Ultra 4. I saw this only in snippets, not on a fetched page. — [Apple Support (en-my)](https://support.apple.com/en-my/120142)
- **Oura Readiness.** "Balance" contributors (Activity Balance, HRV Balance, Sleep Balance) "use 14-day weighted averages", with the past 2–5 days weighted most. These are compared with a long-term average "over the past two months". — [Oura Help: Readiness Score](https://support.ouraring.com/hc/en-us/articles/360025589793)
- Oura's score bands are Optimal (85–100), Good (70–84), Fair (60–69) and **"Pay Attention"** (0–59). A score of 85+ shows a crown icon. "Scores below 70 indicate that you may benefit from prioritizing rest and recovery." Oura also says some variation is healthy because it shows you are challenging your body in manageable ways. — [Oura Help: Readiness Score](https://support.ouraring.com/hc/en-us/articles/360025589793)
- Oura shows body temperature as a deviation from personal baseline, with 0.0 meaning typical. Temperature can lower Readiness but never raise it. The app needs up to two weeks to learn your averages. These points come from a search summary of Oura help pages. — [Oura Help: Readiness contributors](https://support.ouraring.com/hc/en-us/articles/360057791533)
- **Fitbit/Google Body Response.** Over the first month, the algorithm builds a personal baseline so it can better detect acute changes. — [Google blog: How we trained Fitbit's Body Response feature](https://blog.google/products-and-platforms/devices/fitbit/how-we-trained-fitbits-body-response-feature-to-detect-stress/)
- Fitbit deliberately frames the event as "body response" or arousal, not "stress". Google says "many of these same physiological signals occur when something positive or exciting is happening", so the signal alone cannot tell you it was stress, and the user's own log interprets it. — [Google blog](https://blog.google/products-and-platforms/devices/fitbit/how-we-trained-fitbits-body-response-feature-to-detect-stress/)
- Fitbit's help page defines body responses narrowly: they are "generated when your physiological signals indicate a sudden and rapid increase in autonomic nervous system activity". It lists benign triggers ("standing up quickly, brief walks, eating, caffeine, or the onset of illness") and states that body responses "don't track overall perceived stress levels". — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)
- Fitbit's daily Stress Management Score is written so that higher means "your body is showing fewer physical signs of stress". The wording is about the body's signs, not about the person. — [Google blog: measure stress with Fitbit](https://blog.google/products/fitbit/measure-stress-fitbit-google-pixel-watch/) (via search summary)
- **WHOOP.** WHOOP AI can explain terms such as HRV "in plain language" and connect them to "your own trends and baselines". This comes from a WHOOP-hosted podcast page, so it is promotional. — [WHOOP podcast 240](https://www.whoop.com/us/en/thelocker/podcast-240-whoop-coach-the-most-personalized-ai-powered-coach/)
- **Explainable baselines build trust.** In a field study, participants accepted mismatches between data and expectation more readily when they understood the baseline or could adjust it. — [Data-Expectation Gap, arXiv 2501.11556](https://arxiv.org/html/2501.11556v1)

### Inferences
- A pattern that transfers to EEG/HR: (1) state a learning period openly ("learning your usual: 5 of 7 sessions"); (2) after that, use three bands, "lower than usual / your usual / higher than usual"; (3) raise something only when it persists or agrees with another signal (Apple's two-metric rule, which mirrors MuFuse's 15 s median z ≥ 2 rule); (4) attach everyday possible factors (caffeine, posture, talking, movement), never conditions.
- Fitbit's choice of "body response" over "stress", and its note that excitement produces the same signals, is a direct model for MuFuse's rule "describe signal changes vs baseline; never 'you are anxious'".
- Oura's "Pay Attention" label and crown icon put a value judgement on the score. MuFuse's brand rule that status colours grade signal quality, never the person, avoids this. Oura is a cautionary example here, not one to copy.

### Gaps
- I could not confirm WHOOP's exact deviation wording (for example, "HRV is X% below your 30-day average") or its recovery colour bands from a fetched primary page; WHOOP pages returned 403.
- Apple does not publish how it computes the "typical range" or its outlier threshold; the help page does not say.
- Garmin's stress scale wording (rest / low / medium / high) and Samsung Health were not checked against primary sources.

## Showing missing data, poor-quality data and uncertainty

### Takeaway
Consumer apps mostly handle poor data by **not scoring** and showing that as a distinct visual state. Garmin's grey bars mark times "too active to determine" stress, and Fitbit switches the detector off during exercise. Few apps show quantitative uncertainty. Research shows that mismatches between the data and what users feel or expect erode trust, and that uncertainty shown openly can prompt reflection instead of only causing doubt.

### Cited Findings
- **Garmin.** On the stress/Body Battery graph, "Gray bars indicate times when you were too active to determine your stress level", and blue bars mark rest. Unscorable periods are drawn as a neutral colour of their own, not as zero and not as a gap. — [Garmin Forerunner 965 manual, Body Battery](https://www8.garmin.com/manuals-apac/webhelp/forerunner965/EN-SG/GUID-DC1CDE44-C3A4-459E-B10D-B711D9DF8B26-7186.html)
- Garmin recommends wearing the device during sleep for more accurate Body Battery, and the level updates when the watch syncs. Garmin has a dedicated "Tips for Improved Body Battery Data" page, so data-quality guidance sits in a help page of its own. — [Garmin: Tips for Improved Body Battery Data](https://www8.garmin.com/manuals/webhelp/GUID-DA71CC59-DC5F-4E35-BBC3-33D588DADC81/EN-US/GUID-77DAE539-D617-45E9-A471-F21C4432245D.html)
- User forums report poor overnight stress and Body Battery readings ("stress is not measuring rest periods"). Unexplained quality failures generate support questions. — [Garmin forums](https://forums.garmin.com/apps-software/mobile-apps-web/f/garmin-connect-mobile-andriod/229444/stress-and-body-battery-measuring-problems)
- **Fitbit.** The Body Response algorithm is disabled during detected exercise, because the signals then likely come from the workout. Fitbit avoids false events by suppressing them, not by flagging them. — [Google blog](https://blog.google/products-and-platforms/devices/fitbit/how-we-trained-fitbits-body-response-feature-to-detect-stress/)
- **Research: the "data-expectation gap"** (2025; 200 Amazon reviews plus a 3-week field study with 16 Fitbit Inspire 3 wearers). Users judge data through a *data-logic mismatch* (implausible given their assumptions, the most common), a *data-measurement mismatch* (another device disagrees) and a *data-feeling mismatch* (the data contradict how they feel, for example about stress or sleep). Mismatch types include false detection, missed detection, high fluctuation, over- or underestimation and delayed response. Mistrust builds as mismatches repeat. — [arXiv 2501.11556](https://arxiv.org/html/2501.11556v1)
- The same paper finds that scores which conflict with how users feel cause frustration or lower motivation, and that users missed features buried in menus. — [arXiv 2501.11556](https://arxiv.org/html/2501.11556v1)
- A CACM article separates "input uncertainty" (sensor or measurement) from "output uncertainty" (users cannot tell what an inference means) and asks how each should be communicated to keep trust. — [CACM 2018, Uncertainty in current and future health wearables](https://cacm.acm.org/magazines/2018/12/232877-uncertainty-in-current-and-future-health-wearables/fulltext)
- A CHI 2014 work-in-progress paper found activity-tracker users "sensitive to all seven types" of data error, and that the errors hurt their confidence. Its pilot interface let users annotate or revise data while keeping provenance. — [Southampton eprint, CHI 2014 WIP](https://eprints.soton.ac.uk/362097/1/chi2014-padd-wip-final_submitted_to_sheridan.pdf)
- An interview study (ACM, about DIS 2020) found that uncertainty can also act "as a trigger and facilitator to reflection", not only as a barrier. — [ACM DOI 10.1145/3357236.3395448](https://www.springerprofessional.de/doi/10.1145/3357236.3395448) (seen in a search summary only)
- Tracker accuracy limits are real: one 2021 study found trackers identified deep sleep correctly only 59% of the time. — [Sleep Foundation: Orthosomnia](https://www.sleepfoundation.org/sleep-health/orthosomnia) (secondary)

### Inferences
- Make "could not read" a visible state of its own, styled differently from "low" (Garmin's grey). For EEG this means a "signal not readable" band when the quality engine fails a second, never a flat zero line and never an interpolated line.
- Hold back interpretations during known confounders, as Fitbit does during exercise. MuFuse's quality engine (movement, eye, tension) can play the role of Fitbit's exercise detector.
- Design for the data-feeling mismatch. Give the user a one-tap "this doesn't match how I feel" response and log it as data. The CHI 2014 annotation pilot and the DIS finding that uncertainty can prompt reflection both support this.
- Keep data-quality explanations one tap away and visible, not in settings; users missed buried features.

### Gaps
- I found no primary source showing Oura, WHOOP or Apple displaying error bars or confidence intervals on daily metrics. This fits my impression that they don't, but I did not verify it.
- I did not check how Apple Vitals shows nights with too little wear.

## Prompting reflection and logging context (Fitbit's model, Apple State of Mind, WHOOP Journal, Oura tags)

### Takeaway
Fitbit/Google's Body Response is the closest model. The device detects an arousal event in real time, about 10 minutes later sends a gentle prompt to "reflect on your current state", and offers three equal choices: log one or more moods, do a guided breathing exercise, or take a walk. Logged moods are then drawn on the same timeline as the body events. Apple State of Mind adds a well-researched way to log feelings: valence on a scale from very unpleasant to very pleasant, plus as many emotion labels as the user wants, with momentary emotion kept separate from daily mood. WHOOP's Journal collects yes/no behaviour logs for later correlation.

### Cited Findings
- **Fitbit/Google Body Response flow.** The device detects the pattern in real time and the user gets an alert about 10 minutes later, prompting them to "reflect on your current state". Tapping the notification lets them "quickly log how you feel". In the app: Health tab → Mental wellbeing → Body responses → Log mood → "Choose one or more moods to log" → Save. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)
- The notification also offers a guided breathing exercise or a walk. Reflecting is one of three actions, not the only one. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928); [Google blog](https://blog.google/products-and-platforms/devices/fitbit/how-we-trained-fitbits-body-response-feature-to-detect-stress/) ("the opportunity to either reflect on what may be causing your stress" or take steps such as guided breathing or walks)
- In the look-back view, the daily timeline overlays body responses with logged moods and reflections "so you can spot triggers", with D / W / M / 3M / Y ranges. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)
- Pixel Watch 2–4 can also send "signs of stress or worry" notifications that prompt mood reflection. **They are off by default** and must be turned on. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)
- Fitbit's stated rationale, from search summaries of a Fitbit interview: a stress response happens because "you, your brain, your mind have appraised the situation as stressful", so reflecting on what you were thinking helps. This is appraisal-style reasoning. — [Android Authority Fitbit interview](https://androidauthority.com/fitbit-interview-body-response-3325800) (seen in a search summary only; not fetched)
- Fitbit validated the classifier with a lab social-stress test (mock "dream job" interview plus a surprise maths test before three "judges"), then a one-week field phase where wearers logged their stress levels. — [Google blog](https://blog.google/products-and-platforms/devices/fitbit/how-we-trained-fitbits-body-response-feature-to-detect-stress/)
- **Apple State of Mind (iOS 18 / watchOS 11, Mindfulness app).** Valence is "a self-reported measure of how good or bad someone is feeling", on a negative-to-positive scale. An emotion is short-lived (seconds to minutes); a mood lasts hours or days. Users choose descriptive labels (for example joyful, content, worried) from a long list, as many as they like. Apple says it designed this "in close collaboration with Emotion Science experts" and that "the more specific someone is while describing their feelings, the more clinical benefit" they get. — [WWDC24 session 10109](https://developer.apple.com/videos/play/wwdc2024/10109/); [Mindfulness app listing](https://apps.apple.com/us/app/mindfulness/id1560383515)
- **WHOOP Journal.** Users answer yes/no behaviour questions. WHOOP analyses a behaviour only after **at least 5 "yes" and 5 "no" entries within 90 days**, and recommends tracking no more than about 10 behaviours at once. Wareable notes that sparse journalling leaves the Insights screen mostly empty. — [WHOOP: behaviour insights](https://www.whoop.com/ca/en/thelocker/a-new-way-to-see-insights-on-which-behaviors-affect-your-recovery/) (403 when fetched; seen in a search summary); [WHOOP: the WHOOP Journal](https://whoop.com/thelocker/the-whoop-journal); [Wareable](https://www.wareable.com/fitness-trackers/whoop-launches-new-insights-featur)

### Inferences
- Model for MuFuse (EEG plus PPG): when an observation starts (15 s median z ≥ 2), wait a few minutes, then send one quiet prompt with three equal options (log how you feel / breathe / dismiss), as Fitbit does. Make the stronger "stress-like" prompts opt-in, as Pixel's are off by default.
- For the log itself, use Apple's two-step pattern: a pleasant-to-unpleasant slider, then optional multi-select labels, with "right now" kept separate from "today". It is low-effort, backed by emotion science, and avoids a single forced category.
- The delay (about 10 minutes) and the overlay timeline matter. Logging happens after the moment, and the review timeline is where the meaning gets made.
- MuFuse's random check-ins (≥ 30%) go further than Fitbit's event-triggered prompts. Event-triggered logs only sample moments when the body was aroused, which biases any correlation. MuFuse's evaluation already counts random check-ins only; this is a methodological edge worth keeping and stating to users.

### Gaps
- I did not obtain Fitbit's mood label list.
- I could not verify Oura's Tags UI or its "Symptom Radar" wording from primary pages.
- I did not find published notification rates or user-burden data for Fitbit Body Response.

## Correlation insights ("when you log X, your Y tends to…") and how sample size and uncertainty are stated

### Takeaway
WHOOP is the clearest example: a hard minimum number of observations (5 yes and 5 no in 90 days), effects shown as a change in recovery, and an explicit "not causation" disclaimer. The industry does not show confidence intervals or p-values in consumer UIs; the thresholds are where the rigour sits.

### Cited Findings
- WHOOP needs at least 5 yes and 5 no logs for a behaviour within a 90-day window, then shows whether the behaviour goes with higher or lower Recovery. It states that results reflect personal patterns and do not prove cause and effect. — [WHOOP behaviour insights](https://www.whoop.com/ca/en/thelocker/a-new-way-to-see-insights-on-which-behaviors-affect-your-recovery/) (via search summary); [WHOOP: guide to self-experimentation](https://www.whoop.com/the-locker/guide-to-self-experimentation-whoop-journal/)
- WHOOP's Locker frames this as "self-experimentation". Behaviour logs are treated as personal experiments rather than findings. — [WHOOP guide to self-experimentation](https://www.whoop.com/us/en/thelocker/a-guide-to-self-experimentation-optimizing-your-habits-for-performance/)
- Fitbit's timeline overlay helps users "spot triggers" by eye, with no computed correlation. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)

### Inferences
- MuFuse's journal rules (n ≥ 3, show n, effect in points, the word "hypothesis") are already stricter in tone than WHOOP's. WHOOP's 5+5 within a window is a defensible reference point if MuFuse wants a minimum per arm.
- A suggested phrase: "On days you logged *coffee after 2 pm* (n = 6) vs not (n = 9), your evening alpha share was 4 points lower — a hypothesis, not a cause." This combines WHOOP's structure with MuFuse's honesty rules.
- Show a stated "not enough logs yet: 3 of 5" state rather than an empty screen (Wareable's critique of WHOOP).

### Gaps
- I could not read the WHOOP Monthly Performance Assessment layout or wording (pages returned 403).
- I found no published evaluation of whether users understand or misread these correlation cards.

## Harms (orthosomnia, score anxiety, over-reliance) and design guidance to avoid them

### Takeaway
"Orthosomnia" (Baron et al., 2017) names a real but loosely defined harm: preoccupation with perfect tracker-defined sleep that worsens sleep. Survey estimates of at-risk users range from 3% to 31% depending on how the screen is defined. Vendors have started to soften scores and use more "compassionate" wording, but I found no rigorous trial of interventions. Evidence-informed defaults: make alerts opt-in, raise only corroborated deviations, describe body signals rather than judge the person, and make "variation is normal" part of the copy.

### Cited Findings
- Orthosomnia was coined by Baron et al., *J Clin Sleep Med* 2017;13:351–354, "Orthosomnia: Are some patients taking the quantified self too far?". It is described as "an unhealthy preoccupation with achieving perfect sleep as defined by these tracking devices". — [Brain Sciences 2024, PMC11592250](https://pmc.ncbi.nlm.nih.gov/articles/PMC11592250/)
- A 2024 cross-sectional study (n = 523, median age 21, 81% female): algorithm-defined orthosomnia prevalence was 3.0% (APSQ ≥ 40), 8.6% (≥ 35) and 14.0% (≥ 30). Cases had higher insomnia scores (median AIS 8 vs 4 at ≥ 30, p < 0.001). The algorithm is not validated against clinical diagnosis, and the paper's own conclusion ("approximately 2%") does not match its results. — [PMC11592250](https://pmc.ncbi.nlm.nih.gov/articles/PMC11592250/)
- A SLEEP 2026 supplement abstract (nationally representative US panel, n = 1,280) reported that 30.9% of sleep trackers screened positive for orthosomnia risk, using an adapted PHQ-2-style screen. That measures risk, not diagnosis. — [SLEEP 49(Suppl 1) A246](https://academic.oup.com/sleep/article/49/Supplement_1/A246/8674102) (seen in a search summary only)
- The Sleep Foundation notes that orthosomnia is not a formal diagnosis, that its evidence base is small, and that affected people tend to believe trackers are highly accurate. — [Sleep Foundation](https://www.sleepfoundation.org/sleep-health/orthosomnia)
- The over-trust risk is real: the data-expectation-gap study describes users weighing whether to "trust themselves or the technology more". — [arXiv 2501.11556](https://arxiv.org/html/2501.11556v1)
- Commentary on Oura reports a 2025 interface shift toward "Rest Mode" and more "compassionate" messaging aimed at score anxiety, and CEO Tom Hale promoting a more "chill" approach to tracking. Only one source made the 2025 claim and I could not corroborate it. — [AOL: "Oura ring judging"](https://www.aol.com/articles/oura-ring-judging-160543237.html); [WebPronews](https://www.webpronews.com/the-paradox-of-the-quantified-self-why-oura-is-betting-its-future-on-telling-users-to-care-less-about-daily-data) (403 when fetched)
- Oura states that a perfect 100 is designed to be rare, and that some variation in Readiness is healthy. — [Oura Help: Readiness](https://support.ouraring.com/hc/en-us/articles/360025589793); [Oura blog: Readiness Score](https://ouraring.com/blog/readiness-score/)
- A University of Maryland essay (Wickwire) asks whether sleep trackers make users "ontologically insecure", that is, whether people trust the device over their own felt experience. — [UMSOM PDF](https://www.medschool.umaryland.edu/media/som/news/news-logos/Are-Sleep-Trackers-Making-Us-Ontologically-Insecure_Wickwire.pdf) (title seen in search only)
- AI coaches carry the same risk. Oura's Advisor ships with "not a medical device… not intended to diagnose, treat, cure, monitor, or prevent" and tells users to consult a doctor before changing medication, nutrition or workouts. Nautilus discusses "the pitfalls of AI health coaches". — [Oura Advisor press release](https://www.silicon.co.uk/press-release/oura-advisor-an-ai-powered-personal-health-companion-now-rolling-out-to-all-oura-members); [Oura Help: Advisor](https://support.ouraring.com/hc/en-us/articles/39512345699219/); [Nautilus](https://nautil.us/the-pitfalls-of-ai-health-coaches-522836)

### Inferences
- Design guidance this evidence supports: (1) no single 0–100 score of the person; show describable signals vs baseline (Fitbit's body-not-person wording; MuFuse already does this); (2) no crowns, streaks or "pay attention" alarms on body states; (3) opt-in for more intrusive prompts (Pixel's default-off precedent); (4) corroborated, next-day summaries rather than real-time alarms for deviations (Apple's two-metric, next-morning rule); (5) normalise variation in copy (Oura's "variation is healthy"); (6) always offer "this doesn't match how I feel", which puts the user's own felt sense first and counters over-trust and "ontological insecurity".
- For an EEG app the risk may be higher than for sleep: brain data feels like mind-reading. MuFuse's filter rules (no mind reading, no diagnosis) map directly onto the orthosomnia-prevention guidance.

### Gaps
- I found no controlled study showing that hiding scores or using descriptive language reduces anxiety; the guidance is expert opinion plus product decisions.
- I could not confirm whether Oura now offers a setting to hide the Readiness number.
- I did not verify the full text of the SLEEP 2026 abstract.

## Calm aesthetics and live vs look-back views (Calm, Headspace, Endel, Apple Breathe)

### Takeaway
Calm apps rely on restraint: slow transitions (Calm about 400–500 ms, per one unofficial analysis), soft blue or green palettes for calm, custom illustration instead of mystical imagery (Headspace), and a near-monochrome look where context drives the experience (Endel). Low contrast is not the same as calm; legibility must be kept. On live vs look-back, the physiology apps separate an in-the-moment event or prompt (Fitbit's 10-minute-later alert, the watch breathing session) from a look-back timeline with D/W/M/3M/Y ranges and band counts (Fitbit timeline, Apple Vitals States view).

### Cited Findings
- Headspace's head of design, Anna Charity, told Apple that people are often put off meditation by mystical imagery such as chakras, pebbles and incense, so the brand avoids those cues. — [App Store story "Behind the scenes" (Headspace)](https://apps.apple.com/kz/story/id1355149172) (via search summary)
- A third-party design guide describes Headspace's system as custom illustration under strict rules, breathing animations, and an emotion-to-colour mapping (soft blues and sage greens for calm, warm oranges for focus). — [Blake Crosley, Headspace: Designing for calm](https://blakecrosley.com/guides/design/headspace) (secondary, unofficial)
- After diary-study research, Headspace saw a 10% relative increase in week-2 engagement, and found that new users needed more guidance. This supports layered onboarding and education. — [Raw Studio case study](https://raw.studio/?p=1771) (secondary)
- Calm's interface is described as built on restraint, with transitions of about 400–500 ms, roughly double the usual 150–200 ms. A screen analysis warns that "low contrast is not the same as calm". — [one-page essay "calm"](https://one-page-orpin.vercel.app/blog/calm); [ScreensDesign: Calm onboarding](https://screensdesign.com/articles/calm-onboarding-design/) (both unofficial)
- Endel uses a greyscale, black-and-white palette, with sound driven by context and personal inputs (heart rate, weather, motion, light). — [UX Planet critique of Endel](https://uxplanet.org/product-design-critique-endel-235d345ae136) (single critique, paywalled)
- Fitbit's in-the-moment layer is a notification with quick actions (log mood / breathe / walk); its look-back layer is a timeline overlay with D/W/M/3M/Y views. — [Fitbit Help 14237928](https://support.google.com/fitbit/answer/14237928)
- Apple separates live from look-back. A morning notification covers last night; the Health app holds States (days High/Typical/Low) and per-metric outlier counts over a chosen timeframe. — [Apple Support 120142](https://support.apple.com/120142)
- Fitbit offers EDA Scan, a spot-check of EDA during a breathing or mindfulness session, so the live measure is tied to a calming activity. — [Fitbit stress technology page](https://www.fitbit.com/technology/stress) (via search summary)

### Inferences
- For MuFuse's desk strip, the live view should be quiet and ambient: a slow horizon, transitions of at least 400 ms, no alarms. Detail belongs in the look-back (timeline plus "days in usual range" counts). This matches 005d's "quiet horizon" direction.
- Layered education fits Headspace's finding that new users need guidance. Show one plain line on the surface ("alpha share higher than your usual"), a "what is this?" tap for a short explainer, then the method (baseline window, n, quality). WHOOP AI's plain-language explanation of HRV is the AI-era version of this layer.
- Keep legibility high (IBM Plex, enough contrast) even in a calm palette.

### Gaps
- I did not fetch Apple's Human Interface Guidelines on health or mindfulness, or details of the Apple Breathe animation (petals expanding and contracting in time with breath, as I recall); not verified this session.
- I found no official design-system publication from Calm, Headspace or Endel; all aesthetic claims are from secondary sources of uneven authority.
- No source compared calm aesthetics against outcomes such as anxiety or engagement in a controlled way.
