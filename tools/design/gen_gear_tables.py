#!/usr/bin/env python3
"""Generate Emberfall gear base and modifier tables (spec 0005).

Writes data/items/gear_bases.json, gear_mods.json and gold.json and prints
the markdown tables used in docs/design/specs/0005-gear-levels-and-stat-ranges.md.
Change the curves here, re-run, and commit all outputs together.

Usage: python3 tools/design/gen_gear_tables.py
"""

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# --- Reference curves -------------------------------------------------------
# Reference hit of an on-level normal mob. A placeholder until the mob spec
# owns it; gear numbers are tuned against it so they stay meaningful.
GROWTH = 1.04


def mob_hit(level: float) -> float:
    return 10.0 * GROWTH ** (level - 1)


# Ten level bands of ten levels. Story ends near level 60 (bands 1-6).
BANDS = list(range(1, 11))


def band_drop_level(band: int) -> int:
    return 10 * (band - 1) + 1


def band_ref_level(band: int) -> int:
    # Base values are fixed per base and tuned for the middle of its band.
    return band_drop_level(band) + 4


# --- Armour -----------------------------------------------------------------
# A full kit (helm, body, gloves, boots) of on-band bases, with no mods, gives:
#   Plate:     Armor rating = 4.0 x mob hit  -> ~40% less physical damage
#   Leather:   Dodge rating = 2.5 x mob hit  -> ~30% chance to avoid a hit
#   Cloth: Mana Barrier  = 3.0 x mob hit  -> absorbs ~3 hits, then recharges
KIT_FACTOR = {"plate": 4.0, "leather": 2.5, "runecloth": 3.0}
SLOT_SHARE = {"head": 0.22, "chest": 0.40, "gloves": 0.19, "boots": 0.19}
# Hybrids (M, 2026-12-19): less of each defence than a pure base, but most of
# one. The main material gives 70% of its pure value, the second gives 40%.
HYBRID_MAIN_SHARE = 0.70
HYBRID_MINOR_SHARE = 0.40
MATERIAL_WORDS = {
    "plate": ["Rusted", "Riveted", "Ring", "Scale", "Gallowglass",
              "Barrow-Iron", "Black Iron", "Oathbound", "Cairnforged", "Kingshold"],
    "leather": ["Salt-Stiff", "Sealskin", "Tanned", "Boiled", "Kern",
                "Bog-Cured", "Wolfhide", "Briar-Hide", "Stag-Hide", "Dusk-Hide"],
    "runecloth": ["Sackcloth", "Wool", "Linen", "Ogham-Stitched", "Solasi",
                  "Saffron", "Rime-Woven", "Ember-Woven", "Star-Woven", "Dawn-Woven"],
}
PIECES = {
    "plate": {"head": "Coif", "chest": "Hauberk", "gloves": "Gauntlets", "boots": "Greaves"},
    "leather": {"head": "Hood", "chest": "Jerkin", "gloves": "Bracers", "boots": "Boots"},
    "runecloth": {"head": "Cowl", "chest": "Robe", "gloves": "Wraps", "boots": "Brogues"},
}
HYBRIDS = {
    # id: (main material, second material, pieces). Band words come from band 2.
    "plate_leather": ("plate", "leather",
                      {"head": "Kettle Hat", "chest": "Brigandine", "gloves": "Mitts", "boots": "Buskins"}),
    "plate_runecloth": ("plate", "runecloth",
                        {"head": "Ember-Lit Helm", "chest": "Ember-Lit Mail", "gloves": "Ember-Lit Gloves", "boots": "Ember-Lit Boots"}),
    "leather_plate": ("leather", "plate",
                      {"head": "Splinted Hood", "chest": "Splinted Jerkin", "gloves": "Splinted Bracers", "boots": "Splinted Boots"}),
    "leather_runecloth": ("leather", "runecloth",
                          {"head": "Hooded Mantle", "chest": "Waxed Coat", "gloves": "Waxed Gloves", "boots": "Waxed Shoes"}),
    "runecloth_plate": ("runecloth", "plate",
                        {"head": "Mailed Cowl", "chest": "Mailed Robe", "gloves": "Mailed Wraps", "boots": "Mailed Brogues"}),
    "runecloth_leather": ("runecloth", "leather",
                          {"head": "Hide-Lined Cowl", "chest": "Hide-Lined Robe", "gloves": "Hide-Lined Wraps", "boots": "Hide-Lined Brogues"}),
}
HYBRID_WORDS = ["", "Patched", "Sturdy", "Quilted", "Felted", "Bound",
                "Gilded", "Knotwork", "Clan", "Princely"]
DEF_KEY = {"plate": "armor", "leather": "dodge", "runecloth": "mana_barrier"}
ATTR_TAG = {"plate": "strength", "leather": "agility", "runecloth": "intellect"}


