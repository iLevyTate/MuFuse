# 018 All sensors: the ears and blood oxygen join the measures — design note

**Goal.** Use every sensor the headband has, as far as each can be trusted:
- the forehead (as before);
- the two ear sensors;
- the light (pulse and blood oxygen);
- motion (as before).

The owner asked on 2026-11-30: "this should use all the sensors, ears and forehead", and
"incorporate all data including fNIRS".

**Gate.**
- CI green.
- A recording replayed gives exactly the live frames, now with the new series.
- The forehead measures do not change when the ears come and go.
- The screens render at 1280 x 830 and 1024 x 768.

## Decisions

1. **An ear sensor counts in exactly the seconds it reads clean.**
   - "Clean" is the 002 quality answer: contact `good`, which includes the mains-hum check that
     kept TP9 out on the owner's unit (issue #12), and no eye, tension or movement mark.
   - A second without clean contact gives no ear number.
   - Issue #12 stays open: the contact is still fragile, and P0 and H8 are not loosened.
2. **The ears are measures of their own, never mixed into the forehead's.** Ear alpha is much
   larger than forehead alpha. Mixing it in would make the forehead numbers jump whenever ear
   contact changed, and would break every usual range.
   - The new series: `ears_theta_share`, `ears_alpha_share`, `ears_beta_share`, `ears_exponent`,
     and per sensor `tp9_*` and `tp10_*`.
   - The three ear shares get a half-hour baseline, so observations and change prompts can use
     them. They also get a usual range across sessions.
3. **Blood oxygen is a series of the frames.**
   - `hbo_far` and `hbo_near` come from `fnirs/live.py`, which now runs inside the feature engine,
     so replay gives the same numbers as live.
   - Look back, the chat and the interpreters (shadow mode, judged on your own random check-ins)
     can use them.
   - They have no half-hour baseline, so no change prompt comes from blood oxygen: on public data
     the method rose at a task's start no more often than chance (016). This changes when 004's
     validation passes on the owner's head.
   - They stay Experimental and relative everywhere.
4. **Versions.** `FEATURES_VERSION` 3, with new golden frames. Rules are unchanged (v2).
5. **The window** (app, part b):
   - **Head drawing:** an ear sensor is drawn solid and says "reading" when it counts that second,
     and dashed when it doesn't.
   - **Live:** shows the ears' rhythms beside the forehead's.
   - **Try it's eyes closed vs open:** shows the ears too when they read clean.
   - **Learn:** the ear note changes tier from "Not shown" to "Well established", with the contact
     caveat.

## Constitution Check

I: nothing leaves the machine. II: the ears and blood oxygen describe the signal; no state words.
IV: features v3 with new golden files. V: new series reach interpreters only through shadow mode.
IX: blood oxygen stays Experimental, and prompts only after its validation.

## Done

- [x] a engine: the ears and blood oxygen in the frames, `monitor_second` counts clean ears and
  sends `ears`, usual ranges, the chat summary, notes, features v3
- [x] b window: head drawing, Live, Try it and Look back with the ears
