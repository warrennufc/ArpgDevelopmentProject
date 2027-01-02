# Spec 0011: Saving and loading

Issue: #16 · Owner: Gameplay (save files, slots, menus), Art and Audio (the waypoint's answer), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Nothing of it is built yet.

**Decided by M:** single-player, offline, saves on the player's own machine; the game saves at waypoints, campfires and towns, and when he enters a zone (added 1 January 2027), never anywhere else and never all the time; 6 heroes; death costs nothing, puts the hero back where he entered the zone, and killed mobs stay dead; a zone can be reopened or started fresh.

## Goal

The player never wonders whether the game was saved, never loses more than one stretch of road, and never loses a hero. Reaching a waypoint feels like getting home. Loading puts back the world as it was when he stood there.

**References and the qualities matched.** (1) M's rules above. (2) [security.md](../../production/security.md) §1: a save is data that can't run code, is checked when read, and survives a power cut. (3) Genre principles, in words: Diablo 2 keeps the hero but forgets the ground, so nobody waits for the world to load back; Dark Souls makes the save point a place you are glad to see. Principles only.

## Rules: when it saves

1. **A save is a photograph** of the hero and his zone on one physics tick, after everything that tick killed, dropped or paid. Loading restores that photograph and nothing newer.
2. **Save points work by themselves:**

| Where | When |
| --- | --- |
| Waypoint or campfire (**M**) | When he comes within **20 m** of it. Again only once he has been **30 m** away, or when he presses F within 3 m of it, as often as he likes (an item within 2.0 m is picked up first, spec 0010) |
| Entering a zone (**M**) | On the tick he stands in it, each time he walks in, at either end. Travelling to a waypoint saves there |
| Town (**M**) | On arrival; with each deal at a smith or vendor and each respec, on the tick it is done, not when the window closes; and on leaving, by the road, a waypoint, the menu or by closing the game |
| A new hero | On the tick he first stands on the beach, so his slot exists |

   20 m, so that **nobody can walk past one without saving**: Slieve Morne's green is wide enough to go round its stone at almost 19 m (table below). A dead hero doesn't save, and neither does coming back to life beside a waypoint.
3. **The game answers, quietly.** The waypoint's ember flares for 0.6 s with one low note, and "Saved" stands in the corner of the screen for 1.5 s. No pause, no banner, and it never dips an enemy's warning. In town only the word shows.
4. **It is never felt.** The photograph is taken on the tick; turning it into text and writing it happen on a worker thread. If a second save is asked for meanwhile, it waits, and a third replaces the second. Closing the game waits for the writing to end, 5 s at most.
5. **Settings are not part of it.** Keys, sound and picture settings have their own file and are kept the moment they are changed.

## Rules: leaving and coming back

6. **Before he leaves, he knows the price.** One window: "Last saved at the booley green, 6 minutes ago. Since then: 1 level, 3 magic items, 1 rare." **Keep playing** is the marked button, **Leave anyway** the other. It comes only when there is something to say: XP, gold, silver, an item or a story step gained since the last save; a rare or unique still on the ground in any zone ("The Rusted Sparth still lies on the ground"), which also counts in town; or a last save that failed (rule 17). So leaving from town is usually one click. The window's close button and Alt+F4 ask the same. Windows shutting down is never held up.
7. **He comes back where he saved,** beside the waypoint, at the zone's start or in the town square, with full life and barrier, every cooldown ready and no effect on him. Items on the ground are gone (spec 0010).
8. **Killed mobs stay dead (M), in every zone.** Each zone he has been in is kept as he left it: which mobs of which pack are dead, one by one, so a rare leader he has killed doesn't come back with his followers. The living stand in their places at full life. On foot he always walks back into that zone. When he travels to a waypoint of a zone with anything dead in it, the game asks "**As you left it** or **Fresh**"; Fresh forgets the dead of that zone at once, and its boss is alive again. The story steps stay done.
9. **Arriving is safe.** After loading, travelling, walking in or coming back to life, no enemy notices him until his first order: a step, an attack, a skill or a dodge. Those that were after him have gone back to their places. Three waypoints have a pack nearer than the 12 m at which it would notice him.
10. **Where death puts him.** "Where he entered the zone" (**M**) is where he last arrived: the end he walked in at, or the waypoint if he travelled or loaded there. Death neither saves nor loads.
11. **Leaving never pays.** Quitting before a save gives back an enemy, and takes back its XP and loot. Fresh gives the same enemy and lets him keep both. In town each deal is saved as it is done, so no roll at a smith can be taken back.