def armour_value(material: str, slot: str, band: int) -> int:
    kit = KIT_FACTOR[material] * mob_hit(band_ref_level(band))
    return max(1, round(kit * SLOT_SHARE[slot]))


# --- Weapons ----------------------------------------------------------------
# Average hit per base at band 1 (band 1 axe/bow/staff match spec 0002).
# Each band multiplies by GROWTH^(drop level - 1). Timing is NOT stored here:
# each weapon names the AttackData resource that owns windup and recovery
# (spec 0002, PLACEHOLDER #67), so there is one source of attack time.
WEAPONS = {
    "two_hand_axe": {"class": "warrior", "avg": 18.0, "spread": 0.18, "attack_data": "warrior_axe_basic",
                     "crit": 5.0, "implicit": "stagger_chance",
                     "words": ["Rusted", "Ash-Hafted", "Iron", "Long", "Gallowglass",
                               "Barrow-Iron", "Black Iron", "Oathbound", "Cairnforged", "Kingshold"],
                     "piece": "Sparth"},
    "one_hand_axe": {"class": "warrior", "avg": 11.0, "spread": 0.18, "attack_data": "warrior_hand_axe_basic",
                     "crit": 5.0, "implicit": "stagger_chance",
                     "words": ["Rusted", "Woodcutter's", "Iron", "Bearded", "Gallowglass",
                               "Barrow", "Black Iron", "Oathbound", "Cairnforged", "Kingshold"],
                     "piece": "Hand Axe",
                     # Story (#91): band 2 and 4 names are whole names, not word + piece.
                     "names": {2: "Woodcutter's Axe", 4: "Bearded Axe"}},
    "shield": {"class": "warrior", "avg": 0.0, "spread": 0.0, "crit": 0.0,
               "implicit": "block_chance",
               "words": ["Rotted", "Hide", "Iron-Rimmed", "Studded", "Gallowglass",
                         "Barrow", "Black Iron", "Oathbound", "Cairnforged", "Kingshold"],
               "piece": "Targe"},
    "bow": {"class": "ranger", "avg": 13.0, "spread": 0.15, "attack_data": "ranger_bow_basic", "crit": 6.0,
            "implicit": "projectile_speed",
            "words": ["Wrack-Wood", "Ash", "Elm", "Yew", "Kern",
                      "Holly", "Heartwood", "Briar", "Horn-Nocked", "Dusk"],
            "piece": "Bow"},
    "dagger": {"class": "ranger", "avg": 6.0, "spread": 0.25, "attack_data": "ranger_skean_basic", "crit": 7.5,
               "implicit": "crit_chance",
               "words": ["Rusted", "Bone", "Iron", "Kern", "Barbed",
                         "Bog-Iron", "Black", "Briar", "Staghorn", "Dusk"],
               "piece": "Skean"},
    "staff": {"class": "mage", "avg": 12.0, "spread": 0.15, "attack_data": "mage_staff_basic", "crit": 5.0,
              "implicit": "spell_damage",
              "words": ["Driftwood", "Ash", "Rowan", "Ogham", "Solasi",
                        "Saffron", "Rime", "Ember", "Star", "Dawn"],
              "piece": "Staff"},
    "wand": {"class": "mage", "avg": 7.0, "spread": 0.15, "attack_data": "mage_wand_basic", "crit": 6.0,
             "implicit": "cast_speed",
             "words": ["Driftwood", "Ash", "Rowan", "Ogham", "Solasi",
                       "Saffron", "Rime", "Ember", "Star", "Dawn"],
             "piece": "Wand"},
    "focus": {"class": "mage", "avg": 0.0, "spread": 0.0, "crit": 0.0,
              "implicit": "mana_barrier",
              "words": ["Tallow", "Horn", "Bronze", "Ogham", "Solasi",
                        "Saffron", "Rime", "Ember", "Star", "Dawn"],
              "piece": "Lantern"},
}


def weapon_damage(kind: str, band: int) -> tuple[int, int]:
    w = WEAPONS[kind]
    avg = w["avg"] * GROWTH ** (band_drop_level(band) - 1)
    return max(1, round(avg * (1 - w["spread"]))), max(1, round(avg * (1 + w["spread"])))


# Spell damage on staffs, lanterns and in the mod, as a share of the first draft's numbers. Half keeps the Mage level
# with the other classes (#155, PROPOSED). 1.0 brings the old numbers back: run this script, then the balance scripts.
SPELL_DAMAGE_SHARE = 0.5


def spell_damage(first_draft: float) -> int:
    return int(first_draft * SPELL_DAMAGE_SHARE + 0.5)


