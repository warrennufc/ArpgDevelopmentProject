# The painted picture

The last step of every picture of the game: each zone is painted over once more in its own colours, dimmed round the edges and lit round the hero. M asked on 1 January 2027 for the art to go in the direction of Diablo 3; this page says what was learned there and what was built from it. Status: for M's review.

## What was studied

Talks and articles by the people who made that game, and 26 stills measured for light and colour. They were looked at and measured only. Nothing was copied, traced or extracted, and the stills are not in this repository.

- [Blizzard art philosophy in Diablo III (80.lv)](https://80.lv/articles/blizzard-art-philosophy-in-diablo-iii/)
- [GDC 2012: the art of Diablo III (Gameranx)](https://gameranx.com/features/id/5666/article/gdc-2012-the-art-of-diablo-iii/)
- [Art director shows off the design process (Game Developer)](https://gamedeveloper.com/design/gdc-2012-diablo-iii-s-art-director-shows-off-design-process)
- [Visual effects experiments (JangaFX)](https://jangafx.com/insights/diablo-3-vfx-experiments)

The rules taken from them:

1. The background is a canvas: dim, simplified, painted. The fight happens on top of it.
2. One colour rules an area, so a place is known at a glance. Strong other colours are kept for things that matter.
3. Characters have more contrast and more light than the ground.
4. Effects are larger than life and show what they hit.

## Measured

Middle value of the stills, each measured the same way (brightness and colour strength from 0 to 1).

| | Studied | Ours before (14 zones) | Ours now (14 zones) |
| --- | --- | --- | --- |
| Middle brightness | 0.18 | 0.34 | 0.21 |
| Brightest 5% | 0.39 | 0.56 | 0.45 |
| Colour strength | 0.56 | 0.24 | 0.51 |
| Share of one hue | 0.86 | 0.72 | 0.90 |
| Middle of the picture against its edge | 1.9 | 1.1 | 2.5 |

## How it works

`PaintedPicture` (`scripts/art/painted_picture.gd`) rides on the camera and draws one full-screen pass, `assets/shaders/painted_picture.gdshader`, above the 3D picture and under the HUD:

- **Brush:** fine texture away from the hero runs together into dabs. Within about a tenth of the picture's height round him nothing is touched, so he stays the most detailed thing on screen.
- **One colour:** greys and weak colours take the zone's three paints (dark, middle, light). Strong and warm colours such as fire, blood, warning circles and magic keep their hue and get stronger.
- **Fire-lit ground gives way** (`fire_ground`): ground that a fire paints orange takes the zone's paint and sinks, while flames and red stay. On the brightest street of Rathsolas the red attack circles are the hardest to see in the game (#396). Strongest colour difference between line and ground, measured left and right on a still of the lower High Street: heavy circle 50 and 38, normal circle 22 and 51 (51 to 55 for all four without the pass, whose ground is paler). Still to gain: the thin normal circle on its left side.
- **Fire keeps its light:** the yellow heart of a flame counts as flame, and what glows is never dimmed. A yellow that is dimmed turns olive green.
- **A stage:** the light gathers round the hero and sinks to the dark paint at the edges. Shade close to him keeps about two thirds of its light, so the ground under a fight is dim but never black.

[HeroLight](hero-light.md) keeps the hero lit all the time while it is on. F2 in the test menu takes the painted picture off and on, to compare.

## The look of a zone

`data/art/zone_pictures.json`, one line for each `zone_id`. A zone without a line gets the sandbox's look, and a test fails until it has its own.

| Key | What it does |
| --- | --- |
| `dark`, `mid`, `light` | the three paints, as hex colours |
| `exposure` | how light the zone comes out; aim for a middle brightness of 0.2 to 0.25 |
| `paint` | how much of a grey's colour is the paint |
| `own_hue` | how much of its own tint a surface keeps, so grass, stone and wood stay apart |
| `warm_ground` | how warm the plain ground is, so sand or dry grass is not taken for firelight |

Act 1 is blue to sea green, Act 2 autumn gold, snow blue and ember brown, Act 3 deep green and violet, Act 4 ash red, violet and lantern gold.

## Limits

- Judged on stills from one spot in each zone, on a software renderer. The cost on a real graphics card has not been measured.
- Each look is one setting for a whole zone. Indoor stretches of an open zone may want their own.
