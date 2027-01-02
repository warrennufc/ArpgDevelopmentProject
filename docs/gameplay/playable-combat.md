# Playable combat: how the pieces fit

The main scene is a combat sandbox. Every number here that comes from a proposal is PROPOSED until Design signs it off.

| Piece | Job | Never does |
| --- | --- | --- |
| `Player` | Reads input once per physics tick, moves and turns the body | Draw |
| `PlayerDodge` + `data/dodges/*.tres` | Dodge rules in ticks (#17): distance, safe window, when control returns, cooldown | Read input |
| `DodgeRoom` | Which enemies a dodge passes, where it may end, and the step out of one ([spec 0006](https://github.com/warrennufc/ArpgDevelopmentProject/pull/219), rules 4 to 6) | Move an enemy |
| `PlayerAttack` | Presses to swings through `BasicAttack`, lands them on every enemy in the arc | Pick targets by itself (`MeleeAim` does) |
| `PlayerVitals` | Hits taken, flinch or stagger, death, return to the zone's start | Take control away, except on death |
| `HeldAxe` + `hero_axe.glb` | Keeps the axe in both fists, after breath and flinches have moved the arms ([how](../animation/README.md#the-axe-in-his-hands)) | Move the body |
| `HeroModel` | Draws the hero from the player's interpolated place, plays sounds | Decide a rule |
| `MeleeChaser` + `ChaserBrain` + `data/enemies/chaser.tres` | A normal mob: walks up, locks a circle in front of it, warns with `AttackRing`, strikes; `ChaserFigure` tilts its body to show it | Let a plain hit stop its wind-up, or strike outside its circle |
| `BodyFall` | A killed chaser's body: thrown along the blow, down, still, crumbling. `HitTable` reads the numbers from `data/combat/hit_feedback.json` | Collide with anyone, or tilt back toward upright |
| `HitFeedback` | What the hero's blows look like (spec 0008): flash, spray (`HitSpray`), damage number (`DamageNumbers`) and one camera kick (`CameraKick`) a tick; for a blow he takes, the red screen edge (`HurtFlash`), blood and the same kick. All sized by `data/combat/hit_feedback.json` | Change a fight, wait, or make a node during one |
| `MobWeight` | How fast a mob's body can do what it wants: gathering speed, braking in time, where it will stand | Decide where to go |
| `WalkRound` | One chaser's way to the hero past the other mobs | Move anyone |
| `SolidRound` + `data/enemies/ways_round.tres` | Any walking enemy's way to the hero past what is solid | Mind other mobs (`WalkRound` does), or set a speed (`MobWeight` does) |
| `MobCrowd` | Who is near a mob, from squares filled once a tick, and how a chaser slides past them | Decide where anyone wants to go |
| `AttackTurns` | Which chaser may begin its wind-up now. The hero carries it | Hold up a heavy attacker (`CreatureMob` doesn't ask) |
| `MobNumbers` | Life and damage by role and level, from `data/balance/fundamentals.json` | Hold a number itself |
| `CreatureMob` | Moves a `ProceduralCreature`, warns with `AttackRing`, strikes on the contact tick | Turn or walk during a warned attack |

Rules worth knowing before changing anything:

- **Move the hero and every mob with `GroundSlide.move(self)`**, not `move_and_slide()`, which now and then froze them at the corner of a prop they brushed past. `test_ground_slide.gd` puts them there.
- **Nothing in a fight is drawn for the first time in the fight** (#422). A played scene carries a `FirstDraw`: behind a dark cover over the first two frames it draws every enemy of the scene's spawners and pack markers, alive, struck and dying, the effects that hang on the hero, and covered rags. A new creature needs nothing but its scene under `scenes/world/mobs`, named as the zones' rosters name it (with or without `_mob`). Call `FirstDraw.warm_gear(piece, hero)` when armour drops or the bag opens. An enemy that changes its paint in a new way has to be shown that way in `FirstDrawStage`; `test_first_draw.gd` says so when it isn't.
- **A fall out of the world** is `PlayerVitals.fall_limit` metres (12) below the last ground he stood on, and puts him back at the zone's start (#266). How deep a zone goes makes no difference; one drop between two walkable places must stay under it.
- **Order in a tick:** the player runs before the mobs (`process_physics_priority` -10), so a dodge pressed on the tick of a blow wins.
- **Attack beats move** on the same tick: movement waits for `BasicAttack.may_move()`, asked after all input is read.
- **Moving never makes him attack faster** (PROPOSED, spec 0002). A move ends the recovery for his feet, not for the next swing: that starts on the tick it would have without the move. `BasicAttack` keeps this one clock; ask `can_start()` before pressing for a held button. A dodge clears it, and skills will not ask it.
- **Click to move finds its way** (PROPOSED, spec 0001, #138). `ClickPath` asks the zone's navigation map on the tick of the click, every 0.1 s after that, and at once when the destination jumps by 0.25 m. `Player` only takes its direction and the metres left, and brakes by those. Tell it a destination with `set_move_target()` and forget it with `clear_move_target()`, never by the flag alone, or an old way stays behind. Enemies are not on the map: he slides along them, and stands when he gets no nearer. Without a map he goes straight. WASD never asks it.
- **Click to move lets go with the button.** Once a click has brought its swing, releasing the button forgets the enemy, even halfway through a chase. A click he still has to walk for is kept until it has brought one.
- **The picture follows the rule.** A drawn dodge takes its time from `PlayerDodge.drawn_seconds()`. Moment times come from `hero_dodges.clips.json`, not from the `.tres`.
- **The blow is drawn on the contact tick.** `PlayerAttack.clip_seconds()` stretches the swing clip to the wind-up and recovery in the skill's `.tres`, so tuning them needs no new clip while the clip plays at 0.75 to 1.5 of its own speed. His hips turn to the aim at once (#294): `test_hero_axe.gd` holds them to 15 degrees at the blow from a stand, a run, a dodge away and with the enemy behind. He stays on that aim until 0.17 s after the blow, wherever the cursor goes, then turns calmly.
- **7 is slow motion** in the sandbox, a quarter speed, and **8 is a close camera**, to look at a swing.
- **Blink** sets the new place first and calls `reset_physics_interpolation()` after it. The other order draws the hero sliding across. `GroundTravel` finds that place: up and down any ground he could walk on, to the first wall. A flat move stops at the first rise (#221).
- **A wind-up holds its ground** (PROPOSED, spec 0002). A plain hit on a normal mob in its wind-up flashes and rocks it, but doesn't stop or move it: call `brain.flinch()`. Only a stagger, stun, freeze, death or a Leap's landing (`push_away(..., true)`) stops an attack: call `brain.stagger()`. `test_standing_still.gd` fails if holding attack keeps chasers off.
- **A chaser strikes at most once every 1.6 s**, whatever hits it (PROPOSED, spec 0007). After a flinch it walks at once, but `rest_time` keeps the next wind-up until 1.0 s after its last blow.
- **Chasers surround him** (PROPOSED, spec 0007). One with another mob in its path circles him at the distance it has. It keeps its way round until its path has been free for 0.5 s (`keep_side_time`, not in the spec): choosing afresh at every narrow gap sent it back and forth behind the others. It bends its way at most 600 degrees a second (`bend_speed`), or it would zigzag along another mob's edge.
- **A crowd must stay cheap** (#299). Ask `MobCrowd.of(tree).within(...)` for the mobs near a place and never loop over all of them for each mob: 40 chasers looking at everyone cost half the frame's budget. Chasers don't collide with other mobs in the physics engine, which took more than half of a crowd's tick; `MobCrowd.step_past` keeps them apart as flat circles of their `hit_radius`. Walls, the hero and the creatures still use physics. `test_mob_crowd.gd` fails when twice the mobs cost much more than twice the time.
- **Every mob has weight** (PROPOSED, spec 0007 "Weight", #410). It notices for 0.3 s, gathers speed, and begins to stop early enough to stand where it strikes. Give `brain.glide` what `MobWeight.closes_in()` says before each `brain.step()`, and count a warning circle from where the body will come to rest. A flinch, stagger or push calls `halt()`, so walking never adds to a knockback. What has hooves only goes where its nose points. To slow a mob, change its `move_speed`: it then gathers speed as much more slowly.
- **Nothing solid keeps an enemy from him** (PROPOSED, spec 0007 "Ways round", #438). A new walking enemy asks `SolidRound.way()` on each tick it walks, calls `forget()` as its wind-up begins, and gives its brain `SolidRound.distance_in_sight()`, so that it never strikes at a post he stands behind. It asks the navigation map every 0.25 s and sweeps its own body ahead on every third tick. Who goes on which tick comes from where each one sets out, never from chance, or the same fight would not play the same way twice. On a floor without a map it only feels its way, and can stay in a dead end.
- **They strike one after another**, 0.15 s apart at least, and the one that has been ready longest goes first. A chaser asks `AttackTurns.take()` on every tick it is ready; one that stops asking loses its place.
- **Waking:** within 12 m with no wall between, or hit from anywhere. `ChaserBrain.woke` then calls the idle ones within 6 m, who join 0.2 s later and don't call. The hit that kills an idle one makes it call too. It gives up when the hero has been over 20 m away for 3 s.
- **The attacker pushes.** `PlayerAttack` calls `take_hit()`, then `push_away()` with the push of the weapon's weight in the feedback table (`HitTable.weight()`) on mobs that have it. Bruisers and elites don't.
- **A mob doesn't show that it was hit; it reports it.** `PlayerAttack.hit_landed` goes to `HitFeedback`, which lights the body and counts the crowd: the four nearest spray in full, the rest half, never more than 420 pieces a tick. A new mob only names its row under "materials" with `made_of`. The rock and the push stay the mob's own.
- **The red edge lights at most three times a second**, small hits at most twice (seizure risk, spec 0008 rule 7). `HurtFlash` is the only thing that may light it: report a blow with `hit(row)` and it decides.
- **A kick moves only `Camera3D.h_offset` and `v_offset`**, never the rig, so nothing else may use those two.
- **A kill throws the body** 1.5 times the push of the blow (spec 0008, rule 8), so `push_away()` still counts on the tick that killed it, and only then. A death without a blow drops it where it stood. The fall is planned once, on the killing tick: how far to the first wall, and which way has room and ground to lie on. A kill doesn't flash.
- **A dodge never drags an enemy or ends inside one** (PROPOSED, spec 0006). The hero and the enemy both ignore each other, through `DodgeRoom`; if only one does, the other is carried along. They are solid again once they stand apart. Release them before the hero moves: enemies still see last tick's place.
- **An early Space is kept** for the last 0.3 s of the cooldown and aims on the tick it fires. `PlayerDodge.refused` says an earlier one was dropped.
- **Nothing that lands inside the hero throws him.** Two solid bodies in one place are thrown apart by the physics, up into the air or across the map (#123). `DodgeRoom.make_room()` runs first in his tick: an enemy more than 0.1 m inside him is passed like one in a dodge, and he steps out. Hero and mobs never ride each other as moving platforms.
- **Rules run on ticks, never on drawn frames.** Life comes back in `Health._physics_process`. A rule that follows drawn frames makes a fight end differently on a busy machine (#333).
- **What you see is what hits.** A ring's blow lands on whoever stands inside it on the contact tick; the hero faces the locked aim until the swing lands.
- **A ring lies over the ground** (`AttackRing`, #267): it follows slopes up to 50 degrees and steps, and stays the exact circle of the blow from above. At walls, cliffs and ledges it runs on level. It measures the ground once, when the warning starts, so call `warn()` in a physics tick. A dark fill is a small blow, a bright one a big blow; both have a near-black edge, or the line is lost on fire-lit streets (#396).
- **A stopped clock** (`Engine.time_scale` at 0) still sends ticks, each 0 s long. A mover that divides by `delta` or counts ticks must skip them, or its body is lost for good (`test_stopped_clock.gd`).
- **Tests** use `tests/support/combat_stage.gd`: the real player on real ticks at 60 or 120 Hz. Press keys after `await stage.ticks(n)`; the next tick reads them.

## PLACEHOLDER

- "NOT READY" in the debug readout stands in for the cooldown icon's flash and dull click (#217).
- The axe swing is a first draft for M to steer; axe, blow and grip are real, the way he swings is not approved (#57). Killed, he keeps the axe in his fist and its haft can stand up from the ground or cut into it.
- Every class swings the Warrior's axe until bows and staffs shoot (#11).
- The chaser's capsule body, its tilts and its fall (#12). Every blow kills as Physical, without a burst, until blows have a damage type (#11).
- Creature bodies, life and damage (#157, PR 149).