def weapon_implicit(kind: str, band: int) -> dict:
    imp = WEAPONS[kind]["implicit"]
    if imp == "block_chance":
        return {"block_chance": 20 + band}  # Block only, no Armor (M, 2026-12-26)
    if imp == "mana_barrier":
        return {"mana_barrier": armour_value("runecloth", "chest", band), "spell_damage_pct": spell_damage(5 + 2 * band)}
    if imp == "spell_damage":
        return {"spell_damage_pct": spell_damage(10 + 4 * band)}
    if imp == "cast_speed":
        return {"cast_speed_pct": 4 + band}
    if imp == "crit_chance":
        return {"crit_chance": 2 + (band > 4) + (band > 7)}  # points; hits with that skean only
    if imp == "projectile_speed":
        return {"projectile_speed_pct": 10 + 2 * band}
    if imp == "stagger_chance":
        return {"stagger_pct": 10 + band}
    raise ValueError(imp)


# --- Jewellery and belts (not banded; a few bases with set implicits) -------
JEWELLERY = [
    # Gem rings (M, 2026-12-19): one tier only, the gem names the resistance
    # and its colour matches the damage type's colour in combat.
    {"id": "ruby_ring", "slot": "ring", "name": "Ruby Ring", "drop_level": 1, "gem_colour": "red", "implicit": {"fire_res": [20, 30]}},
    {"id": "sapphire_ring", "slot": "ring", "name": "Sapphire Ring", "drop_level": 1, "gem_colour": "blue", "implicit": {"frost_res": [20, 30]}},
    {"id": "topaz_ring", "slot": "ring", "name": "Topaz Ring", "drop_level": 1, "gem_colour": "yellow", "implicit": {"lightning_res": [20, 30]}},
    {"id": "amethyst_ring", "slot": "ring", "name": "Amethyst Ring", "drop_level": 25, "gem_colour": "purple", "implicit": {"chaos_res": [17, 23]}},
    {"id": "diamond_ring", "slot": "ring", "name": "Diamond Ring", "drop_level": 45, "gem_colour": "white", "implicit": {"all_res": [8, 12]}},
    {"id": "cord_torc", "slot": "amulet", "name": "Cord Torc", "drop_level": 1, "implicit": {"stamina": [3, 6]}},
    {"id": "iron_torc", "slot": "amulet", "name": "Iron Torc", "drop_level": 5, "implicit": {"strength": [8, 12]}},
    {"id": "antler_torc", "slot": "amulet", "name": "Antler Torc", "drop_level": 5, "implicit": {"agility": [8, 12]}},
    {"id": "ogham_torc", "slot": "amulet", "name": "Ogham Torc", "drop_level": 5, "implicit": {"intellect": [8, 12]}},
    {"id": "gold_torc", "slot": "amulet", "name": "Gold Torc", "drop_level": 40, "implicit": {"all_attributes": [6, 10]}},
    {"id": "rope_belt", "slot": "belt", "name": "Rope Belt", "drop_level": 1, "implicit": {"stamina": [4, 8]}},
    {"id": "hide_belt", "slot": "belt", "name": "Hide Belt", "drop_level": 10, "implicit": {"armor_pct": [8, 12]}},
    {"id": "chain_belt", "slot": "belt", "name": "Chain Belt", "drop_level": 25, "implicit": {"mana_barrier": [10, 20]}},
    {"id": "studded_belt", "slot": "belt", "name": "Studded Belt", "drop_level": 35, "implicit": {"life_regen_pct": [0.2, 0.3]}},
]

# --- Modifiers ----------------------------------------------------------------
# Tier N unlocks at TIER_ILVL[N-1]. Tier 1 is the weakest. Tiers 1-7 drop in
# the story (to ~level 60); tiers 8-10 are for the endgame.
TIER_ILVL = [1, 8, 16, 25, 35, 45, 55, 65, 75, 85]
TIER_WEIGHT_DECAY = 0.8  # each higher tier is 20% rarer than the one below

ARMOUR = ["head", "chest", "gloves", "boots"]
WEAPON_SLOTS = ["two_hand_axe", "one_hand_axe", "bow", "dagger", "staff", "wand"]
ALL_ARMOUR = ARMOUR + ["shield", "focus"]
JEWEL = ["ring", "amulet", "belt"]

