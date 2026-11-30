# 022 Brain map — design note

**Goal.** The owner, 2026-11-30: "brain map on". Show activity on the head, within constitution
1.3.0 principle II: each measure at its sensor's place, against the person's own usual, as sensor
points only.

**Gate.** CI green. The map draws only at the four sensor points, says so, and uses rhythm
colours, never status colours (tested). It renders at 1280 x 830 and 1024 x 768.

## Decisions

1. **Where:** Live, "Where it comes from", which gets a switch: **Contact** (the default, each
   sensor's contact) or **Map**.
2. **What the map draws:** for the chosen rhythm (Theta, Alpha or Beta, Alpha by default), each
   sensor's share over the last 10 seconds.
   - A glow in the rhythm's own colour at the sensor's place, sized by the share. Nothing is
     drawn between sensors.
   - Beside it, the share and its word against the usual. The forehead sensors use the forehead
     usual; an ear uses the ears' usual (018).
   - An ear without clean seconds shows a dashed ring and "not clean right now".
3. **Caption:** "Map of 4 sensor points, against your usual · not a brain image".

4. **Colour by a scale, not size** (2026-11-30, the owner: "colour it like this… make sure it is
   understandable"):
   - each sensor's area gets a patch on one scale: blue lower than your usual, grey your usual,
     pink higher, clipped to the scalp and fading out;
   - a legend sits under the head, and each label is in words ("alpha 26%", "higher than usual");
   - the caption says the middle is not measured.

5. **Filled inside the head** (2026-11-30, the owner: "more inside the brain, not radiating
   outward"; constitution 1.4.0).
   - The scalp is filled on the same scale, estimated between the sensors by inverse-distance
     weighting and softened.
   - A sensor without a clean reading or a usual pulls its area to grey.
   - The caption says the colour between sensors is estimated, and each sensor's own reading
     stays written beside it.
   - The rainbow of qEEG maps is still not used, since it holds the status colours.

## Constitution Check

II: describes the signal against the person's own usual and says what the picture is. IX: the
ears count only in clean seconds. Status colours are not used.

## Done

- [x] the map on Live (`monitor_live.dart` `activityOf`, `monitor_renders.dart` map mode), tests,
  screenshots `live-overview-map`
