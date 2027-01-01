# Hero light

What lets the player find himself at a glance on any ground (issue #214).

The hero carries a soft light that falls **on him only**. The ground, the mobs and the zone's own lighting do not change. It has two parts, both in `assets/shaders/hero_light.gdshaderinc`:

- **Key:** a neutral light from the upper left of the picture, with a shadow side so the body keeps its form. Pale cloth and skin stop short of white.
- **Edge:** the cold rim of the [art direction](art-direction.md), strongest on the upper outline.

### He keeps his own colours

M chose a soldier with dark, greying hair and natural skin, and that has to survive the light. At first it drew one pale line round everything and lifted dark hair as far as skin, so in warm towns he looked like a white statue. Now:

- the edge is weaker and takes 80% of the colour of what it falls on (`hero_edge_tint`),
- the key gives colour back (`hero_color`), most of all to skin, which is painted greyer than it should look when lit,
- dark surfaces take less of the key (`hero_depth`): shorts stay darker than the shirt,
- hair takes less than a quarter of the skin's key (`hero_key` in `PainterlyLook.HAIR_PARAMS`). From the game camera the crown faces this light square on,
- the scalp takes as little as the hair (`scalp_share`). It is part of the rags' surface and shows between the locks from the game camera, so with the full light his hair looked white there and dark close up. The shader knows it by its bone: the scalp hangs on the head, the collar does not. A distance from the head is not enough, because the collar comes as close as the scalp in dodges, hits and falls. A new outfit with its own scalp needs its material name in `SCALP_PREFIX`.

**Limit:** at the game camera, with the light on, his hair is darker than his skin. Judge new hair, skin or armour lit as well as unlit.

## In the painted picture he is always lit

Since 1 January 2027 the game paints its picture over once more ([painted-picture.md](painted-picture.md)). The ground is then dark nearly everywhere, and the hero is meant to be the brightest figure on it, so `PaintedPicture` sets `always_lit`: he is never left as the dark figure, and the light only chooses how strong it is. It also tells the light how much of itself survives the repainting (`seen_through`). With the painted picture off (F2), everything below holds as written.

## When it shines

One brightness cannot work everywhere. On pale grass, sand or shell he already stands out as a dark figure, and lighting him would hide him again. On dark and middling ground he has to be the lighter shape. Both occur inside most zones, and how light he is himself differs from zone to zone, so neither a setting per zone nor the ground's lightness alone was enough (both were tried and measured).

So `HeroLight` (`scripts/art/hero_light.gd`) compares the two in the picture, four times a second: a ring just outside his outline, and points along his bones. It works out how light he would be with the light and without it, and picks **the side that leaves him further from the ground**. Lightness is CIE L* (0 to 100, even steps for the eye).

| The ground, for a hero of 24 to 38 unlit | Light |
| --- | --- |
| lighter than him by about 5 or more (9 when he is lit already) | out: he is a dark figure |
| anything darker | as much as puts him 20 above the ground, and in the rags his darkest quarter 10 above it, from 0.4 to 3.4 |

- "The ground" is the middle reading of the ring, "him" the mean of 90 points, both averaged over the last four looks. One odd look or one dark patch does not switch it. Pale and dark stretches of a second or more each still can.
- **The points follow the skeleton, and wait for their own frame.** Two fixed lines down the middle of the picture were tried first. In a run 4 in 10 of their points missed him and read the ground, so on sand he looked as light as the sand and was lit for no reason. A death or a stagger is laid over the skeleton where the points can't see it, so the light keeps its strength until he is up (`held`). In the middle of a Blink there is nothing to read.
- **While it is on, his unlit self is worked out, not remembered:** the mean *luminance* of the points, less 0.022 for each unit of strength (`lift_per_strength`; 0.0155 while he wears body armour). Light adds up in luminance, not in lightness, so one number does for all strengths, and a wrong answer is gone a second later. Following his changes from the moment it came on drifted, and could leave him lit for good.
- **That number is low on purpose.** A unit really adds 0.021 to 0.045 in the rags and 0.016 to 0.024 in the Riveted Hauberk and Coif, depending on the zone (Drowned Strand, Barrowdeep and Queen's Rath, 30 December). Set too high, the light talks itself out: he is lit, judged darker than he is, put out, and lit again. Set low, he keeps the side he is on longer and stays unlit on ground he hardly shows on, so the rags don't take the mail's number.
- **His darkest quarter has to clear the ground as well** (`dark_parts_above`, issue #440). From behind, the pale shirt takes up to three times as much of the light as he does from the front, so he was 20 above the ground *on average* at a strength of about 0.5, with shorts, legs and hair still as dark as the street. This part goes by steps from the strength he has, not by a guess at him unlit, so it does not matter which side of him is seen. Body armour has no pale part and does without it: there it would only make the cap whiter.
- **Known limit, from behind:** lit by that much more than the 0.022, he looks paler to the sum than he would be unlit. Coming off dark ground he can then stay lit on middling-pale ground (about 42 to 48) where he would stand out better dark. Paler than that, the light goes out. It did the same up to about 46 before.
- The other side has to be better by 4 before it switches. And if he is plainly lit (8 above the ground as drawn), he stays lit: in the dark his unlit self is too rough an estimate to act on.
- It gains and loses at most 4 a second, so he passes quickly through the strengths that make him as light as the ground. After a respawn or a teleport the first answer is taken at once.

Seven runs of 8 seconds along the way (29 December): how far he is from the ground right round him, in lightness, measured on his whole outline four times a second. In brackets, the share of the time he is within 5 of it, which is hard to see.

| Run | Before #214's second pass | After it, 29 December |
| --- | --- | --- |
| Drowned Strand, 60 m | 10.5 (39%) | 22.7 (0%) |
| Barrowdeep, 250 m | 19.9 (0%) | 19.9 (0%) |
| Slieve Morne, 150 m | 5.7 (52%) | 19.4 (0%) |
| Doirewood, 200 m | 21.7 (0%) | 14.6 (0%) |
| Kilfarrow, 40 m | 13.3 (3%) | 12.8 (6%) |
| Hospice, 60 m | 4.2 (74%) | 7.3 (48%) |
| Rathsolas, 250 m | 7.7 (33%) | 10.2 (10%) |

In the Riveted Hauberk and Coif, runs of 4 seconds (31 December):

| Run | Step | Within 5 |
| --- | --- | --- |
| Drowned Strand, 60 m | 27.1 | 0% |
| Barrowdeep, 250 m | 30.1 | 0% |
| Doirewood, 200 m | 14.2 | 0% |
| Kilfarrow, 40 m | 12.2 | 13%, all in the first second, over a pale patch |
| Rathsolas, 250 m | 17.4 | 0% |

In the rags with his back to the camera, runs of 3 to 6 seconds (1 January), before and after his darkest quarter counted:

| Run | Before | Now | Mean strength |
| --- | --- | --- | --- |
| Kilfarrow (the rebuilt one of #442), 20 to 55 m: the run in #440 | 8.8 (7%) | 17.1 (0%) | 0.6, now 2.4 |
| Kilfarrow, street | 11.4 (0%) | 17.4 (0%) | 0.7, now 1.8 |
| Kilfarrow, turning about at the way in | 6.8 (54%) | 9.6 (15%) | 1.5, now 3.1 |
| The shieldmaiden, Kilfarrow street | 13.7 (0%) | 19.6 (0%) | 0.7, now 2.0 |
| Doirewood, 200 m | 13.4 (0%) | 14.4 (0%) | 1.2, now 1.4 |

The Hospice stays hard: its ground is close to him lit and unlit for long stretches, so no choice of side gets him clear. That needs the zone's own light.

- `PicturePatch` copies one small square of the last frame and gets it back a frame or two later, so the game never waits for the graphics card.
- With no picture to read (Compatibility renderer, no window, an HDR 2D picture) it stays at 1.0.

## Rules for others

- **Zones:** nothing to set. Avoid busy patterns at his size; the light cannot fix those.
- **Gear:** put new pieces through `PainterlyLook.apply()` and call `HeroLight.setup()` again after his meshes change, or the piece stays unlit. `HeroModel` takes `LIFT_IN_MAIL` for any body armour. Pieces much paler or darker than the Riveted Hauberk need it measured again, or the light may go on and off.
- **Mobs:** leave it off. The hero is the only one who carries it.