# id, type, label (# is the number), slots, first-tier (lo, hi), top-tier (lo, hi),
# first tier, last tier, class tag (None = any), note.
MODS = [
    # Prefixes: raw power and defence.
    ("added_physical", "prefix", "Adds # Physical damage", ["two_hand_axe", "one_hand_axe", "bow", "dagger"] + ["ring", "gloves"], (2, 4), (68, 80), 1, 10, None,
     "Two-hand axe value. Bow x0.75, one-hand and dagger x0.6, ring and gloves x0.25."),
    ("added_fire", "prefix", "Adds # Fire damage", WEAPON_SLOTS + ["ring", "gloves"], (2, 4), (64, 76), 1, 10, None, "Same scaling as Physical."),
    ("added_frost", "prefix", "Adds # Frost damage", WEAPON_SLOTS + ["ring", "gloves"], (2, 4), (60, 72), 1, 10, None, "Same scaling as Physical."),
    ("added_lightning", "prefix", "Adds # Lightning damage", WEAPON_SLOTS + ["ring", "gloves"], (1, 6), (20, 120), 1, 10, None, "Wide roll: lightning is swingy."),
    ("added_chaos", "prefix", "Adds # Chaos damage", ["bow", "dagger", "ring"], (5, 9), (58, 70), 4, 10, "ranger", "Saboteur only; from item level 25."),
    ("weapon_damage_pct", "prefix", "#% increased Damage (this weapon)", WEAPON_SLOTS, (10, 19), (150, 164), 1, 10, None, "Local: multiplies the weapon's own damage."),
    ("spell_damage_pct", "prefix", "#% increased Spell Damage", ["staff", "wand", "focus", "amulet"],
     (spell_damage(8), spell_damage(12)), (spell_damage(90), spell_damage(99)), 1, 10, "mage", "Staff doubles these values (two hands)."),
    ("stamina", "prefix", "+# Stamina", ALL_ARMOUR + JEWEL, (2, 4), (24, 27), 1, 10, None, "1 Stamina = 5 life (Health component). Chest and shield get +1 tier on top."),
    ("armor_flat", "prefix", "+# Armor", ["head", "chest", "gloves", "boots", "belt"], (3, 8), (190, 230), 1, 10, None, "Rolls on Plate and hybrids with Plate only."),
    ("dodge_flat", "prefix", "+# Dodge rating", ["head", "chest", "gloves", "boots", "belt"], (2, 5), (120, 145), 1, 10, None, "Rolls on Leather and hybrids with Leather only."),
    ("mana_barrier_flat", "prefix", "+# Mana Barrier", ["head", "chest", "gloves", "boots", "focus", "belt"], (2, 6), (140, 170), 1, 10, None, "Rolls on Cloth, focus and hybrids with Cloth only."),
    ("defence_pct", "prefix", "#% increased Armor / Dodge / Mana Barrier (this item)", ARMOUR + ["focus"], (15, 26), (101, 110), 1, 8, None, "Local: boosts the base's own defence. Not on the targe, which has none."),
    ("skill_level", "prefix", "+# to Level of all [Tree] Skills", ["two_hand_axe", "one_hand_axe", "shield", "bow", "dagger", "staff", "wand", "focus", "amulet"], (1, 1), (2, 2), 6, 9, None,
     "Tree is one of your class's three trees. +1 from item level 45, +2 from 75. Amulet: rare only."),
    # Suffixes: attributes, resistances, utility.
    ("strength", "suffix", "+# Strength", ALL_ARMOUR + WEAPON_SLOTS + JEWEL, (3, 7), (51, 55), 1, 10, None, "Triple weight on Plate and Warrior weapons."),
    ("agility", "suffix", "+# Agility", ALL_ARMOUR + WEAPON_SLOTS + JEWEL, (3, 7), (51, 55), 1, 10, None, "Triple weight on Leather and Ranger weapons."),
    ("intellect", "suffix", "+# Intellect", ALL_ARMOUR + WEAPON_SLOTS + JEWEL, (3, 7), (51, 55), 1, 10, None, "Triple weight on Cloth and Mage weapons."),
    ("fire_res", "suffix", "+#% Fire Resistance", ALL_ARMOUR + JEWEL, (6, 11), (46, 48), 2, 9, None, "From item level 8; resistances start to matter in Act 2."),
    ("frost_res", "suffix", "+#% Frost Resistance", ALL_ARMOUR + JEWEL, (6, 11), (46, 48), 2, 9, None, "As Fire."),
    ("lightning_res", "suffix", "+#% Lightning Resistance", ALL_ARMOUR + JEWEL, (6, 11), (46, 48), 2, 9, None, "As Fire."),
    ("chaos_res", "suffix", "+#% Chaos Resistance", ALL_ARMOUR + JEWEL, (5, 10), (31, 35), 4, 9, None, "From item level 25 (late-act enemies use Chaos)."),
    ("crit_chance", "suffix", "+#% to Critical Strike Chance", WEAPON_SLOTS + ["amulet", "head"], (2, 3), (11, 11), 1, 8, None,
     "Points, added to the weapon's 5 to 7.5%. Local on weapons, global on amulet and head."),
    ("crit_damage", "suffix", "+#% Critical Strike Damage", WEAPON_SLOTS + ["amulet", "gloves"], (28, 30), (47, 50), 2, 8, None, "Adds to the 150% base."),
    ("attack_speed_pct", "suffix", "#% increased Attack Speed", ["two_hand_axe", "one_hand_axe", "bow", "dagger", "gloves", "ring"], (5, 7), (25, 27), 1, 8, None, "Local on weapons. Gloves and rings max tier 5."),
    ("cast_speed_pct", "suffix", "#% increased Cast Speed", ["staff", "wand", "focus", "amulet", "ring"], (5, 8), (26, 28), 1, 8, "mage", "Staff +1 tier."),
    ("move_speed_pct", "suffix", "#% increased Movement Speed", ["boots"], (10, 10), (25, 25), 1, 4, None,
     "Boots only. 10 / 15 / 20 / 25%. Total cap +50% (spec 0001)."),
    ("life_regen_pct", "suffix", "Regenerate #% of Life per second", ["head", "chest", "belt", "amulet", "ring"], (0.12, 0.15), (0.28, 0.32), 1, 9, None,
     "Main healing source: no potions (M). Adds to the 1% every hero has; the tooltip also shows it in Life."),
    ("life_on_hit_pct", "suffix", "Heal #% of Life when an attack hits", WEAPON_SLOTS + ["gloves", "ring"], (0.12, 0.14), (0.21, 0.23), 2, 8, None,
     "Once per attack that hits anything, however many enemies or times it hits. The tooltip also shows it in Life."),
    ("dot_damage_pct", "suffix", "#% increased Damage over Time", WEAPON_SLOTS + ["gloves", "amulet"], (8, 12), (50, 54), 2, 9, None, "Bleed, Ignite, Wither, traps."),
    ("cooldown_recovery_pct", "suffix", "#% faster Cooldown Recovery", ["head", "amulet", "focus", "shield"], (4, 6), (16, 18), 3, 8, None,
     "No mana: cooldowns are the limit, so this is kept small. Total cap 40%."),
    ("block_chance", "suffix", "+#% Chance to Block", ["shield"], (2, 3), (9, 10), 2, 8, "warrior", "On top of the targe's base block."),
    ("mana_barrier_recharge_pct", "suffix", "#% faster Mana Barrier recharge", ["head", "chest", "focus", "amulet"], (10, 15), (45, 50), 2, 8, None, "Cloth and focus only."),
    ("item_rarity_pct", "suffix", "#% increased Item Rarity", ["head", "boots", "gloves", "ring", "amulet"], (6, 10), (24, 28), 3, 8, None, "Raises the magic/rare/unique share of drops."),
    # Class signature mods: weapons and off-hands only (class-locked items).
    ("momentum", "suffix", "Momentum lasts #% longer", ["two_hand_axe", "one_hand_axe", "shield"], (10, 15), (45, 50), 3, 9, "warrior", "Warrior signature mechanic."),
    ("steady_aim", "suffix", "Steady Aim builds #% faster", ["bow", "dagger"], (10, 15), (45, 50), 3, 9, "ranger", "Ranger signature mechanic."),
    ("reaction_damage_pct", "suffix", "#% increased Shatter and Overload Damage", ["staff", "wand", "focus"], (12, 18), (60, 70), 3, 9, "mage", "Mage elemental reactions."),
]