## How long is a stretch?

<!-- gaps:start -->
_Generated by `tools/design/save_gaps.py` from the zone layouts. Do not edit by hand._

| Zone, in story order | Fighting before its waypoint | After it | Everyone passes it within | Nearest hostile pack to it |
| --- | --- | --- | --- | --- |
| Drowned Strand | 4.2 min | 3.7 min | 10 m | 14 m |
| Ballywrack (town) | - | - | - | - |
| Wrack Mothers Lair | 4.9 min | 3.3 min | 8 m | 11 m |
| Slieve Morne | 1.8 min | 9.2 min | 19 m | 13 m |
| Barrowdeep | 8.4 min | 8.2 min | 14 m | 14 m |
| Dunkeel (town) | - | - | - | - |
| The Ember Mines | 10.3 min | 5.3 min | 10 m | 8 m |
| Doirewood | 2.2 min | 4.0 min | 13 m | 6 m |
| Kilfarrow (town) | - | - | - | - |
| The Thorn Abbey | 4.7 min | 5.7 min | 10 m | 18 m |
| Rathsolas | 2.3 min | 4.3 min | 11 m | 15 m |
| Hospice of the Last Lantern (town) | - | - | - | - |
| The Solasi Quarter | 2.0 min | 4.9 min | 10 m | 13 m |
| The Queen's Rath | 3.4 min | 6.0 min | 8 m | 14 m |

| | Longest stretch without a save | Average stretch |
| --- | --- | --- |
| Waypoints and towns only | 17.6 min | 6.6 min |
| The same, and on entering a zone (**M**) | 10.3 min | 5.0 min |

The longest with waypoints and towns only: Slieve Morne to Barrowdeep, 17.6 min; Dunkeel to The Ember Mines, 10.3 min; The Solasi Quarter to The Queen's Rath, 8.2 min.
<!-- gaps:end -->

Minutes are fighting time at doc 03's pace, with nobody dying, so a first run takes longer.

**Past means saved.** The fourth column is how far from the stone a hero can get by, at most; the tool fails when a zone is over the 20 m of rule 2.

**No stretch is too long.** PROPOSED limit: **12 minutes** between two saves; the tool fails when a zone breaks it. With waypoints and towns alone, Slieve Morne's waypoint to Barrowdeep's took 17.6. So M chose on 1 January 2027 that entering a zone saves as well. It needs nothing built in the zones, and the loot of an act's boss is safe as soon as the hero walks out.

**Worked example.** A level 16 Warrior passes Slieve Morne's waypoint with 1,180.5 XP, fights on for 9.2 minutes and walks into Barrowdeep: saved at its start. The power fails just before Barrowdeep's waypoint. He has lost 8.4 minutes: 109 chasers' worth of XP at 140 a level, so 0.8 of a level, and at spec 0010's rates about 4 items he could use that are magic or better. He stands at the foot of Barrowdeep's spur, and everything he did on Slieve Morne is kept. Without the save on entering, he would have lost 17.6 minutes and 1.6 levels.

## What a save holds

