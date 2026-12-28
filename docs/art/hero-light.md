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

## When it shines

One brightness cannot work everywhere. On pale grass, sand or shell he already stands out as a dark figure, and lighting him would hide him again. On dark and middling ground he has to be the lighter shape. Both occur inside most zones, and how light he is himself differs from zone to zone, so neither a setting per zone nor the ground's lightness alone was enough (both were tried and measured).

So `HeroLight` (`scripts/art/hero_light.gd`) compares the two in the picture, twice a second: a ring just outside his outline, and two lines down his body. Lightness is CIE L* (0 to 100, even steps for the eye).

| The ground, against him unlit | Light |
| --- | --- |
| lighter by 5 or more | out |
| about equal | (difference + 13.5) / 5, at most 3.4 |
| much darker | the same sum, at least 0.4 |

- "Him" is the middle reading of the body, "the ground" the middle reading of the ring.
- Both that and the 5 come from 134 views in six zones, each measured with the light off and on. By Design's limit (#214) he is found in 104 of them without the light and in 128 with it. In the worst view 63% of his outline stands clear. The first version judged him by his darker parts and asked for 9: that finds him in 124 views, but it left him nearly invisible at one dark spot (40%), and came on over pale boards and paving, where it made him as light as the ground.
- Once lit, it goes out only when the ground is 9 lighter, and only when two looks in a row agree. That stops flicker on patchy ground. It comes on at the first look: running off pale boards onto dark paving he must not stay hidden.
- It gains at most 4 a second and loses at most 2. After a respawn or a teleport it is set at once.
- While it is on, the unlit body cannot be read, so it is followed from how the lit body changes. The lit reading also bounds it: the light lifts the body by 1.5 to 7 for each unit of strength. Without those bounds he could run out of a dark stretch and stay lit on pale ground.
- `PicturePatch` copies one small square of the last frame and gets it back a frame or two later, so the game never waits for the graphics card.
- With no picture to read (Compatibility renderer, no window, an HDR 2D picture) it stays at 1.0.

## Rules for others

- **Zones:** nothing to set. Avoid busy patterns at his size; the light cannot fix those.
- **Gear:** put new pieces through `PainterlyLook.apply()` and call `HeroLight.setup()` again after his meshes change, or the piece stays unlit.
- **Mobs:** leave it off. The hero is the only one who carries it.