# Hand-set tiers where interpolation would be wrong: {mod id: {tier: (min, max)}}.
FIXED_TIERS = {
    "skill_level": {6: (1, 1), 9: (2, 2)},
    # A full set of 3 + 3 crit rolls is worth a full set of speed and attribute rolls (skill_sim.py checks it).
    "crit_chance": {1: (2, 3), 2: (4, 4), 3: (5, 5), 4: (6, 6), 5: (7, 7), 6: (8, 8), 7: (9, 10), 8: (11, 11)},
    "crit_damage": {2: (28, 30), 3: (31, 33), 4: (34, 37), 5: (38, 40), 6: (41, 43), 7: (44, 46), 8: (47, 50)},
    # Nearly flat on purpose: it is a share of Life, so it must not grow with the numbers (#324).
    "life_regen_pct": {1: (0.12, 0.15), 3: (0.16, 0.19), 5: (0.20, 0.23), 7: (0.24, 0.27), 9: (0.28, 0.32)},
    # A share of Life, once per attack: a hit on five enemies or a six-hit spin heals once (#335).
    "life_on_hit_pct": {2: (0.12, 0.14), 4: (0.15, 0.17), 6: (0.18, 0.20), 8: (0.21, 0.23)},
    "move_speed_pct": {1: (10, 10), 3: (15, 15), 5: (20, 20), 7: (25, 25)},
}


