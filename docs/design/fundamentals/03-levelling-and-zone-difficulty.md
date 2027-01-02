# 03: Levelling and zone difficulty

Status: PROPOSED by Design, waiting on M. M decided: levels 1 to 100, 1 skill point per level, story ends about level 60 in about 10 hours, fixed zone difficulty with no scaling. Levels 60 to 100 are parked. Numbers: `data/balance/fundamentals.json`, keys `levelling`, `mobs`, `acts`.

## Goal

The first levels come fast, then settle into a steady pace. The world does not follow you. A zone that beat you at level 25 is easier at level 30, because you grew and it did not.

## Rules: levelling

- **XP comes from mob kills.** A normal chaser pays 10 XP at mob level 1, growing 4% per mob level. Rank multiplies it: magic x2, rare x6, boss x25. So does role, in step with how long the mob takes to kill: swarmer x0.4, ranged x0.8, chaser x1, bruiser x2.5. No kind of mob is worth farming or skipping.
- **Kills per level** start at 20, rise by 15 each level, and stop at 140 from level 9.
- **Each level from 2 to 100 gives 1 skill point and more life.** That is 59 points at level 60 and 99 at level 100. Levels give no attribute points; those come from gear and passives.
- **Extra XP carries over.** One big kill can give several levels. XP stops at level 100. Death takes no XP (M: death costs nothing).
- **Low mobs pay less.** Mobs up to 3 levels below you pay in full. Each further level costs 15%, down to a floor of 10%. Higher mobs pay no bonus beyond their own larger XP.

### XP curve

"Kills" means normal chasers of your own level. Time assumes 13 of these a minute (`campaign_kills_per_minute`).

| Level | XP per kill | Kills to next | XP to next | Hours to get here | Skill points |
| --- | --- | --- | --- | --- | --- |
| 1 | 10.0 | 20 | 200 | 0.0 | 0 |
| 5 | 11.7 | 80 | 936 | 0.2 | 4 |
| 10 | 14.2 | 140 | 1,993 | 0.9 | 9 |
| 15 | 17.3 | 140 | 2,424 | 1.8 | 14 |
| 30 | 31.2 | 140 | 4,366 | 4.5 | 29 |
| 45 | 56.2 | 140 | 7,863 | 7.2 | 44 |
| **60** | 101.2 | 148 | 15,011 | **9.9** | 59 |
| 80 (parked) | 221.6 | 476 | 105,484 | 16.9 | 79 |
| 100 (parked) | 485.6 | none | none | 39.3 | 99 |

The story takes 7,720 kills: 1,420 in Act 1, then 2,100 in each later act. From level 60, each level needs 6% more kills than the last.

### XP falloff

| Hero levels above the mob | 0 to 3 | 4 | 5 | 6 | 7 | 8 | 9 or more |
| --- | --- | --- | --- | --- | --- | --- | --- |
| XP paid | 100% | 85% | 70% | 55% | 40% | 25% | 10% |

**Example.** A level 30 hero kills a level 23 rare. Base XP is 10 x 1.04^22 = 23.7. Rare makes it 142.2. Seven levels below pays 40%, so the hero gets **56.9 XP**.

## Rules: zones

- **Every zone has one fixed level.** It is shown on the map and never moves with the hero.
- **Mobs use the zone's level**, whatever their rank. Rank changes life, damage and XP, not level.
- **Zones step up in order:** Act 1 levels 1 to 15, Act 2 15 to 30, Act 3 30 to 45, Act 4 45 to 60. Each act starts where the last one ended, so no border jumps.
- **Stuck players have a way out:** go back a zone. Mobs up to 3 levels lower still pay full XP. Farming 5 levels lower is safer but always slower than fighting at your own level, and a test checks this.

### Five levels under or over

A level 30 zone, with an average hero for each level (`expected_hero`). The target is a normal chaser with 621 life that hits for 38.4. "Hits to die" is an average, with full life at the start.

| Hero level | Kill time with skills | Hit before defences, of life | Hits to die: Warrior / Ranger / Mage | Kills to level |
| --- | --- | --- | --- | --- |
| 25 (5 under) | 3.2 s | 11.6% | 13.1 / 11.1 / 10.6 | 115 |
| 30 (on level) | 2.5 s | 9.3% | 17.2 / 14.5 / 13.1 | 140 |
| 35 (5 over) | 1.9 s | 7.4% | 22.9 / 19.2 / 16.3 | 243 |

- **5 under is hard but fair.** Fights take about a quarter longer and you die in about a fifth fewer hits. You level a little faster.
- **5 over is comfortable.** Fights are about a fifth shorter and you survive 24 to 33% more hits. Each level needs about 75% more kills, so it pays to move on.
- **Most of this gap is gear and skills**, not the level number. Levelling without new gear helps much less.

Kill time is the Warrior's (0.85 s swing). The Mage column counts one full barrier with no refill.

## Mob life and damage

