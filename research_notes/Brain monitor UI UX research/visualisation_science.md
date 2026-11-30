# Visualising EEG and fNIRS to non-experts for self-understanding and interoception, without overclaiming

Scope: evidence-based design principles for a desktop live view of a headband with 2 forehead EEG
sensors (AF7/AF8), 4 forehead fNIRS detectors (short + long channels, relative ΔHbO/ΔHbR,
experimental), PPG heart rate and motion. Researched 2026-11-29.

Source-handling note for the report writer. Items marked **[verified]** were read in full text or
in a substantive abstract or search extract this session. Items marked **[prior knowledge, DOI not
re-fetched]** are well-known papers cited from the researcher's background knowledge with their DOI.
The DOI is given so it can be checked, but the specific claim was not re-read this session. Weight
them accordingly. Evidence strength is given as: **strong** (meta-analysis or consensus),
**moderate** (several controlled studies), **weak** (single small study, pilot or design case
study), or **design argument** (HCI position paper or qualitative work).

---

## 1. Feedback modality, continuity, latency and abstraction in neurofeedback: what helps learning and engagement?

### Takeaway
Visual feedback is the default but, on its own as a simple bar, it shows the smallest training
effects. Richer ("complex": animated or game-like) and audiovisual displays do better in a 2025
meta-analysis, though the evidence is imprecise. EEG feedback should be fast (short latency
measurably helps alpha training). Haemodynamic (fNIRS) feedback is inherently delayed and noisy, so
block-averaged or delayed summaries are a legitimate choice. For eyes-closed use, sound is the only
workable channel, and small studies suggest auditory alpha feedback is about as effective as visual.