# --- Gold (M, 2026-12-20) ----------------------------------------------------
# Linear, not exponential: scarce at the start, steadily more common.
# Both the chance a normal mob drops gold and the size of the pile rise by a
# fixed amount per level. Magic, rare and boss mobs multiply the pile.
GOLD_CHANCE_L1 = 0.10        # 10% of normal mobs drop gold at level 1
GOLD_CHANCE_PER_LEVEL = 0.005  # +0.5 points per level -> 39.5% at 60
GOLD_CHANCE_CAP = 0.50
GOLD_PILE_L1 = 2.0           # average pile at level 1 (rolls 50%-150%)
GOLD_PILE_PER_LEVEL = 0.5    # +0.5 gold per level -> 31.5 at 60
GOLD_PILE_MULT = {"normal": 1.0, "magic": 1.5, "rare": 2.5, "boss": 4.0}
GOLD_GUARANTEED = ["rare", "boss"]  # always drop gold
KILLS_PER_ACT = 2000         # rough estimate for the act budget column
ACT_LEVELS = {1: (1, 15), 2: (15, 30), 3: (30, 45), 4: (45, 60)}


def gold_chance(level: int) -> float:
    return min(GOLD_CHANCE_CAP, GOLD_CHANCE_L1 + GOLD_CHANCE_PER_LEVEL * (level - 1))


def gold_pile(level: int) -> float:
    return GOLD_PILE_L1 + GOLD_PILE_PER_LEVEL * (level - 1)


def build_gold():
    levels = [{"level": lv, "chance": round(gold_chance(lv), 3), "pile_avg": gold_pile(lv),
               "pile_min": max(1, round(gold_pile(lv) * 0.5)), "pile_max": round(gold_pile(lv) * 1.5)}
              for lv in range(1, 101)]
    return {"chance_cap": GOLD_CHANCE_CAP, "pile_multipliers": GOLD_PILE_MULT,
            "guaranteed": GOLD_GUARANTEED, "levels": levels}


def md_gold_table():
    lines = ["| Level | Chance per normal mob | Pile (min-max) | Gold per normal kill (avg) |",
             "| --- | --- | --- | --- |"]
    for lv in [1, 10, 20, 30, 40, 50, 60, 80, 100]:
        pile = gold_pile(lv)
        lines.append(f"| {lv} | {gold_chance(lv) * 100:.1f}% | {max(1, round(pile * 0.5))}-{round(pile * 1.5)} | {gold_chance(lv) * pile:.1f} |")
    lines += ["", "| Act | Levels | Gold per normal kill | Rough gold for the act (~2,000 kills) |", "| --- | --- | --- | --- |"]
    for act, (a, b) in ACT_LEVELS.items():
        per = sum(gold_chance(lv) * gold_pile(lv) for lv in range(a, b + 1)) / (b - a + 1)
        lines.append(f"| {act} | {a}-{b} | {per:.1f} | {round(per * KILLS_PER_ACT, -2):,.0f} |")
    return "\n".join(lines)


def tier_ranges(t1, t10, first, last, fixed=None):
    """Geometric interpolation from the first-tier to the top-tier values,
    rounded, with no overlap between neighbouring tiers."""
    if fixed:
        return [{"tier": t, "item_level": TIER_ILVL[t - 1], "min": lo, "max": hi,
                 "weight": round(1000 * TIER_WEIGHT_DECAY ** (t - 1))} for t, (lo, hi) in fixed.items()]
    out = []
    prev_hi = None
    for tier in range(first, last + 1):
        f = (tier - first) / max(1, last - first)
        lo = t1[0] * (t10[0] / t1[0]) ** f if t1[0] > 0 else 0
        hi = t1[1] * (t10[1] / t1[1]) ** f if t1[1] > 0 else 0
        lo, hi = round(lo), round(hi)
        if prev_hi is not None and lo <= prev_hi and t1 != t10:
            lo = prev_hi + 1
        hi = max(hi, lo)
        out.append({"tier": tier, "item_level": TIER_ILVL[tier - 1], "min": lo, "max": hi,
                    "weight": round(1000 * TIER_WEIGHT_DECAY ** (tier - 1))})
        prev_hi = hi
    return out


def build_bases():
    bases = []
    for mat in ["plate", "leather", "runecloth"]:
        for band in BANDS:
            for slot in ARMOUR:
                bases.append({
                    "id": f"{mat}_{slot}_b{band}", "slot": slot, "material": mat, "band": band,
                    "name": f"{MATERIAL_WORDS[mat][band - 1]} {PIECES[mat][slot]}",
                    "drop_level": band_drop_level(band), "level_req": band_drop_level(band),
                    "attribute_tag": ATTR_TAG[mat],
                    "implicit": {DEF_KEY[mat]: armour_value(mat, slot, band)},
                })
    for hid, (a, b, pieces) in HYBRIDS.items():
        for band in BANDS[1:]:
            for slot in ARMOUR:
                bases.append({
                    "id": f"{hid}_{slot}_b{band}", "slot": slot, "material": hid, "main_material": a, "band": band,
                    "name": f"{HYBRID_WORDS[band - 1]} {pieces[slot]}",
                    "drop_level": band_drop_level(band), "level_req": band_drop_level(band),
                    "attribute_tag": [ATTR_TAG[a], ATTR_TAG[b]],
                    "implicit": {DEF_KEY[a]: round(armour_value(a, slot, band) * HYBRID_MAIN_SHARE),
                                 DEF_KEY[b]: round(armour_value(b, slot, band) * HYBRID_MINOR_SHARE)},
                })
    for kind, w in WEAPONS.items():
        for band in BANDS:
            entry = {
                "id": f"{kind}_b{band}", "slot": kind, "class": w["class"], "band": band,
                "name": w.get("names", {}).get(band, f"{w['words'][band - 1]} {w['piece']}"),
                "drop_level": band_drop_level(band), "level_req": band_drop_level(band),
                "implicit": weapon_implicit(kind, band),
            }
            if w["avg"] > 0:
                lo, hi = weapon_damage(kind, band)
                entry.update({"damage": [lo, hi], "base_crit_pct": w["crit"],
                              "attack_data": f"res://data/skills/{w['attack_data']}.tres",
                              "damage_type": "physical"})
            bases.append(entry)
    for j in JEWELLERY:
        bases.append(dict(j, level_req=j["drop_level"]))
    return bases


