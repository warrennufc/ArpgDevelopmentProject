"""Constants and table reader shared by skill_sim.py and skill_fight.py."""

from pathlib import Path

DOCS = Path(__file__).resolve().parents[2] / "docs" / "design" / "skills"
CLASSES = {"warrior": ("bulwark", "ravager", "warcry"), "ranger": ("hunter", "rogue", "saboteur"),
           "mage": ("fire", "frost", "storm")}
# setup: class, Skill Power factor, basic windup, basic total, share of a basic each pack member takes
SETUP = {
    "sparth": ("warrior", 1.00, 0.40, 0.85, (1, 1, 0.67)), "axe_targe": ("warrior", 1.55, 0.28, 0.60, (1, 1)),
    "bow": ("ranger", 1.20, 0.35, 0.65, (1,)), "skeans": ("ranger", 2.40, 0.20, 0.40, (1, 0.6)),
    "staff": ("mage", 1.10, 0.32, 0.70, (1, 0.5, 0.25)), "wand_focus": ("mage", 1.47, 0.20, 0.45, (1,))}
WEAPON = {"sparth": (18, 39.5, 128, 614.5), "axe_targe": (11, 24, 78, 375.5), "bow": (13, 28.5, 92.5, 443.5),
          "skeans": (6, 13, 42.5, 205), "staff": (12, 26, 85, 409.5), "wand_focus": (7, 15.5, 49.5, 239)}
# Great gear is only used at level 60: 0005's good-rare weapon (264 against a plain 128) on the band 6 base.
GREAT_BAND, GREAT_WEAPON, GREAT_ROLLS = 2, 2.06, 68  # five mid rolls of the main attribute
# Copy of data/balance/fundamentals.json, PR #149, until it is on main. Its rows already hold what skill points give.
HERO_LEVELS = (1, 15, 30, 45, 60, 100)
HERO = {"weapon": (1.0, 1.1, 1.0, 1.0, 0.9, 1.1), "attribute": (0, 35, 55, 70, 90, 195),
        "stamina": (0, 21, 30, 43, 54, 105), "crit_chance": (5, 6, 7, 8, 9, 12),
        "crit_damage": (150, 155, 160, 170, 180, 200), "spell": (0, 14, 24, 28, 33, 70),
        "speed": (0, 9, 12, 16, 22, 40), "skill": (1.3, 1.9, 2.45, 2.5, 2.6, 2.6),
        "armor": (3.0, 4.5, 3.5, 3.7, 3.4, 4.6), "dodge": (1.9, 2.7, 2.5, 2.6, 2.5, 3.0),
        "barrier": (2.3, 3.1, 2.6, 3.1, 2.8, 3.0)}
CRIT_CAP, SPEED_CAP = 75, 75
BOSS_LIFE, BOSS_TAKEN = 25, 0.85  # a boss takes 85% of every damage type
LIFE_SLOPE = (0.05, 0.02, 0.16)  # extra mob life per level: up to level 30, to 60, and after
REFERENCE = {"warrior": "sparth", "ranger": "bow", "mage": "staff"}  # the weapons #149's basic attacks use
POINT = {"attribute": 0.5, "stamina": 0.33, "defence": 0.5}  # what every spent skill point also gives
# hits: count, first after the windup, gap. Unlisted: one hit, 0.25 s of flight for ranged weapons.
HITS = {"reapers_spin": (6, 0, 0.5), "twin_cut": (4, 0, 0.133), "hold_the_line": (1, 2.15, 0),
        "the_last_gate": (6, 0.5, 1.0), "rain_of_shafts": (5, 0.4, 0.4), "ball_of_starlight": (5, 0.3, 0.3),
        "static_field": (5, 0, 1.0), "knife_in_the_dark": (4, 0.3, 2.4),
        "blackpowder_keg": (1, 2.0, 0), "caltrops": (1, 1.0, 0), "snare_trap": (1, 1.0, 0), "starfall": (1, 0.6, 0),
        "wreckers_gambit": (4, 0.5, 0.15), "hoar_ring": (1, 0, 0), "pyre": (1, 0, 0), "second_sun": (1, 0, 0),
        "envenom": (1, 0.4, 0), "bloodrush": (1, 0.5, 0), "firebrand": (1, 0, 0), "long_winter": (1, 0, 0)}
