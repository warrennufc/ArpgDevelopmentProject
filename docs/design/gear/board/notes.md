# Gear fit board: notes

**PROPOSED mock-up.** Rough Blender renders that test whether the [catalogue](../README.md) can be built on the hero's body and read from the game camera. They are not final models, textures or faces, and nothing here is in the game.

| Image | Shows |
| --- | --- |
| [gear_fit_board.jpg](gear_fit_board.jpg) | Six key pieces at the game camera's angle |
| [gear_fit_both_heroes.jpg](gear_fit_both_heroes.jpg) | The Ring Hauberk fitted to the male and the female hero |
| [gear_fit_true_size.jpg](gear_fit_true_size.jpg) | The six at true in-game size (60 pixels per metre), in colour and as black outlines, then enlarged 3 times |
| [gear_fit_closeups.jpg](gear_fit_closeups.jpg) | How the layers and hands sit |

## The figures

| # | Main piece | Worn with | What it tests |
| --- | --- | --- | --- |
| 1 | Ring Hauberk (Plate, band 3) | Ring Coif, Iron Sparth | Aketon, mail and iron in layers; the across-the-chest hold |
| 2 | Quilted Ember-Lit Mail (Plate and Cloth, band 4) | Ember-Lit Helm, Bearded Axe, Targe | The tabard and its stitched band, **shown lit** for the review (it is dark at rest) |
| 3 | Kern Jerkin (Leather, band 5) | Kern Hood, fringed mantle, Kern Bow | The narrow waist and long leg |
| 4 | Ogham-Stitched Robe (Cloth, band 4) | Ogham-Stitched Cowl, Ogham Staff | The unbroken column |
| 5 | Sturdy Brigandine (Plate and Leather, band 3) | Sturdy Kettle Hat, Iron Hand Axe | A hybrid that keeps Plate's outline |
| 6 | Quilted Waxed Coat (Leather and Cloth, band 4) | Hooded Mantle, Kern Skeans | A sleeved coat in a low, bent stance |

## References and what was matched