def build_mods():
    mods = []
    for (mid, mtype, label, slots, t1, t10, first, last, cls, note) in MODS:
        mods.append({"id": mid, "type": mtype, "label": label, "slots": slots, "class": cls,
                     "note": note, "tiers": tier_ranges(t1, t10, first, last, FIXED_TIERS.get(mid))})
    return mods


def md_armour_table(bases):
    lines = ["| Band | Drop level | Plate (Armor) | Leather (Dodge rating) | Cloth (Mana Barrier) | Ref. mob hit |",
             "| --- | --- | --- | --- | --- | --- |"]
    by = {(b["material"], b["slot"], b["band"]): b for b in bases if "material" in b}
    for band in BANDS:
        cells = []
        for mat in ["plate", "leather", "runecloth"]:
            body = by[(mat, "chest", band)]
            vals = " / ".join(str(by[(mat, s, band)]["implicit"][DEF_KEY[mat]]) for s in ["chest", "head", "gloves", "boots"])
            cells.append(f"{body['name']}: {vals}")
        lines.append(f"| {band} | {band_drop_level(band)} | " + " | ".join(cells) + f" | {round(mob_hit(band_ref_level(band)))} |")
    return "\n".join(lines)


def md_weapon_table(bases):
    kinds = [k for k, w in WEAPONS.items() if w["avg"] > 0]
    head = "| Band | " + " | ".join(WEAPONS[k]["piece"] for k in kinds) + " |"
    lines = [head, "| --- |" + " --- |" * len(kinds)]
    by = {(b["slot"], b["band"]): b for b in bases if "band" in b}
    for band in BANDS:
        cells = []
        for k in kinds:
            b = by[(k, band)]
            cells.append(f"{b['name']} {b['damage'][0]}-{b['damage'][1]}")
        lines.append(f"| {band} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


# --- Balance checks (printed into spec 0005 "Balance") -------------------------
# A "good rare" piece rolls the highest mod tier its item level allows, at the
# middle of that tier's range. Local % defence applies to the base plus the
# item's flat defence (PoE-style local mods). Each main attribute point gives
# +2 of the material's defence (spec 0005 stats table, PROPOSED in #7).
DEF_FLAT_MOD = {"plate": "armor_flat", "leather": "dodge_flat", "runecloth": "mana_barrier_flat"}
ATTR_MOD = {"plate": "strength", "leather": "agility", "runecloth": "intellect"}
DEF_PER_ATTR = 2
MITIGATION_CAP = 0.90  # Armor and Dodge: 90% x R / (R + 5 x hit), #22
MITIGATION_K = 5.0
HERO_HITS_AT_LEVEL = 10  # PROPOSED (#7): base life = 10 on-level mob hits


def top_tier_mid(mods_by_id: dict, mod_id: str, item_level: int) -> float:
    tiers = [t for t in mods_by_id[mod_id]["tiers"] if t["item_level"] <= item_level]
    return (tiers[-1]["min"] + tiers[-1]["max"]) / 2 if tiers else 0.0


def mitigation(rating: float, hit: float) -> float:
    return MITIGATION_CAP * rating / (rating + MITIGATION_K * hit)


def good_rare_kit(bases, mods_by_id, material: str, band: int) -> float:
    ilvl = band_ref_level(band)
    by = {(b["material"], b["slot"], b["band"]): b for b in bases if "material" in b}
    flat = top_tier_mid(mods_by_id, DEF_FLAT_MOD[material], ilvl)
    pct = top_tier_mid(mods_by_id, "defence_pct", ilvl) / 100
    attr = top_tier_mid(mods_by_id, ATTR_MOD[material], ilvl)
    total = 0.0
    for slot in ARMOUR:
        base = by[(material, slot, band)]["implicit"][DEF_KEY[material]]
        total += (base + flat) * (1 + pct) + attr * DEF_PER_ATTR
    return total


def md_kit_table(bases, mods):
    mods_by_id = {m["id"]: m for m in mods}
    lines = ["| Band (ref. level) | Mob hit | Plate: kit Armor, plain / good rare | Leather: kit Dodge, plain / good rare | "
             "Cloth: kit Mana Barrier, plain / good rare |", "| --- | --- | --- | --- | --- |"]
    for band in [1, 3, 6]:
        hit = mob_hit(band_ref_level(band))
        by = {(b["material"], b["slot"], b["band"]): b for b in bases if "material" in b}
        cells = []
        for mat in ["plate", "leather", "runecloth"]:
            plain = sum(by[(mat, s, band)]["implicit"][DEF_KEY[mat]] for s in ARMOUR)
            rare = good_rare_kit(bases, mods_by_id, mat, band)
            if mat == "runecloth":
                cells.append(f"{plain} ({plain / hit:.1f} hits) / {rare:.0f} ({rare / hit:.1f} hits)")
            else:
                cells.append(f"{plain} ({mitigation(plain, hit):.0%}) / {rare:.0f} ({mitigation(rare, hit):.0%})")
        lines.append(f"| {band} ({band_ref_level(band)}) | {hit:.1f} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


def md_growth_table(bases, mods):
    mods_by_id = {m["id"]: m for m in mods}
    by = {(b["slot"], b["band"]): b for b in bases if "band" in b}
    lines = ["| Level | Mob hit | Sparth band base (avg) | Sparth, good rare (avg) | Hero life, no gear (PROPOSED) | "
             "Hits to die, no armour | Hits to die, good rare Plate kit |", "| --- | --- | --- | --- | --- | --- | --- |"]
    for level in [1, 30, 60, 100]:
        hit = mob_hit(level)
        band = min(10, (level - 1) // 10 + 1)
        lo, hi = by[("two_hand_axe", band)]["damage"]
        base_avg = (lo + hi) / 2
        rare_avg = (base_avg + top_tier_mid(mods_by_id, "added_physical", level)) * (
            1 + top_tier_mid(mods_by_id, "weapon_damage_pct", level) / 100)
        life = HERO_HITS_AT_LEVEL * hit
        armor = good_rare_kit(bases, mods_by_id, "plate", band)
        taken = hit * (1 - mitigation(armor, hit))
        lines.append(f"| {level} | {hit:.0f} | {base_avg:.1f} (band {band}) | {rare_avg:.0f} | {life:.0f} | "
                     f"{HERO_HITS_AT_LEVEL} | {life / taken:.1f} |")
    return "\n".join(lines)


def md_mod_table(mods):
    lines = ["| Mod | Type | First tier | T4 (ilvl 25) | T7 (ilvl 55) | Top tier | Note |",
             "| --- | --- | --- | --- | --- | --- | --- |"]
    for m in mods:
        t = {x["tier"]: x for x in m["tiers"]}

        def cell(n):
            if n not in t:
                return "-"
            lo, hi = t[n]["min"], t[n]["max"]
            return str(lo) if lo == hi else f"{lo}-{hi}"
        first, top = m["tiers"][0], m["tiers"][-1]
        lines.append(f"| {m['label']} | {m['type']} | T{first['tier']} (ilvl {first['item_level']}): {cell(first['tier'])} | "
                     f"{cell(4)} | {cell(7)} | T{top['tier']} (ilvl {top['item_level']}): {cell(top['tier'])} | {m['note']} |")
    return "\n".join(lines)


def main():
    bases, mods = build_bases(), build_mods()
    out = ROOT / "data" / "items"
    out.mkdir(parents=True, exist_ok=True)
    meta = {"spec": "docs/design/specs/0005-gear-levels-and-stat-ranges.md",
            "generated_by": "tools/design/gen_gear_tables.py",
            "do_not_edit": "Generated file. Edit tools/design/gen_gear_tables.py, then run "
                           "`python3 tools/design/gen_gear_tables.py` from the repo root and commit all three JSON files."}
    (out / "gear_bases.json").write_text(json.dumps(dict(meta, bases=bases), indent=1) + "\n")
    (out / "gear_mods.json").write_text(json.dumps(dict(meta, tier_item_levels=TIER_ILVL, mods=mods), indent=1) + "\n")
    (out / "gold.json").write_text(json.dumps(dict(meta, **build_gold()), indent=1) + "\n")
    print(f"{len(bases)} bases, {len(mods)} mods\n")
    print(md_armour_table(bases), "\n")
    print(md_weapon_table(bases), "\n")
    print(md_mod_table(mods), "\n")
    print(md_gold_table(), "\n")
    print(md_kit_table(bases, mods), "\n")
    print(md_growth_table(bases, mods))


if __name__ == "__main__":
    main()
