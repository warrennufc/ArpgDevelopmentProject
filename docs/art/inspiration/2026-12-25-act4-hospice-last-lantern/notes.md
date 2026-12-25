# The Hospice of the Last Lantern (Act 4's town)

PLACEHOLDER look: below the photoreal bar for its people (issue #171). Good enough to build the level from.

For: the Act 4 level run of 2026-12-25. The Hospice had no reference view and its level was next to be built ([level plan](../../../world/levels/act4/hospice_last_lantern/plan.md)). Positions follow that plan. Standalone concept art, not a game view.

One self-contained script, `01_the_last_lantern.py` (no `exec`, no `pickle`, no cache). Cycles, 1600x900, 24 samples, denoised, then `ash_post.py in.png out.jpg 0.6 1.1`. About 2.5 minutes on 4 CPU cores. `CAM=gate` looks back at the broken gate (tested at half size only).

## References first

Sources are in the [Act 4 reference file](../reference/act4-rathsolas.md), section "The Hospice of the Last Lantern".

- **Lanterns of the dead** (stone light towers at hospitals and graveyards). Matched: a slim clustered shaft on worn steps, four small pointed openings, a stone cap and cross.
- **The hospital priory of St John, Newtown Trim.** Matched: the long two-storey hall beside a church whose gable holds a three-light window, inside one precinct.
- **Story.** "A camp of pilgrims inside the broken gate", the one light in Rathsolas that never went out.
- **Palette.** Orange only for flame. Cloaks in undyed wool, russet, madder, woad and grey. Star-glass cold and far off.

## 01 The Last Lantern

Dusk in the court. The stone lantern stands on candle-covered steps, with staves leaned where pilgrims left them and a line of prayer rags to a lantern post. Hooded pilgrims kneel or stand round it. Behind: the chapel gable, its great window lit, and the infirmary with a mended slate roof, tents pitched under its pentice. Left, the dark rath wall.

## What the level takes from it

- One tall warm light that everything else sits lower and dimmer than.
- Lit windows on the north side, dark city beyond the walls.
- The clutter of people who have walked a long way: tents, bundles, staves, rags, candles, straw.

## Look-and-fix passes (`before_after.jpg`)

1. Flaws: sacks read as boulders; two posts crossed the frame; tents hidden; setts in straight brick rows; too dark. Fixed: small tied sacks and rolled blankets, posts and tents moved, uneven setts, exposure raised.
2. Flaws: setts stretched into long waves; the hearth fire was a solid pink box. Fixed: less wander in the setts; the flame's volume was built at the wrong scale for its shader, now a unit box.

## Known gaps

- The people are smooth cloaks with egg-shaped hoods, not clothed bodies.
- Wall stone is a drawn pattern, not modelled; the slate courses do not show from here.
- The sky has faint blotchy denoise noise. The infirmary door shows open sky behind it.
- Straw and small clutter hardly read.