1. The gallowglass harness notes in [PR 140](https://github.com/warrennufc/ArpgDevelopmentProject/pull/140): aketon longer than the mail and quilted in vertical channels, mail to mid-thigh, open-faced iron skull with a mail cape, crescent axe at the top of a long haft.
2. M's decisions: dark, gritty, broken-in gear (2026-12-19); the sparth across the chest with the head above the hero's right (2026-12-21); handle in the palm with the fingers wrapped and the thumb over them (2026-12-21); realistic body proportions.
3. The [rig standard](../../../art/character-rig-standard.md) and the layer gaps in the [gear overview](https://claude.ai/artifact/YHMM1K9RRP44DxmGof4YbU).

## How well it fits

Each garment is cut from the hero's own skin, posed with his skin weights, then draped and pushed clear of the layer below. Below are the median gap to the layer beneath, and the share of covered skin points that end up outside the garment, taken from the posed figure **before** cloth thickness is added.

| Figure | Median gap to the layer below, mm | Skin points outside | Visible | Wrist bend, right / left |
| --- | --- | --- | --- | --- |
| 1 Ring Hauberk | aketon 10, mail 13, coif 8 | aketon 1.8%, mail 2.1%, coif 0.3% | 63 of 11,522 | 4° / 32° |
| 2 Ember-Lit Mail | aketon 11, mail 12, tabard 10, coif 8 | aketon 0.9%, mail 2.1%, tabard 1.4%, coif 0.1% | 66 of 11,522 | 12° / - |
| 3 Kern Jerkin | shirt 13, jerkin 9, mantle 15, hood 28 | shirt 1.9%, jerkin 3.5%, mantle 0.0%, hood 1.7% | 55 of 7,251 | - / 33° |
| 4 Ogham-Stitched Robe | robe body 16, robe skirt 35, cowl 31 | robe body 1.9%, robe skirt 0.0%, cowl 1.5% | 153 of 7,909 | 45° / - |
| 5 Sturdy Brigandine | aketon 11, coat 14, padded coif 8 | aketon 1.1%, coat 2.6%, padded coif 0.0% | 38 of 11,451 | 39° / - |
| 6 Waxed Coat | coat 19, cape 11, hood 28 | coat 2.4%, cape 0.9%, hood 2.5% | 75 of 10,563 | 12° / 23° |
| Ring Hauberk, female | aketon 10, mail 13, coif 9 | aketon 9.7%, mail 5.1%, coif 0.5% | 61 of 11,640 | 3° / 53° |

Most of the points outside are in the armpits and at the bent elbows, where the arm presses into the trunk. "Visible" counts covered skin points the game camera can still see: almost all of them are at the throat, inside the edge of a hood or coif.

## Flaws found and fixed

**Pass 1:** mail read as flat grey; metal was too clean; skirts ballooned; hands were open round the hafts; shoulder iron floated. Rebuilt with modelled mail relief, dulled and pitted iron, cinched belts with split skirts, closed fists and lames seated on the mail.

**Pass 2, after viewing the six together:** the two bare heads had a hard, cap-like hairline, so figure 2 gained the Ember-Lit Helm and figure 6 its Hooded Mantle, which are those lines' own head pieces. The ember sat at four different heights; it is now at one, 1.335 m, which clears every hood and cape. That finding went into [armour.md](../armour.md) section 9.

**Adversarial review of the pages** then changed the catalogue; the boards were labelled to match.

## Known flaws that remain (PLACEHOLDER, tracked in issue #160)

- These are dense mock-up meshes (1 to 3 million triangles), far over the game budget. They prove shape and fit, not a finished asset.
- One standing pose each. Shoulder raises, knee bends and the mocap clips are **not** tested here.
- The female figure is rougher: more of the padded coat is pinched at the left armpit, and her left hand falls 47 mm short of its place on the haft. The same hold does not simply carry over to a shorter hero, which is an open point for Animation.
- Wrist bend is higher than M's straight-wrist rule allows on the sparth's left hand, the staff, the bow and the lowered hand axe. The holds here are stand-ins; the hold rules thread owns the real ones.
- The mail's trim and the iron's grime are not visible at game size, as README rule 1 predicts.
- Shoulder iron in figure 2 stands away from the mail at its upper edge.
- The mantle's wool in figure 3 is spiky rather than shaggy, and the Hooded Mantle's hood bunches at the throat.
- The brigandine lacks the one shoulder lame a side that armour.md now asks for (added after the review), and its top strap runs under the ember.
- The mail capes in figures 1 and 2 cut through the shoulder iron at one edge.
- The sparth has the current half-moon blade, not the necked shape [weapons.md](../weapons.md) asks for.
- The staff's ring is the specified size (18.5 cm measured, 18.4 cm asked; an earlier version of this page wrongly called it too small). In this hold it sits in front of the hood and shoulder, so its hole is lost in the outline: conflict 8 in weapons.md. Its bar is up to 2.9 cm thick in places, against a limit of 2.5 cm, and its ogham notches run to about 160 cm, into the part of the haft that must now stay plain.

## How to rebuild

Needs `pip install bpy==5.3.1 pillow numpy scikit-image`, the Art branch `claude/project-thread-stsoer` (PR 61) for `docs/art/blender`, and MakeHuman's CC0 data from [mpfb2](https://github.com/makehumancommunity/mpfb2) (`src/mpfb/data`).

```
ART=<Art branch>/docs/art/blender
python3 $ART/build_body_mh.py /tmp/raw <mpfb2>/src/mpfb/data     # the hero's body
python3 $ART/build_gear.py /tmp/raw castaway                     # writes castaway_kit.blend
mkdir -p /tmp/work && cp /tmp/raw/castaway_kit.blend /tmp/work/base_body.blend
python3 build_figures.py $ART /tmp/work ring_hauberk             # 2 to 7 minutes a figure on 4 cores
python3 render_figure.py /tmp/work/fig_ring_hauberk.blend /tmp/out/ring_hauberk --samples 40
python3 render_figure.py /tmp/work/fig_ring_hauberk.blend /tmp/out/ring_hauberk --samples 32 --size 800x760 --close chest:0,-0.12,1.42,0.72 --close hands:-0.05,-0.25,1.22,0.62
python3 compose_board.py /tmp/out .
```

The other close-ups use `chest:0,-0.12,1.36,0.74`. For the female hero, take `docs/art/blender` from the hero variants branch `claude/project-thread-f7kt00` (PR 145) and set `EMBER_HERO=heroes/f1_castaway.json` for the first two commands; save her render as `ring_hauberk_female`.
