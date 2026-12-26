# Research: how combat should feel in the player's hands

Design, 2026-12-19, for M's "Gameplay" brief: no stutter, fluid action, the player in control and absorbed. These notes back [spec 0003](../specs/0003-combat-feel-targets.md). We take general lessons from these games, not their content.

## What we take from each reference

| Reference | What makes it feel good | What we take |
| --- | --- | --- |
| **Diablo 3** | Clicking to move cuts off the end of a skill animation, so the hero always answers the mouse. Monsters fly, burst or crumble on death; the designers say this was a big part of why combat felt satisfying. Generous click targets. | Movement cancels recovery (0002). Exaggerated, overkill deaths. A 1.3× hover area on enemies. |
| **Older Diablo games** | Attack speed only changed in steps (breakpoints), which players found confusing. | Attack speed scales the clip smoothly, with no breakpoints. |
| **League of Legends** | A basic attack is a short windup (baseline share 0.3 of the attack) and then free movement. A new order during windup cancels the attack; after release, orders are free. Quick cast fires skills on key press; a range indicator is optional. | Short, readable windups; freedom after contact; Quick cast as the default with Cast on release as a setting. |
| **Path of Exile 2** | Every character has a dodge roll that can cut off almost any action, which made its slower, heavier combat still feel in the player's control. Bosses use clear windups and ground markers. | The dodge cancels anything, including windup (M decided 2026-12-19). Minimum tell times with ground markers on big hits. |
| **Torchlight** | Bright, punchy feedback and fast packs that melt, so the player keeps moving forward. Many short character animations. | Input for the tempo pass: trash mobs dying in one to three hits keeps the flow; reading hits through flash and flinch rather than pauses. |
| **Magicka** | Elements combine and cancel (water plus cold gives ice; fire and cold negate). A wet wizard casting lightning shocks himself. The world and the spells talk to each other. | Surfaces and weather that react to skills in looks and sound (Wet, Dry brush, Ice, Oil). M, 2026-12-20: they never change damage or status effects. |
| **Action-game cancel design** (God of War and Ninja Gaiden analysis) | Cancels are the difference between "laggy" and "crisp". A buffered command can be replaced before it fires, which keeps control responsive. | One buffer slot where the last press wins. |
| **No Rest for the Wicked players** | Complaints that a long input buffer keeps swinging after the player wants to stop. | A 0.3 s buffer window; releasing a held button stops at once. |
| **Last Epoch players** | Movement felt clunky while a skill had to finish its whole animation, worst at low cast speed; it improved once the developers tightened input. | Every state has a quick way out (cancel matrix). |
| **Godot 4.8 docs** | 60 Hz physics on a 144 Hz screen jitters; physics interpolation fixes it but adds latency, which a higher tick rate wins back. First-time shader compilation causes stutter. Exclusive Fullscreen and a frame cap just under the refresh rate cut input lag. | 120 Hz physics with interpolation, shader precompilation at load, object pools, Exclusive Fullscreen with a capped frame rate. |

## Sources

- Godot docs, Fixing jitter, stutter and input lag: https://docs.godotengine.org/en/4.8/tutorials/rendering/jitter_stutter.html
- League of Legends wiki, attack windup: https://wiki.leagueoflegends.com/en-us/Attack_windup
- Game Developer, Combat Canceled: God of War and action game design: https://www.gamedeveloper.com/game-platforms/combat-canceled-i-god-of-war-i-action-game-design
- PC Gamer, Path of Exile 2's dodge roll: https://www.pcgamer.com/path-of-exile-2-is-building-on-a-decade-of-action-rpg-depth-but-its-the-no-cooldown-dodge-roll-im-really-psyched-about
- Path of Exile 2 combat philosophy summary: https://saschb2b.github.io/game-mechanics/games/path-of-exile-2/combat-philosophy
- GamesBeat, Creating corpses in Diablo 3: https://gamesbeat.com/creating-corpses-making-bodies-matter-in-diablo-3/
- Last Epoch forum, movement responsiveness and animation cancelling: https://forum.lastepoch.com/t/movement-responsiveness-and-animation-cancelling/35706
- No Rest for the Wicked forum, input buffering: https://forum.norestforthewicked.com/t/input-buffering-combat-queueing-feels-too-unresponsive-in-dynamic-situations/16313
- Magicka wiki, element details: https://magicka.gamepedia.com/Elements/Details
- Maxroll, Diablo 3 attack speed breakpoints: https://maxroll.gg/d3/resources/attack-speed-breakpoints-explained
