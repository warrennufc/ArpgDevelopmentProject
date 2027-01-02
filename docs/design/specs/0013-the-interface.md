# Spec 0013: The interface

Issue: #8, #21 · Owner: Design (layout, rules), Art (frames, pictures), Gameplay (code), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. The fight screen, the hero window, the skill trees and the map are built. What they still wait for is listed at the end.

**Decided by M:** the interface is designed around Diablo 4's (1 January 2027). Five skill slots in both control schemes. The class dodge on Space. No mana, no rage, no potions. A small map, a map laid over the fight, and ground he has not seen stays hidden. Common white, magic blue, rare yellow, unique deep amber-gold. Pointing at an item shows green and red differences.

## Goal

In a fight the eye stays on the hero. Everything else is where a Diablo 4 player's hand and eye already look for it. Between fights, a window answers its question in two seconds: is this better, what do I learn next, where do I go.

## References, and what is taken from each

Layout and manner only. Every frame, picture, letter and colour is our own.

| Reference | What it does well | What we do |
| --- | --- | --- |
| Diablo 4, fight screen ([quarterly update, February 2020](https://news.blizzard.com/article/23308274/iv2020-2), [HUD](https://www.purediablo.com/diablo4/HUD)) | Life and skills in one piece at the bottom middle, map top right, the enemy's life top middle | The same places. One vessel only, because there is no second resource. Life on the left end of the bar |
| Diablo 4, hero and bag ([guide](https://www.gamepressure.com/diablo-iv/interface/z0109a5)) | The hero stands among his equipment on the right; every item takes one place | The same, with the two totals of [spec 0010](0010-loot-and-experience.md) under him |
| Diablo 4, skill tree | A dark board where the learned path is lit | Three trees side by side, all 31 skills in sight without scrolling |
| What players disliked ([forum](https://us.forums.blizzard.com/en/d4/t/feedback-on-d4s-graphics-ui-and-visual-presentation/13290), [GameRant](https://gamerant.com/diablo-4-players-unhappy-ui/)) | Plain letters, large empty buttons, prompts that never leave | Our own letters, small buttons, and a key hint that is gone after 14 s |
| Irish metalwork: the ring brooches and bell shrines of the 8th to 11th century | Knotwork in bronze on a plain ground | The life vessel is a ring brooch. Bog oak, black iron, bronze |

## Rules: the fight screen

1. **The middle stays empty.** Nothing but a fading zone name stands within 300 px of the hero at 1920 x 1080. Text over the world has a dark edge and no plate.
2. **Life** is the blood in the vessel, with its number. What a blow takes stays pale for 0.35 s and then drains, so that its size can be read. Under 30% the blood beats. A Mana Barrier will lie round it as a ring of light.
3. **The bar,** from the left: basic attack, five skills, dodge. Each slot names its key. WASD: right click, Q, E, R, C. Click to move: right click, Q, W, E, R.
4. **A used slot** darkens, a dark hand sweeps away as it gets ready, and its seconds count down. When ready it flashes once. Pressed too early, its edge lights red for 0.35 s ([spec 0006](0006-class-dodge.md), rule 9).
5. **Experience** runs along the foot of the bar, in tenths. The level stands at its end. Unspent points are named above it, with the key that spends them.
6. **The enemy** under the cursor, or else the last one struck, has its name and life at the top. The name takes its rank's colour. It fades 1.6 s after the last look or blow.
7. **The small map** is turned like the world: up on the map is up on the screen. It shows enemies within 30 m, the waypoint, the ways in and out, and people who trade. Ground he has not been within 19 m of stays dark, and seen ground stays known until the game ends.
8. **The large map** (Tab or M) lies over the fight, see-through, and stays while he walks.
9. **Red** of the kind enemies warn with (#E0352B) is used nowhere in the interface. Orange stays with fire.

## Rules: windows

10. **Keys:** I the hero and bag, K the skills, Tab or M the map, Escape closes. One window at a time. The game runs on behind it (spec 0010, rule 11).
11. **A click that begins on a window never reaches the world,** however far it is dragged and whatever else is pressed meanwhile. Nothing on the fight screen itself catches the mouse.
12. **The hero window:** right click or drag wears an item, and the same takes it off. Places he can't use refuse with a reason in words. Sort puts the best first. Alt shows tiers and ranges. Stats opens all his numbers.
13. **An item's rarity** shows in its edge and, faintly, its ground. What he can't wear is tinted red.
14. **The item's page** follows spec 0010, rule 13: Damage and Toughness in percent on top, then every line with its difference, then what he would lose, and the worn item beside it. With two rings on, it has the totals against each and takes the place of the weaker one. Against an empty hand it shows the damage gained, not a share. A full diamond marks a line the totals count, a hollow one a line they don't.
15. **The skill trees:** a lit path for what is learned, a pale edge round what a point can go into now, dark for the rest. Each gate shows the points it needs and how many are in. Square is pressed, round always works, the knotted ring ends a tree. Click spends a point, when the button comes up, so a drag costs nothing. Point at a learned skill and press a skill key, or drag it, to put it on the bar; a right click puts it on the right button.

## The pieces

- **Letters:** Metamorphous for names, Alegreya for everything read. Both free (OFL). Smallest text 15 px at 1080p. Figures stand on one line and are equally wide.
- **Frames:** `docs/art/ui/build_frames.py`. **Item pictures:** `docs/art/ui/build_items.py`, from our own gear models. **Skill pictures:** `docs/art/ui/build_skills.py`.
- **Skills in words and numbers:** `data/skills/trees.json`, from the class files in `docs/design/skills/` by `tools/design/gen_skill_trees.py`.
- **Size:** drawn for 1920 x 1080 and scaled with the window.

## PLACEHOLDER until the rest is built

Tracked in #474.

| What | Until |
| --- | --- |
| Every hero starts at level 18 with a bag of sample items and 3 points to spend | Loot and experience (#8) |
| What he wears changes only his looks, not the fight. Only the Riveted pieces have models | Stats (#18), gear models |
| Hand axes, skeans and wands show the pace of their class's first weapon | Their attack data (PR 476) |
| A skill key lights the slot and says the skill is not in the game yet | Skills |
| One picture for each kind of item, whatever its band | Gear models |
| Enemies are called by their working names | Names from Story |

## Acceptance tests

`tests/unit/test_game_hud.gd`, `test_zone_chart.gd`, `test_gear_item.gd`, `test_hero_sheet.gd`, `test_skill_book.gd`:

1. I, K, Tab and Escape open and close, one window at a time, without a pause.
2. A press that began on a window starts no swing, also when it is dragged out and the wheel turns; the next one does. A drag spends no skill point.
3. Nothing on the fight screen catches the mouse.
4. The bar's keys follow the control scheme, its pictures the class.
5. A two-hander needs room for both old hands, or nothing changes.
6. The worked example of spec 0010 reads Damage −4% and a loss in Toughness, although its Armor line is green.
7. Skill rows, capstone level and points follow `docs/design/skills/README.md`, and every line of all 93 skills has its numbers at every rank.
8. Every one of the 430 bases has a picture and words.