### Cited Findings
- **Meta-analysis of non-clinical real-time neurofeedback (39 studies, 55 groups, PROSPERO-registered), 2025 [verified; strong, but heterogeneous].** First-to-last-session effect by display type: simple visual SMD 0.16 [0.07, 0.25] (k=15); simple audiovisual 0.59 [−0.01, 1.19] (k=4); simple audio 0.28 [−3.19, 3.75] (k=2); complex (animations, games, dynamically changing shapes) 0.50 [0.29, 0.71] (k=14). The subgroup difference was significant (p<0.01). The overall effect was small (SMD 0.32, I²=76%), with evidence of publication bias (Egger p=0.04). Monetary or extrinsic reward made no significant difference. Only 2 studies used intermittent feedback (vs 43 continuous), too few to compare. — [Galang et al. 2025, Front. Hum. Neurosci.](https://www.frontiersin.org/journals/human-neuroscience/articles/10.3389/fnhum.2025.1652607/full)
- Caveat on that meta-analysis: "complex" lumps gamification with animation, so the advantage cannot be attributed to games specifically. The audiovisual CI crosses zero. — [Galang et al. 2025](https://www.frontiersin.org/journals/human-neuroscience/articles/10.3389/fnhum.2025.1652607/full)
- **BCI feedback modality systematic review (2020) [verified abstract; moderate].** 100% of included studies used visual feedback, 31.6% auditory, 57.9% tactile and 21.1% proprioceptive. Visual feedback alone was weak for accuracy and learning, auditory and tactile results were mixed, and proprioceptive feedback was best for motor imagery. — [Ishihara et al. 2020, Proc. HFES](https://journals.sagepub.com/doi/abs/10.1177/1071181320641283); [NSF PAR copy](https://par.nsf.gov/biblio/10190613-feedback-modalities-braincomputer-interfaces-systematic-review)
- **Meditation-neurofeedback scoping review (2025) [verified snippet]:** nearly all studies relied on visual feedback, with only a handful using auditory or combined modalities. This is a gap in the literature, not evidence that visual is better. — [Meditation and neurofeedback scoping review, Imaging Neuroscience](https://pmc.ncbi.nlm.nih.gov/articles/PMC13296645/)
- **Latency [verified; moderate, single well-controlled study].** In parietal alpha training, the change in alpha power was negatively correlated with feedback latency. The largest change came at the shortest latency and there was no change at the longest. Base system latency was ~244 ms. The authors argue feedback must arrive while the alpha spindle is still ongoing and that NFB systems should specify their latency. — [Belinskaia et al. 2020, J. Neural Eng. (bioRxiv)](https://www.biorxiv.org/content/10.1101/2020.07.27.222786.full.pdf); [news summary](https://www.news-medical.net/news/20201202/Reducing-the-delay-in-neurofeedback-can-increase-the-efficacy-of-training.aspx)
- **Continuous vs intermittent [verified via citation in Belinskaia; weak, simulation].** Simulated work (Oblak et al.) found continuous feedback better than intermittent when it is fast. When feedback is delayed and blurred (as with haemodynamic signals), intermittent feedback did better. — [Belinskaia et al. 2020](https://www.biorxiv.org/content/10.1101/2020.07.27.222786.full.pdf)
- **Eyes-closed and auditory alpha feedback [verified snippets; weak, small samples].** A 16-person randomised thesis study found auditory upper-alpha feedback as effective as visual. A 2021 eyes-closed music-based alpha pilot found normalised alpha higher with real than random feedback. An eNeuro 2019 eyes-closed tone study found NFB did not raise alpha beyond the pre-trained state within the session, though valid feedback helped some participants sustain alpha. Older BCI comparisons favoured visual. — [Bucho thesis, IST Lisbon](https://isr.tecnico.ulisboa.pt/wp-content/uploads/2023/10/extended_abstract_tbucho.pdf); [eNeuro 2019](https://eprints.iisc.ac.in/77505/1/eNeuro_6-4_2019.pdf); [2021 music-alpha pilot, PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC8553721); [audio-visual vs visual NFB, Appl. Psychophysiol. Biofeedback 2021](https://link.springer.com/10.1007/s10484-021-09507-1)
- **Mechanism review [verified key points].** Neurofeedback training produces neural changes tied to the trained circuit and to behaviour, lasting hours to months. — [Sitaram et al. 2017, Nat. Rev. Neurosci. 18:86–100, key points PDF](https://www.nature.com/articles/nrn.2016.164.pdf). The review's specific design recommendations (modality, timing, shaping) could not be read this session (paywalled or the PDF did not parse).

### Inferences
- For a live *view* (not a training protocol), engagement and comprehension matter more than
  training effect sizes. Still, the meta-analysis suggests a plain number or bar is the least
  engaging and least effective form. A gently animated, ambient representation (brightness,
  breathing shape, slow-moving horizon) is defensible, provided an explicit, labelled view is one
  click away (see section 8).
- EEG-derived visuals should update with low latency (target well under ~250–300 ms from sample to
  pixel for anything presented as "live"). Slower aggregate measures (alpha share over 1 s windows,
  aperiodic exponent) should be visually labelled as "last N seconds" so a lag is not mistaken for
  a real-time response.
- fNIRS should *not* be drawn as if it were instantaneous. Per-block or rolling summaries, with the
  4–6 s haemodynamic delay drawn explicitly, match the "intermittent is better when delayed" result.
- Eyes-closed exercises (Berger demo, breathing) need an audio channel. A simple tone or pitch or
  volume mapping of alpha share is supported by small studies. Its effect on learning is uncertain,
  so it should be framed as "listen to your signal", not "training".
- Avoid reward and gamification framing (points, streaks, "calm score"). Extrinsic reward showed no
  benefit, and it pushes toward evaluative language about the person.

### Gaps
- No study found comparing ambient or abstract displays against explicit graphs for *comprehension*
  or *interoceptive learning* in lay users (as opposed to regulation success).
- Sitaram et al. (2017) design recommendations were not readable this session.
- No study found on tactile feedback for forehead EEG specifically.
- No direct evidence on acceptable end-to-end latency for *observational* (non-training) views.

---

## 2. Layperson understanding of EEG/fNIRS visualisations, the "seductive allure" of brain images, and honest depiction of few sensors

### Takeaway
The famous claim that brain *images* make people over-trust findings (McCabe & Castel 2008) has
largely failed to replicate: pooled effects are near zero. The broader "neuroenchantment"
phenomenon is real and better supported, though: lay people credit crude fake brain scanners with
mind-reading powers. Its main channel is the *claim and the apparatus*, not the picture. For a
2-sensor forehead device, the honest risk is less "a pretty brain map persuades" and more "an
implied whole-brain map or a mind-reading label misinforms". Show the actual sensor locations and
never interpolate a topographic map.

### Cited Findings
- **Original claim (2008):** articles with fMRI images were rated as showing better scientific reasoning than matched articles without. — summarised in [Farah & Hook 2013, Perspectives on Psychological Science](https://www.psychologicalscience.org/journals/perspectives/1745691612469035/) [verified abstract]
- **Replication meta-analysis [verified via secondary summaries; strong for "image effect is tiny"]:** Michael et al. (2013) ran 10 experiments (~2,000 participants) and pooled them with the original. The estimated effect of a brain image was minuscule, with a plausible range including zero. — [Michael et al. 2013, Psychon. Bull. Rev., Tilburg record](https://research.tilburguniversity.edu/en/publications/on-the-non-persuasive-power-of-a-brain-image/); [ANU record](https://researchportalplus.anu.edu.au/en/publications/on-the-nonpersuasive-power-of-a-brain-image/); [BPS Research Digest](https://digest.bps.org.uk/2013/03/04/are-we-now-blase-about-brain-scans)
- **Critical review [verified abstract]:** Farah & Hook re-examined the two most-cited studies and found little empirical support that brain images are inordinately influential. — [Farah & Hook 2013 PDF](https://neuroethics.upenn.edu/wp-content/uploads/2015/06/FH-Seductive-Allure.pdf)
- **Mixed replications:** Schweitzer, Baker & Risko (2013) found a neuroimagery bias in only 1 of 5 experiments. The effect appears volatile and design-dependent. — [JCOM 2016 commentary](https://jcom.sissa.it/article/pubid/JCOM_1506_2016_A01) [verified snippet]
- **Verbal neuroscience explanations** (Weisberg et al. 2008, "The seductive allure of neuroscience explanations", J. Cogn. Neurosci., doi:10.1162/jocn.2008.20040): irrelevant neuroscience *text* made bad explanations more satisfying to non-experts. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1162/jocn.2008.20040). Note: replications of this verbal effect have been more robust than those of the image effect (also prior knowledge; not verified this session).
- **Neuroenchantment [verified abstract; moderate].** 58 undergraduates were shown a crude mock "brain scanner" (rotating 3D brain-slice video and scanner sounds) said to read their thoughts. Many accepted the claim. Later work by the same group found a realistic-looking sham scanner could shift sense of agency and moral attitudes. — [Ali, Lifshitz & Raz 2014, Front. Hum. Neurosci.](https://www.frontiersin.org/articles/10.3389/fnhum.2014.00357/text); [PMC copy](https://pmc.ncbi.nlm.nih.gov/articles/PMC4034606)
- **Placebo in neurofeedback [verified snippet; contested position].** The same group argues EEG-neurofeedback for ADHD shows comparable benefit with genuine vs sham feedback, implying psychosocial and expectation factors may dominate. This is debated. — [Raz group, PMC7970115](https://pmc.ncbi.nlm.nih.gov/articles/PMC7970115)
- **Vendor framing:** InteraXon (Muse) itself calls the idea that the device is a medical or mind-reading tool a misconception. It describes the defensible value as change over time against the individual's own baseline. — [Elite Traveler interview article](https://elitetraveler.com/lifestyle/technology/brain-wearable-technology) [verified snippet; journalistic source, low weight]
- **Sensor coverage:** Muse-class devices capture a limited set of sites and need further validation against research-grade systems. — [Consumer vs research-grade EEG comparison, PMC11679099](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11679099/); [Remote collection with brain wearables, PMC10283168](https://pmc.ncbi.nlm.nih.gov/articles/PMC10283168/) [verified snippets]

### Inferences
- Do **not** draw a topographic head map, heat map or 3D brain with 2 EEG sites. Interpolating
  between AF7 and AF8 (or extrapolating to the rest of the scalp) fabricates data. Instead show a
  small, schematic head or forehead outline with exactly two EEG dots and four fNIRS optode
  positions in their true places, each coloured by *signal quality*, not by "activity".
- Avoid photoreal brains, glowing cortex and "scanner" aesthetics. The evidence for the persuasive
  power of the image itself is weak, but neuroenchantment shows the overall *apparatus framing*
  inflates credibility. Since the goal is not to overclaim, the honest move is a plain,
  instrument-like look.
- Words matter at least as much as images (the Weisberg-style verbal effect). Labels like "focus",
  "calm" or "stress" imply mind-reading. Use signal names with plain glosses ("alpha share, AF7/AF8:
  more 8–12 Hz rhythm than your usual").
- Spectrograms and band-power bars are understandable to motivated lay people only with a worked
  example (see section 6). Band bars invite "more alpha = better" readings, so present them as
  *relative to personal baseline*, not as absolute goodness.

### Gaps
- No peer-reviewed lay-comprehension study was found comparing band bars vs spectrograms vs
  streamgraphs vs topomaps for consumer EEG. This is a genuine literature gap; any claims about
  which is "most understandable" would be design judgement.
- Exact percentages from Ali et al. (2014) were not extracted.

---

## 3. HCI research on biosignal displays for self-reflection (ambiguity, sharing, personal informatics, reflection)

### Takeaway
HCI treats ambiguity as a legitimate resource that invites personal interpretation and reflection
(Gaver et al. 2003). Biosignal displays are especially prone to interpretation. Studies of shared
heart-rate and skin-conductance displays show that people read emotions into ambiguous signals, and
that they can defer to the device over their own feelings ("data authority"). The design tension is
to leave meaning open (the person interprets) while keeping *data provenance and quality*
unambiguous (the system does not mislead).

### Cited Findings
- **Ambiguity as a resource (CHI 2003) [verified abstract; design argument].** Distinguishes ambiguity of *information* (in the artefact), of *context* (sociocultural discourses) and of *relationship* (between person and artefact). Argues ambiguity can encourage close personal engagement instead of being a defect. — [Gaver, Beaver & Benford 2003, CHI](https://doi.org/10.1145/642611.642653); [Goldsmiths repository](https://research.gold.ac.uk/id/eprint/272)
- A 2025 study tested ambiguity tactics with 60 designers and identified eight ambiguity tactics relevant to self-tracking wearables. — [TU Delft, "How to Design with Ambiguity"](https://repository.tudelft.nl/record/uuid:20da4317-825a-417a-8ad2-2b4909802e3e) [verified snippet; weak]
- **Mind Pool (CHI 2013 EA) [verified snippet; design case].** EEG shown through sound and a magnetically reactive liquid, deliberately ambiguous, which motivated participants to relate feedback to their own brain activity and sustained self-reflection. — [Mind Pool, academia.edu](https://www.academia.edu/12103942/Mind_Pool_Encouraging_Self_Reflection_Through_Ambiguous_Bio_Feedback)
- **Risks of ambiguous biosignal displays [verified snippet; design argument].** Breeze (wearable breathing biofeedback sharing) frames biosignal displays as "ambiguity-sustained ludic systems" with risks around visibility, uncertainty burden and social pressure. — [Breeze, arXiv 1802.04995](https://arxiv.org/pdf/1802.04995)
- **Social biofeedback systematic review [verified snippet].** Shared physiological displays prompted comparative judgements and reflection on one's own states relative to others. — [Shared UIs of physiological data, systematic review](https://www.researchgate.net/publication/360263846_Shared_User_Interfaces_of_Physiological_Data_Systematic_Review_of_Social_Biofeedback_Systems_and_Contexts_in_HCI)
- **Biofeedback for emotional awareness (PhD, Lancaster 2021) [verified snippet].** Increased ambiguity in one prototype prompted questions about the display's *authority* and encouraged emotional reflection. — [Umair 2021 thesis](https://eprints.lancs.ac.uk/id/eprint/161615/1/2021UmairPhD.pdf)
- **PhysioCHI [verified snippet].** Interpreting physiological signals in HCI is often ambiguous. In one study participants' heart-rate estimates were off by up to 30%, and adding audio increased interoceptive awareness. — [PhysioCHI best practices](https://www.researchgate.net/profile/Francesco-Chiossi/publication/376261167_PhysioCHI_Towards_Best_Practices_for_Integrating_Physiological_Signals_in_HCI/links/6570824207233b6f57f9076b/PhysioCHI-Towards-Best-Practices-for-Integrating-Physiological-Signals-in-HCI.pdf); [SIG PhysioCHI](https://www.researchgate.net/publication/389904846_SIG_PhysioCHI_Human-Centered_Physiological_Computing_in_Practice)
- **Stage-based model of personal informatics** (Li, Dey & Forlizzi, CHI 2010): preparation → collection → integration → reflection → action. Problems in earlier stages cascade to later ones, and reflection can be short-term (in the moment) or long-term (over history). — [prior knowledge, DOI not re-fetched](https://doi.org/10.1145/1753326.1753409)
- **Lived informatics** (Epstein et al., UbiComp 2015) extends Li et al. with lapsing and resuming tracking as normal behaviour. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1145/2750858.2804250)
- **Staying open to interpretation** (Sengers & Gaver, DIS 2006): systems can support multiple, user-driven interpretations instead of imposing one. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1145/1142405.1142422)
- **Biosignals as social cues** (Howell et al., DIS 2016; skin conductance): people interpreted ambiguous arousal signals through context and often as emotion. **Tensions of data-driven reflection** (Howell et al., CHI 2018, real-time emotional biosensing): participants sometimes let the display override their own sense of how they felt. — [prior knowledge, DOI not re-fetched: DIS 2016](https://doi.org/10.1145/2901790.2901850); [CHI 2018](https://doi.org/10.1145/3173574.3174005)
- **Heart-rate sharing** (Merrill & Cheshire, GROUP 2016 "Habits of the heart(rate)"): the same elevated heart rate was read as anxiety or as positive depending on social context. Biosignals do not carry meaning on their own. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1145/2957276.2957313)

### Inferences
- Use ambiguity **of relationship** (inviting the person to say what a change meant to them, as
  MuFuse's check-ins and marks do) but never ambiguity **of information** about what was measured,
  where, and how well. Quality, sensor site and units must be unambiguous.
- Guard against data authority. Ask the person first ("how do you feel?") *before* revealing the
  signal during check-ins, so the display does not overwrite self-report. This is consistent with
  Howell et al. and with the interoceptive-insight framing in section 4.
- Map the live view to Li et al.'s "collection" and in-the-moment "reflection" stages. Keep
  "integration" honest (show which seconds were excluded) because collection errors cascade into
  false reflection.
- Any sharing feature must expect others to read emotions into the signal (Merrill & Cheshire). Do
  not share without context, and default to private.

### Gaps
- Could not verify Li et al. (2010), Howell et al. (2016, 2018) or Merrill & Cheshire (2016) full
  texts this session. Their claims above are from background knowledge.
- No HCI paper was found specifically on *forehead two-channel EEG* plus fNIRS live views for
  reflection.
- Data physicalisation for EEG (beyond Mind Pool) was not covered by retrieved sources.

---

## 4. Interoception science: can biofeedback train interoceptive accuracy or awareness, and what are the risks (hypervigilance, health anxiety)?

### Takeaway
Interoception has distinct dimensions: accuracy (objective), sensibility (self-reported attention
or belief) and awareness or insight (metacognitive fit between the two). Cardiac biofeedback
improves heartbeat-detection accuracy fairly consistently in small studies. The risk is that
increasing *attention* to the body without increasing *accuracy* is the profile most associated
with health anxiety. Displays should therefore train calibration (comparing felt and measured),
not vigilance.

### Cited Findings
- **Three-dimension model (Garfinkel et al. 2015):** accuracy = objective performance (e.g.,
  heartbeat detection); sensibility = self-reported tendency to attend to internal states;
  awareness = metacognitive correspondence between accuracy and confidence. — summarised in PMC papers returned by search (exact paper-to-quote mapping not confirmed: [PMC6054486](https://pmc.ncbi.nlm.nih.gov/articles/PMC6054486), [PMC5062103](https://pmc.ncbi.nlm.nih.gov/articles/PMC5062103)); primary: Garfinkel et al. 2015, Biol. Psychol., [doi:10.1016/j.biopsycho.2014.11.004](https://doi.org/10.1016/j.biopsycho.2014.11.004) [framework widely cited; strong as a framework; primary not re-fetched]
- **Consensus roadmap (Khalsa et al. 2018, Biol. Psychiatry: CNNI 3(6):501–513):** interoception is multidimensional and spans conscious and unconscious processes. It renames metacognitive "awareness" to "interoceptive insight". — [Essex repository PDF](https://repository.essex.ac.uk/25530/2/1-s2.0-S2451902217302343-main.pdf) [verified snippet; consensus statement]
- **Training effects [verified snippets; weak to moderate, small samples]:** cardiac biofeedback increased interoceptive accuracy after a single session vs control. Interoceptive training improved heartbeat perception and reduced self-reported trait anxiety. Another study found improved accuracy with reductions in somatic symptoms and state anxiety. But results are mixed, some studies show no accuracy gain, and confidence (sensibility) was not changed by cardiac biofeedback in one study. — [Effects of interoceptive training on decision making, anxiety, somatic symptoms, PMC7079488](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7079488/); [Interoceptive training enhances emotional awareness, bioRxiv 2025](https://www.biorxiv.org/content/10.1101/2025.06.16.659873.full.pdf); [Hierarchical Bayesian model of interoceptive training, bioRxiv 2024](https://www.biorxiv.org/content/10.1101/2024.09.26.614928.full.pdf); [Frontiers in Network Physiology 2026](https://www.frontiersin.org/journals/network-physiology/articles/10.3389/fnetp.2026.1846014/full)
- **Risk profile [verified snippet; moderate, review-level]:** a profile of high interoceptive *attention* with low interoceptive *accuracy* is proposed as most predictive of health anxiety. — [On the relation between interoceptive attention and health anxiety, Cogent Psychology 2023](https://www.tandfonline.com/doi/full/10.1080/23311908.2023.2262855) (full text returned 403; claim taken from search extract); echoed by [Curr. Cardiol. Rep. 2026 review](https://link.springer.com/article/10.1007/s11886-026-02421-0)
- Somatic hypervigilance (intense focus on internal sensations) is linked to emotion-regulation difficulty and can disrupt coping. — [Interoceptive intervention protocol, NCT07697755](https://cdn.clinicaltrials.gov/large-docs/55/NCT07697755/Prot_000.pdf) [verified snippet; protocol, low weight]
- Interoceptive sensitivity is elevated in anxiety disorders (classic review). — [Domschke et al. 2010, Clin. Psychol. Rev.](https://www.sciencedirect.com/science/article/abs/pii/S0272735809001147) [verified title/abstract listing]
- A key limitation across interoceptive-training studies is high risk of bias and non-standard outcome measures. — [ResearchGate, "How Might Interoceptive Accuracy Training Work?"](https://www.researchgate.net/publication/390162646_How_Might_Interoceptive_Accuracy_Training_Work) [verified snippet]
- **Analogue risk from sleep trackers ("orthosomnia")** (Baron et al. 2017, J. Clin. Sleep Med.): patients' pursuit of perfect tracker sleep data worsened their sleep-related anxiety. — [prior knowledge, DOI not re-fetched](https://doi.org/10.5664/jcsm.6472)

### Inferences
- Design for **calibration, not monitoring**. The best-supported protocol shape is "guess, then
  reveal": the person estimates (heart rate, whether a blink or clench happened, felt calm), then
  sees the measurement. This targets accuracy and insight while bounding attention.
- Avoid always-on, attention-grabbing alerts about body state. Use quiet, glanceable presence (the
  desk strip's quiet horizon is consistent with this). Never use alarm colours for physiological
  values; reserve status colour for signal quality (matches project rule in `docs/BRAND.md`).
- Heart rate is the most interoceptively accessible signal on this device (PPG). It should anchor
  interoception exercises. EEG and fNIRS are not directly perceivable by the person, so for them
  "interoceptive accuracy" is not a meaningful target; frame them as *correlates* to explore.
- Offer an easy way to hide live body numbers, and session-length limits or "done" states. This
  follows orthosomnia and the hypervigilance profile.

### Gaps
- No trial found in people with clinical health anxiety using consumer biofeedback displays.
- No evidence found on EEG or fNIRS feedback specifically improving interoceptive accuracy (most
  interoceptive work is cardiac or respiratory).

---

## 5. Uncertainty visualisation and quality gating for physiological data

### Takeaway
Uncertainty visualisation research is fragmented and lacks a unifying theory. Its consistent
lessons are: make uncertainty hard to ignore (frequency framings, animated draws, explicit
intervals); do not hide it behind a single crisp number; and design an explicit "no data / not
enough signal" state. No study was found applying this specifically to consumer EEG or fNIRS,
so the principles must be transferred.

### Cited Findings
- **Review chapter (Padilla, Kay & Hullman, ~2020/2021) [verified PDF listing].** Surveys uncertainty-visualisation techniques and the cognitive theories behind them. Hypothetical outcome plots (HOPs) present random draws from a distribution across animation frames. — [Padilla, Kay & Hullman, "Uncertainty Visualization"](https://moodle2.units.it/pluginfile.php/466375/mod_resource/content/0/Uncertainty_Visualization_Padilla_Kay_Hullman_2020.pdf)
- Animating multiple possible outcomes "makes uncertainty visceral and much harder to ignore". — [Hullman & Christiansen, Scientific American 2019](https://doi.org/10.1038/scientificamerican0919-80); [EU data visualisation guide on HOPs](https://data.europa.eu/apps/data-visualisation-guide/hypothetical-outcome-plots) [verified snippets]
- The field lacks consensus on what counts as uncertainty visualisation and needs a unifying theory. — [Mason & Cook 2024 review, arXiv 2411.10482](https://arxiv.org/html/2411.10482) [verified snippet]
- **Quantile dotplots** (Kay et al., CHI 2016, "When (ish) is my bus?"): discrete frequency displays improved lay probabilistic decisions on a phone. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1145/2858036.2858558)
- **fNIRS-specific gating precedent [verified; strong as best-practice recommendation]:** the Kohl et al. systematic review recommends pausing feedback during detected movement, checking that global (systemic) signals did not drive feedback, and block-averaging noisy signals "to avoid confusing participants". — [Kohl et al. 2020, Front. Neurosci. 14:594](https://pmc.ncbi.nlm.nih.gov/articles/PMC7396619)

### Inferences
- **Quality first, then value.** Every live measure should be paired with its quality state from the
  same second (MuFuse's `quality/engine.py` already judges each 1 s). When quality fails, show an
  explicit, named gap ("no reading: movement", "no reading: poor contact AF8"), never a
  carried-forward or interpolated value. A flat or blank line that *looks* like data is the worst
  case.
- Show baseline comparisons as **bands, not points**: a shaded "your usual range" (e.g., the
  rolling baseline's interquartile range) with the current value as a mark. Only call something a
  change when it leaves the band for a sustained period (MuFuse's 15 s median z ≥ 2 rule fits).
- Prefer frequency or discrete framings in words ("in 8 of the last 10 seconds alpha share was
  above your usual range") over a single z-score number for lay users.
- fNIRS needs the strongest gating: show it only when glare, motion and short-channel checks pass,
  label it "experimental, relative units", and default to block summaries.

### Gaps
- No uncertainty-visualisation study was found on wearable or physiological live streams
  specifically. Transfer from general probabilistic-display research is an inference.
- No study found on how lay users read "insufficient signal" states (e.g., whether they interpret
  them as device failure or personal failure).

---

## 6. Artifacts as teaching moments and guided demonstrations (blinks, jaw clench, movement, Berger effect)

### Takeaway
Little formal HCI evidence exists on teaching with artifacts, but it follows directly from
established facts. Forehead EEG (AF7/AF8) is dominated by blink and eye-movement potentials and by
frontalis and temporalis muscle activity. Alpha attenuates on eye opening (Berger's 1929
observation, the most robust EEG effect). Deliberately evoking these is the most honest
demonstration that the signal is real *and* that most big forehead deflections are not "thoughts".

### Cited Findings
- Real-time fNIRS-neurofeedback participants may regulate the feedback via reference or systemic channels rather than the target region. Online movement control (pausing on detected movement) is recommended. — [Kohl et al. 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7396619) [verified]
- An eyes-closed tone-feedback alpha study found valid feedback helped some participants sustain alpha. Eyes-closed alpha is the canonical within-person contrast. — [eNeuro 2019](https://eprints.iisc.ac.in/77505/1/eNeuro_6-4_2019.pdf) [verified snippet]
- **EEG artifact review** (Urigüen & Garcia-Zapirain 2015, J. Neural Eng.): ocular (blink, saccade) and muscle (EMG) artifacts are the dominant contaminants, ocular artifacts are largest at frontal sites, and EMG overlaps beta and gamma bands. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1088/1741-2560/12/3/031001)
- **Muse-specific limits:** limited spatial coverage and the need for validation vs research-grade devices. — [PMC11679099](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11679099/) [verified snippet]

### Inferences
- Build a short **guided tour** (calibration-as-education):
  1. "Blink three times" → large spikes on AF7/AF8, labelled "eye blinks: this is your eyes, not
     your brain."
  2. "Look left, then right" → opposite-polarity slow shifts.
  3. "Clench your jaw" → broadband high-frequency burst, labelled "muscle: it shows up as 'beta'
     and 'gamma' if not caught."
  4. "Close your eyes for 20 s" → alpha share rises (with audio feedback because eyes are closed).
     Labelled as the Berger effect, a real brain rhythm.
  5. "Hold still, then nod" → motion trace and fNIRS glare and motion flags.
  6. PPG: "Count your heartbeats for 30 s, then see the measured count" (interoceptive calibration,
     section 4).
- Keep artifact detection *visible* in the live view: mark blink or clench seconds as named
  events instead of silently removing them. This builds the mental model "big wiggle ≠ brain
  event" and trust that exclusions are principled.
- Each demo produces a checkable prediction, which tests attachment and teaches without
  overclaiming. This fits the repo's purpose (attachment checks, own-head calibration).

### Gaps
- No peer-reviewed study was found evaluating artifact demonstrations as *lay education* for
  consumer EEG. This rests on design inference plus well-established electrophysiology.
- Berger (1929) primary source not fetched. The effect's robustness is textbook-level, not
  re-verified here.

---

## 7. fNIRS specifics for lay presentation (slow haemodynamics, relative units, scalp confound, short channels)

### Takeaway
fNIRS changes are slow (peak ~4–6 s after onset, regulation blocks of 20–30 s), measured in
relative units, and heavily contaminated by scalp and systemic physiology (heart, breathing, Mayer
waves, blood pressure, CO₂). Even research neurofeedback rarely corrects for this: 1 of 22 studies
used short channels. With 4 forehead detectors, an honest lay view is a slow, block-level,
explicitly experimental trace with the scalp component shown separately.

### Cited Findings
- **Systematic review of fNIRS neurofeedback (22 studies, 441 participants) [verified; strong for field description]:** the haemodynamic response is "delayed and peaks after 4–6 s". A reasonable regulation or baseline duration is 20–30 s. All studies used visual feedback, mostly "a simple type of immediate visual feedback in the form of a bar", others animations, virtual agents or colour-coded topographic maps. Two studies used only delayed feedback "to reduce distraction". Most used HbO only, and only 2 of 22 used both chromophores. **Only one study used short-distance channels.** 7 of 17 that reported online preprocessing used no explicit artifact control. Recommendations: short-distance channels + GLM (or global component removal), a preceding-baseline reference to avoid drift, block-averaged feedback for noisy signals, and multiple control conditions. — [Kohl et al. 2020, Front. Neurosci.](https://pmc.ncbi.nlm.nih.gov/articles/PMC7396619)
- **Short-channel regression [verified snippet]:** it subtracts the short-separation signal (mainly scalp) from the long-separation signal (brain + scalp). It works better with multiple scalp regressors and with Mayer-wave terms included. Scalp haemodynamics vary across locations, so one global short channel may not suffice. — [Systemic physiology and short-channel regression, PMC7523733](https://pmc.ncbi.nlm.nih.gov/articles/PMC7523733)
- **Systemic confounds [verified snippet]:** blood pressure and CO₂ changes can mimic or mask functional activation, so systemic factors should be recorded. — [Computational modelling study, PMC5139986](https://pmc.ncbi.nlm.nih.gov/articles/PMC5139986)
- Forehead-only short-channel placement performed no worse than broadly distributed short channels, and adding second principal components removed more non-neural signal. — [Neurophotonics 2021, UCL](https://discovery.ucl.ac.uk/10123297/1/015004_1.pdf) [verified snippet]
- Systemic physiology can inflate apparent resting-state connectivity. — [Front. Neurosci. 2022](https://www.frontiersin.org/journals/neuroscience/articles/10.3389/fnins.2022.803297/pdf) [verified snippet]
- A 2025 prefrontal fNIRS-NF proof of concept scored responses in a 15–30 s window "based on the typical temporal profile of the hemodynamic response". — [bioRxiv 2025.10.02.679948](https://www.biorxiv.org/content/10.1101/2025.10.02.679948.full.pdf) [verified snippet]
- **False positives and negatives in fNIRS** (Tachtsidis & Scholkmann 2016, Neurophotonics 3:031405): extracerebral and systemic changes can produce or cancel apparent activation. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1117/1.NPh.3.3.031405); cited as such by the retrieved papers above.

### Inferences
- **Show:** a slow trace (seconds-to-minutes timescale) per side, ΔHbO and ΔHbR together (opposite
  directions in a typical cortical response is itself an educational cue). Label it "relative
  change, experimental" every time (project rule). Draw the "scalp/systemic" (short-channel)
  signal as its own trace or as a shaded part, so the person sees how much of the change is skin
  blood flow.
- **Don't show:** absolute concentrations, a single "brain activity" or "oxygenation score", a
  colour map across the forehead, or instant reactions to events. Do not imply sub-second response.
- Couple fNIRS with PPG and breathing context. When HR or breathing changes, say that systemic
  physiology also moves the optical signal.
- For guided tasks, use block designs (20–30 s on/off) and report a block-averaged difference with
  its spread, not a live needle.
- Consumer fNIRS products often show a single bar or score (consistent with "mostly a bar" in the
  research literature). MuFuse should deliberately not copy that while validation (feature 004) is
  pending.

### Gaps
- No peer-reviewed study was found on how lay users understand fNIRS displays or relative units.
- Consumer fNIRS product presentation (e.g., headband apps) was not documented from primary
  sources this session.

---

## 8. Educational layering: progressive disclosure, explainers tied to the visual, evidence tiers

### Takeaway
No neurotech-specific study was found, but convergent evidence supports layering. The seductive-
allure and neuroenchantment work shows that framing and words drive over-trust. Personal-informatics
models show that people need both glanceable in-the-moment views and deeper reflection views.
Neurofeedback best-practice checklists push for transparent reporting of what the signal is and
what it is not. Layer: quiet ambient presence → labelled live signals with quality → explainers and
evidence tier per measure.

### Cited Findings
- Simple visual displays engage least, complex displays more. — [Galang et al. 2025](https://www.frontiersin.org/journals/human-neuroscience/articles/10.3389/fnhum.2025.1652607/full) [verified]
- Neuroscience framing (apparatus and verbal claims) can inflate belief beyond the evidence. — [Ali et al. 2014](https://www.frontiersin.org/articles/10.3389/fnhum.2014.00357/text) [verified]; [Weisberg et al. 2008](https://doi.org/10.1162/jocn.2008.20040) [prior knowledge]
- Personal informatics distinguishes short-term and long-term reflection stages. — [Li et al. 2010](https://doi.org/10.1145/1753326.1753409) [prior knowledge]
- **CRED-nf checklist** (Ros et al. 2020, Brain): a consensus reporting checklist for neurofeedback studies covering feedback specifications, controls and expectation measures. — [prior knowledge, DOI not re-fetched](https://doi.org/10.1093/brain/awaa009)
- fNIRS-NF experts recommend measuring non-specific factors (motivation, expectation) because placebo-like effects are substantial. — [Kohl et al. 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7396619) [verified]; [Raz group on sham equivalence](https://pmc.ncbi.nlm.nih.gov/articles/PMC7970115) [verified snippet, contested]

### Inferences
- **Layer 0 (ambient):** the quiet horizon or strip. Signal-quality state plus at most one or two
  slow, baseline-relative cues. No body-judging colours.
- **Layer 1 (live view):** the honest sensor schematic (2 EEG dots, 4 fNIRS optodes, PPG, IMU),
  each coloured by quality. Raw AF7/AF8 traces with named artifact events. Band shares vs personal
  band. HR. fNIRS block trace with the scalp component. Explicit "no reading" gaps.
- **Layer 2 (explain):** each visual element has an "i" explainer tied to *that* element: what is
  measured, from where, what can fake it (blinks, muscle, skin blood flow, movement), and the
  latency.
- **Evidence tier badge per measure:** for example *established* (HR from PPG; eyes-closed alpha
  rise; blink detection), *research-grade but individual* (alpha peak frequency, aperiodic
  exponent, RMSSD under stillness), *experimental* (forehead ΔHbO/ΔHbR; any interpreter output).
  These tiers are the researcher's synthesis, not a published standard.
- **Never-show list (synthesis of sections 2, 4, 5, 7):** interpolated topographic maps or 3D
  brains; mental-state labels ("focused", "stressed", "anxious"); single composite "brain scores";
  absolute haemoglobin values; ear-sensor (TP9/TP10) derived conclusions while issue #12 is open
  (project rule); carried-forward values during bad-quality seconds; streaks, points or "beat your
  best"; red or alarm styling of physiological values.

### Gaps
- No empirical study was found testing progressive disclosure or evidence-tier badges for
  neurotechnology or biosignal UIs. These recommendations are inferred from adjacent evidence.
- No study was found on whether evidence-tier labels reduce over-trust in consumer health apps
  (worth a targeted follow-up search, e.g., health-app "confidence labels" or "evidence ratings").
