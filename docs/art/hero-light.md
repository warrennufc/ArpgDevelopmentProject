# Hero light

What lets the player find himself at a glance on any ground (issue #214).

The hero carries a soft light that falls **on him only**. The ground, the mobs and the zone's own lighting do not change. It has two parts, both in `assets/shaders/hero_light.gdshaderinc`:

- **Key:** a neutral light from the upper left of the picture, with a shadow side so the body keeps its form. Pale cloth and skin stop short of white.
- **Edge:** the cold rim of the [art direction](art-direction.md), strongest on the upper outline.

## When it shines

One brightness cannot work everywhere. On pale grass, sand or shell he already stands out as a dark figure, and lighting him would hide him again. On dark and middling ground he has to be the lighter shape. Both occur inside most zones, and how light he is himself differs from zone to zone, so neither a setting per zone nor the ground's lightness alone was enough (both were tried and measured).

So `HeroLight` (`scripts/art/hero_light.gd`) compares the two in the picture, twice a second: a ring just outside his outline, and two lines down his body. Lightness is CIE L* (0 to 100, even steps for the eye).

| The ground, against him unlit | Light |
| --- | --- |
| lighter by 9 or more | out |
| about equal | (difference + 10.5) / 5, at most 3.4 |
| much darker | the same sum, at least 0.4 |

- "Him" is the darker part of the body (the reading 30% up from the darkest), because his outline is mostly hair, shorts and boots. With the pale shirt in the balance the choice was wrong more often.
- Once lit, it goes out only when the ground is 13 lighter, and only when two looks in a row agree. That stops flicker on patchy ground.
- It changes by at most 2 a second. After a respawn or a teleport it is set at once.
- While it is on, the unlit body cannot be read, so it is followed from how the lit body changes.
- `PicturePatch` copies one small square of the last frame and gets it back a frame or two later, so the game never waits for the graphics card.
- With no picture to read (Compatibility renderer, no window, an HDR 2D picture) it stays at 1.0.

## Rules for others

- **Zones:** nothing to set. Avoid busy patterns at his size; the light cannot fix those.
- **Gear:** put new pieces through `PainterlyLook.apply()` and call `HeroLight.setup()` again after his meshes change, or the piece stays unlit.
- **Mobs:** leave it off. The hero is the only one who carries it.