| Kept | How |
| --- | --- |
| Hero | Class, body (male or female), level, XP into the level, gold, silver ([spec 0012](0012-the-town-smith.md)), time played |
| Skills | Rank of each talent, the five slots. Free points are worked out, never stored |
| Items | Ten worn places and the 40 places of the bag, in order. The towns' stash stays shut until it has a spec and a place in this file |
| Trader and cook ([spec 0016](0016-gold-and-vendors.md), PROPOSED) | The shelf with the hero's level it was made for, up to ten sold items until he leaves town, the meal and its kills left; on an item, `lining` |
| Uniques ([spec 0017](0017-unique-items.md), PROPOSED) | On an item, its unique's id and rolls; on the hero, the uniques found and in which acts. An unknown id loads as the plain base with its lines |
| Story | A list of the steps done. His title (Stranger, Lamplighter) follows from it |
| World | Waypoints woken; for each zone he has been in, its dead mobs (pack id, and each mob's number in the pack from 0) and its explored ground |
| Place | The zone, and `at`: `start`, `far_end`, `waypoint`, `campfire` or `town` |

Explored ground is a map of 4 x 4 m squares, from the corner with the lowest x and y, along x first. It is stored as run lengths: so many hidden, so many seen, so many hidden, and so on. They add up to the number of squares (each side rounded up): 5,022 on Slieve Morne.

**Not kept:** life, barrier, cooldowns, effects, items on the ground, mobs' places, the camera.

**An item keeps its dice, not its numbers.** Each mod is stored as its id, its tier and its **roll**, 0 for the lowest value of the tier and 1 for the highest. The number the player sees is worked out from today's table: lowest + roll × (highest − lowest), rounded as the table is. A base whose own bonus is a range, as on every ring, amulet and belt (a Ruby Ring gives 20 to 30% Fire resistance), keeps one more roll for it, `base_roll`. So when Design changes a table, every old item follows: a +8 Strength that was in the middle of its tier is still in the middle. Were the numbers stored, a halved mod would stay at its old strength in old saves for ever, or fail the check below. Every value in today's table comes back exactly from a roll with four decimals (`test_saving.py` tries them all). An item keeps its name's words the same way: base and mods, no text.

**What the smith adds (spec 0012).** From the tick he pays for a first Rework, the item keeps `reworked`, the id of the one mod that may be reworked. If he takes an offer, it becomes the new mod's id on that tick; if he keeps the old line, it stays. An item that gives no silver when it is broken up, because a vendor sold it or a boss killed before dropped it, keeps `"no_silver": true`. Both are left out where they don't apply. An item level too far below the smith's is worked out, never stored. Whether he has killed an act's boss before is read from `story`, where each of the four has its own step, never from a zone's `dead`, which Fresh clears. The highest zone he has set foot in is read from `zones`.

A Warrior at Slieve Morne's waypoint, his bag shortened (CI checks this example against the item and skill tables):

<!-- example:start -->
```json
{
  "version": 1,
  "id": "9f3c61d2a07be845",
  "count": 41,
  "saved_at": 1798761600,
  "place": {"zone": "act2_slieve_morne", "at": "waypoint"},
  "hero": {"class": "warrior", "body": "male", "level": 16, "xp": 1180.5, "gold": 312, "silver": 14, "seconds_played": 7560},
  "skills": {
    "ranks": {"cleave": 5, "headlong": 3, "blood_up": 3, "open_veins": 2, "shield_bash": 1},
    "slots": ["sundering_strike", "cleave", "headlong", "", ""]
  },
  "worn": {
    "main_hand": {
      "base": "two_hand_axe_b2", "item_level": 17, "rarity": "magic", "for_class": "warrior",
      "mods": [{"id": "added_physical", "tier": 2, "roll": 1.0}, {"id": "strength", "tier": 3, "roll": 0.0}],
      "reworked": "added_physical"
    },
    "head": {"base": "plate_head_b2", "item_level": 15, "rarity": "common", "for_class": "warrior", "mods": []},
    "ring_1": {"base": "ruby_ring", "item_level": 15, "rarity": "common", "for_class": "warrior", "base_roll": 0.7, "mods": []}
  },
  "bag": [
    null,
    {"base": "plate_chest_b2", "item_level": 16, "rarity": "common", "for_class": "warrior", "mods": [], "no_silver": true}
  ],
  "story": ["washed_ashore", "wrack_mother_dead"],
  "waypoints": ["act1_drowned_strand", "act1_ballywrack", "act1_wrack_mothers_lair", "act2_slieve_morne"],
  "zones": {
    "act2_slieve_morne": {"dead": {"p01_road_wolves": [0, 1, 2, 3, 4]}, "explored": [30, 6, 47, 9, 44, 11, 4875]}
  }
}
```
<!-- example:end -->

## Rules: the files

12. **Where.** `%APPDATA%\Emberfall\saves\slot_1.json` to `slot_6.json`. **This needs the project's own user folder switched on (`use_custom_user_dir`, name `Emberfall`) before the first save is ever written.** Today the folder is named after the working title, `Godot\app_userdata\Emberfall (working title)`, so the day the title changes every hero would seem gone.
13. **Written so that a power cut can't hurt it.** `id` is a random word given to a hero when he is made; `count` goes up by one with each save.
    - **Writing:** write `slot_1.tmp`, read it back and check it. If `slot_1.json` is whole, remove `slot_1.bak` and rename `.json` to `.bak`; if `.json` is damaged or missing, the good `.bak` stays. Then rename `.tmp` to `.json`.
    - **Loading:** the last save was cut short if `.tmp` is whole and one of these holds; then finish its renames first. Otherwise remove `.tmp`.
        - It has the same `id` and a higher `count` than `.json`, or than `.bak` when `.json` is not whole.
        - Neither `.json` nor `.bak` is whole, as with a new hero's very first save. If `.start` is whole, `.tmp` must have its `id` and a higher `count`; if not, `.tmp` is taken as it is.

      Then `.json` is loaded if it is whole, whatever its `count`; if not, `.bak`; if not, `.start`.
    - **Once a session,** right after loading, the file he loaded is copied to `slot_1.start`. Two saves can follow each other within seconds, and Windows may still hold both in memory when the power goes.

    On Windows, Godot's rename first deletes the old file and then moves the new one, so a plain "write and rename" has a moment with no save at all. The order above was tried in Godot 4.8 with three saves in a row, each stopped after every step and with the old files whole, damaged or missing: a whole save was never lost. So were 12 mixes of damaged, missing and another hero's files, and the right save loaded each time (project files, `design/saves_1jan/file_order_probe/`; run on Linux, with Windows's rename played in two steps).
14. **Read with care.** JSON only, with `JSON.new().parse()`, which reports a bad file quietly. Larger than 1 MB: not read. JSON brings whole numbers back as decimals and can bring back infinity (`1e999`), so every number is checked to be finite and turned back into its type.
15. **What is wrong costs only itself:**

| Found | Then |
| --- | --- |
| The newest file can't be read, or its class, body or level is not one that exists | The next is used: "The last save was damaged. You are back at the booley green, 11 minutes earlier." |
| None can be read | The slot shows "Damaged" and can't be started or overwritten, only deleted |
| More XP than the level needs, say after a balance change | He gains the levels |
| XP below 0, gold, silver, `count` or time played out of range or not a number | The nearest allowed value, 0 if there is none |
| A talent that doesn't exist, a rank over its highest, too many points, a tier not opened | All points come back unspent, and the game says so |
| A slot with a skill he doesn't have | The slot is empty |
| An item with an unknown base or mod, or an entry past the bag's 40th | It is left out, and the game says which |
| An item worn where it can't be | It goes into the bag; if that is full, it is left out, and the game says which |
| A roll outside 0 to 1 | 0 or 1, whichever is nearer |
| No `base_roll` on a base that has a range now, or a mod without its roll | 0.5, the middle, silently. A `base_roll` on a base without a range is ignored |
| `reworked` names a mod the item doesn't have, or `no_silver` is anything but true | The mark is dropped, silently |
| Map, mob or waypoint of a zone that has changed; an unknown story step | That entry is forgotten, silently. If his place is gone, he starts at the zone's start; if the zone is gone, in the last town he reached |

    Before the first save after such a repair (the silent ones aside), the file as it was is copied to `slot_1.repair_1.json`, then `_2` and so on; the newest five are kept.
16. **Old saves always load.** `version` goes up when the shape changes, and one small function brings each version to the next. Before a newer game first writes over an older save, it copies it to `slot_1.v1.json`. If **any** file of a slot is from a newer game, the slot is greyed out, "Made by a newer version", and nothing in it is touched.
17. **When it can't write** (full disk, folder locked), the old save stays, the corner says "Not saved: the disk is full" in red until a save works, it tries again at the next save point, and the leaving window says it too, in town as well.

## The six heroes

18. The list shows for each: title, class, level, place, time played and when it was saved, the last played on top. "Continue" loads that one. A damaged or newer hero never blocks the others.
19. **Deleting** means holding the button for 1.5 s. The save that would have loaded becomes `slot_1.deleted.json` and stays until another hero is deleted from that slot; the slot's `.json`, `.tmp`, `.bak` and `.start` all go, so nobody comes back by himself.
20. Each hero stands alone. Nothing is shared, so copying one `.json` moves one hero to another computer. Editing or copying one's own save is allowed.

## What this changes elsewhere

- **0010:** when he quits, its question about a rare on the ground is a line in the leaving window (rule 6). Before a fresh instance it stays as it is.
- **0007:** its rule 8 now says that nobody notices a hero who has just arrived (rule 9 above).
- **World & Levels:** pack ids are now part of a save. A pack that is moved keeps its id; a new pack, or one whose creatures change, gets a new one. A waypoint stands where nobody can pass it more than 20 m away.
- **Art, Audio:** the waypoint's ember flare and its note (rule 3).

## Out of scope

The look of the menus, the stash (one shared by all heroes needs its own file and an order of writing that can't double an item), running food buffs (the food spec says), online saves, two copies of the game open at once, levels 60 to 100.

## How to test

Automatic, in both control schemes. Files go to a test folder under `user://`, never the player's.

- **Round trip:** a hero with ten worn items, a full bag of five-mod rares, 99 points, every zone explored, silver, one reworked item, one with `no_silver` and a ring with its `base_roll` is saved, loaded and saved again: the two files are the same but for `count`, `saved_at` and `seconds_played`. The example above loads, and gives an axe with +6 Physical damage and +10 Strength, and a Ruby Ring with 27% Fire resistance. He has 14 silver, only the axe's marked line can be reworked, and the chest in the bag gives no silver, also after it is raised.
- **When:** in each zone he walks past the waypoint along the way through, and again as far from it as the ground allows: one save each time. At 19.5 m: one; at 20.5 m: none. He fights round it for a minute without going 30 m away: still one. Dead beside it, or coming back to life there: none. In town, one on arrival and one for each deal; the game killed with the smith's window open after a deal: the deal is in the save. During 10 minutes of fighting elsewhere: none. Walking into a zone at either end: one, on the tick he stands in it; travelling to its waypoint: one, not two. Coming back to life at its start: none.
- **F at the stone:** at 2.9 m it saves, at 3.1 m not; with an item 1.9 m away it takes the item.
- **Smooth:** during a save with seven chasers on him no frame is over 16.7 ms (min-spec PC), and his path and contact tick are the same as without one.
- **Loading:** he kills only the rare leader of a pack of six, saves, kills one more, leaves and loads: the five followers stand there at full life and the leader doesn't, and his XP is as it was saved. The same after walking on a zone, saving there and coming back. Travelling back with Fresh: all six. At Doirewood's waypoint, with the nearest pack alive, 30 s without a key: nobody comes. One step: they notice him. The same after dying there.
- **Cut short:** the game is stopped after each step of rule 13, three saves in a row, with the half-written file cut off or filled with zeros, and with `.json` whole, damaged or missing at the start: a save that was once whole on the disk is never lost. With `.json` and `.bak` both zeroed, `.start` loads, or a whole `.tmp` of the same hero with a higher `count`. A new hero's first save, stopped once `.tmp` is whole, loads. Another hero's `.bak` or `.tmp` in the slot never wins over a whole `.json`.
- **Rubbish:** no file, an empty one, 2 MB, `[]`, lists nested 1,000 deep, and one file for each thing named in rule 15's table, each number also as "12", -1 and 1e999: the table's row each time, in under 1 s, with no script error, and the file as it was still there.
- **Deleting:** after ten saves a hero is deleted: the slot is empty, also after a restart, and a new hero there never turns into the old one.
- **Versions:** one real save of each old version stays in the tests for good, and each loads. A save of version + 1 is shown grey and its bytes don't change.
- **No room:** with a folder that can't be written to, the message shows, the old save is untouched, and the next save after unlocking works.
- **Table change:** a rare's mod is halved in the table: the same save shows the halved number at the same place in its range.
- **Leaving:** in town no question; 1 s after a waypoint with nothing gained, none; after a kill, the window with the right minutes, levels and items; after breaking up one magic item and nothing else, the window; with nothing gained but a rare on the ground, or a failed save, the window, in town too. Closing the game during a slow write: the save is whole.

**Playtest (ten minutes):** play past one waypoint, then leave when you like and come back. Did you know, before you left, what you would lose? Were you where you expected? Did you ever feel the save?