Mob life = 80 x 1.04^(level - 1) x (1 + 6.15% per level from 1 to 23, then + 1.94% per level to 60). Mob hit = 10 x 1.04^(level - 1) x (1 + 0.8% per level after 1). The extra slopes match the power heroes gain from gear, crit, speed and skills. Life climbs faster until level 23, because that is when gear slots and the skill trees (#152) fill in. Until 28 December 2026 it was 5% to level 30 and 2% after. The average hero worked out from real gear is strongest for his level around 15 to 23, so mobs there got 7 to 8% more life. On 2 January 2027 the early slope rose from 5.8% to 6.15%, because the axe lands sooner and the act 2 Warrior stood on his kill time floor ([doc 04](04-balance-targets.md), risk 11); the late slope fell from 2.15% to 1.94%, so level 60 stays at 2,485. Against the line of before 28 December that is 9 to 12% more life from level 15 to 23, and within 2% from level 30 on.

**Normal rank, life / damage per hit:**

| Role | Level 1 | Level 15 | Level 30 | Level 45 | Level 60 |
| --- | --- | --- | --- | --- | --- |
| Swarmer | 32 / 5.0 | 103 / 9.6 | 248 / 19.2 | 500 / 38.0 | 994 / 74.4 |
| Chaser | 80 / 10.0 | 258 / 19.3 | 621 / 38.4 | 1,249 / 75.9 | 2,485 / 148.9 |
| Ranged | 64 / 8.0 | 206 / 15.4 | 497 / 30.7 | 999 / 60.7 | 1,988 / 119.1 |
| Bruiser | 200 / 20.0 | 645 / 38.5 | 1,552 / 76.8 | 3,123 / 151.9 | 6,212 / 297.8 |
| Boss | 2,000 / 25.0 | 6,445 / 48.1 | 15,523 / 96.1 | 31,226 / 189.8 | 62,122 / 372.2 |

**Rank multiplies that:** magic x2 life and x1.15 damage; rare x5 life and x1.35 damage. **Example:** a level 30 rare chaser has 620.9 x 5 = 3,105 life and hits for 38.4 x 1.35 = 51.9. (Table values are rounded; the maths is not.)

## Telegraph check

M's rule (#6): any attack over 15% of hero life must be telegraphed. "Base life" is a hero with no Stamina gear: 10 reference hits. Each cell is the hit before defences, as a share of base life. **Bold is over 15%.**

| Role, rank | Level 1 | Level 15 | Level 30 | Level 45 | Level 60 | Telegraph from level |
| --- | --- | --- | --- | --- | --- | --- |
| Swarmer, normal | 5.0% | 5.6% | 6.2% | 6.8% | 7.4% | never |
| Swarmer, magic | 5.8% | 6.4% | 7.1% | 7.8% | 8.5% | never |
| Swarmer, rare | 6.8% | 7.5% | 8.3% | 9.1% | 9.9% | never |
| Chaser, normal | 10.0% | 11.1% | 12.3% | 13.5% | 14.7% | 64 |
| Chaser, magic | 11.5% | 12.8% | 14.2% | **15.5%** | **16.9%** | 40 |
| Chaser, rare | 13.5% | **15.0%** | **16.6%** | **18.3%** | **19.9%** | 15 |
| Ranged, normal | 8.0% | 8.9% | 9.9% | 10.8% | 11.8% | never |
| Ranged, magic | 9.2% | 10.2% | 11.3% | 12.4% | 13.5% | 80 |
| Ranged, rare | 10.8% | 12.0% | 13.3% | 14.6% | **15.9%** | 50 |
| Bruiser, normal | **20.0%** | **22.2%** | **24.6%** | **27.0%** | **29.4%** | 1 |
| Bruiser, magic | **23.0%** | **25.6%** | **28.3%** | **31.1%** | **33.9%** | 1 |
| Bruiser, rare | **27.0%** | **30.0%** | **33.3%** | **36.5%** | **39.7%** | 1 |
| Boss | **25.0%** | **27.8%** | **30.8%** | **33.8%** | **36.8%** | 1 |

**In short:** in the story, every bruiser and boss hit needs a warning. So do rare chasers from level 15, magic chasers from 40 and rare ranged mobs from 50. Swarmers and all normal chasers and ranged mobs never do.

**Damage over time counts too.** The check adds everything a Bleed, Ignite or Wither from that hit would deal to a moving hero. A mob's effects are a quarter as strong as a hero's (doc 02). A level 1 chaser with Ignite reaches 12.0%, which is fine. A level 60 chaser with Bleed reaches 19.1%, so it needs a warning.

**Why this needed a decision.** M's earlier rule said heavy telegraphed attacks ignore Dodge (#22). If every attack in bold did so, magic and rare chasers would slip past the Ranger's main defence in the later acts.

**Decided by M, 2026-12-26:** the two ideas are separate (also in doc 01). Everything over the line shows a warning, but only attacks tagged "heavy" ignore Dodge: bruiser slams and boss heavies.

## Edge cases

- **Hero far under level:** nothing stops you from entering. PROPOSED: the map shows the zone level in red when it is more than 5 above yours.
- **Level up mid-fight:** maximum life rises, and current life rises by the same amount. It is not a full heal.
- **Level up mid-swing:** the hit uses the numbers from when it lands.
- **A boss killed 9 levels over** still pays 10%.
- **Summoned mobs** pay no XP (PROPOSED), so a summoner cannot be farmed.

## Acceptance criteria

1. A test sums the curve to level 60 and gets 7,720 kills, or 9 to 11 hours at 13 a minute.
2. A level 30 hero gets 56.9 XP from a level 23 rare, within 0.1.
3. Entering a level 10 zone at hero levels 5, 10 and 60 gives mobs with the same life and damage.
4. Total skill points equal hero level minus 1, at every level.
5. Every mob life and damage cell above matches the JSON, within rounding.
6. Every attack over the 15% line shows its warning before it lands.
7. PROPOSED playtest: a hero 5 under finishes a zone with effort; a hero 5 over is never bored for more than one zone.

## What this changes in other specs

- **#6 (mobs):** life, damage and telegraphs come from here.
- **0005:** its note that mob life should grow at 4% a level is replaced by the steeper curve. Its "about 2,000 kills an act" fits Acts 2 to 4; Act 1 needs 1,420.
- **0001 decisions:** 59 points at level 60 and 99 at level 100 are unchanged.

## Out of scope

The zone list and each zone's exact level (World & Levels), endgame from 60 to 100, spawn counts, quest XP, boss attack patterns, and support, ambusher and elite roles from the bestiary, which have no numbers yet.