FIXED = {"hold_the_line": 2.0, "shield_rush": 0.25, "headlong": 0.27, "gallowglass_charge": 0.27, "cutthroat_step": 0.2}
WINDOW = {"battle_shout": 8, "keening": 6, "defiant_roar": 4, "song_of_the_fallen_legion": 10, "red_harvest": 18,
          "firebrand": 8, "beacon_arrow": 6, "snare_trap": 5, "iron_oath": 8, "rime_ward": 8, "evasive_stance": 6,
          "long_winter": 12, "second_sun": 10, "storm_mantle": 6, "bloodrush": 8, "static_field": 5, "hold_the_line": 2}
SHOUTS = {"battle_shout", "keening", "defiant_roar", "song_of_the_fallen_legion"}
BUFFS = {"keening", "red_harvest", "firebrand", "snare_trap", "battle_shout", "bloodrush", "envenom"}
SIMULATED = {"blood_up", "the_heavy_road", "open_veins", "called_stroke", "deep_lungs", "fear_feeds", "two_voices",
             "whin_fire", "struck_flint", "deep_burn", "first_frost", "brittle", "cold_patience", "black_ice",
             "restless_glass", "answering_thunder", "static_field", "headlong", "rooted_oak"}
NEEDS = {"red_wages": {"headlong", "bloodrush"}, "hobbled_quarry": {"pinning_shot", "caltrops", "snare_trap"}, "parting_gift": {"cutthroat_step"},
         "layered_ambush": {"caltrops", "snare_trap"}, "driven_game": {"caltrops", "snare_trap", "blackpowder_keg"},
         "fowlers_line": {"blackpowder_keg"}}
WEAPON_ONLY = {"axe_targe": {"answering_edge", "paid_in_iron", "weight_of_the_targe"},
               "bow": {"hawk_on_the_rath", "herons_patience", "fowlers_line", "hobbled_quarry"},
               "skeans": {"blind_side", "parting_gift", "held_breath"}}
WEAPON_HITS = {"hawk_on_the_rath", "hobbled_quarry", "blind_side", "beacon_arrow", "smoke_and_shadow"}  # never traps
GROUND = {"rain_of_shafts", "hoar_ring", "static_field", "blackpowder_keg", "wreckers_gambit", "knife_in_the_dark"}
SHATTER, OVERLOAD, STAGGER_UP = 200, 150, 0.08
FOE_HIT = {"boss": 2.5, "mob": 1.6, "pack": 1.0}  # seconds between hits taken or blocked that Rooted Oak counts
SHOT_TIME = 0.35  # shooting your own trap
LIGHT_CREDIT = {"bulwark": 0.84, "rogue": 0.72}  # skill damage if the budget paid time at the real basic damage
BURST_REACH = {"shatter": 3, "overload": 4, "whin": 3}  # of a pack, for each enemy it starts from


def load():
    data = {}
    for cls in CLASSES:
        text = (DOCS / f"{cls}.md").read_text()
        data[cls] = {}
        for name in ("actives", "effects", "builds"):
            rows = []
            for line in text.split(f"<!-- sim:{name} -->")[1].strip().split("\n"):
                if not line.startswith("|"):
                    break
                rows.append([c.strip() for c in line.strip().strip("|").split("|")])
            table = [dict(zip(rows[0], r)) for r in rows[2:]]
            for row in table:
                for key in row:
                    if key not in ("id", "tree", "tag", "element", "weight", "kind", "stat", "condition", "build",
                                   "setup", "bar", "points"):
                        row[key] = float(row[key])
                for key in ("tag", "element"):
                    row[key] = row.get(key, "").lower()
                if name == "builds":
                    row["bar"] = [x.strip() for x in row["bar"].split(",")]
                    row["points"] = {k.strip(): int(v) for k, v in (x.split(":") for x in row["points"].split(","))}
                    row["level"], row["class"] = int(row["level"]), cls
            data[cls][name] = table
        data[cls]["acts"] = {a["id"]: a for a in data[cls]["actives"]}
    return data


def expected(key, level):
    """A value of #149's average hero, straight lines between its levels."""
    for i, (a, b) in enumerate(zip(HERO_LEVELS, HERO_LEVELS[1:])):
        if level <= b:
            return HERO[key][i] + (HERO[key][i + 1] - HERO[key][i]) * (level - a) / (b - a)
    return HERO[key][-1]


def scale(low, high, rank, ranks):
    return low if ranks == 1 or low == high else low + (high - low) * (rank - 1) / (ranks - 1)
