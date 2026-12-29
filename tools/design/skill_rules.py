"""The rules the skill simulator takes from the core fundamentals. The JSON file is their only home."""

import json
from pathlib import Path

RULES = json.loads((Path(__file__).resolve().parents[2] / "data" / "balance" / "fundamentals.json").read_text())
_hero, _mobs, _boss = RULES["expected_hero"], RULES["mobs"], RULES["mobs"]["roles"]["boss"]
HERO_LEVELS = tuple(_hero["levels"])
# The average hero. The rows already hold what skill points give.
HERO = {"weapon": _hero["weapon"], "attribute": _hero["main_attribute"], "stamina": _hero["stamina"],
        "crit_chance": _hero["crit_chance_pct"], "crit_damage": _hero["crit_damage_pct"],
        "spell": _hero["mage_spell_damage_pct"], "speed": _hero["speed_pct"], "skill": _hero["skill"],
        "armor": _hero["armor"], "dodge": _hero["dodge"], "barrier": _hero["mana_barrier"],
        "resistance": _hero["resistance_pct"], "regen": _hero["life_regen_pct"], "on_hit": _hero["life_on_hit_pct"]}
CRIT_CAP, SPEED_CAP = RULES["offence"]["crit_chance_cap_pct"], RULES["offence"]["attack_speed_cap_pct"]
BOSS_LIFE, BOSS_TAKEN = _boss["life"], _boss["physical_taken_pct"] / 100
LIFE_BEND = _mobs["life_slope_change_level"]
LIFE_SLOPE = (_mobs["life_extra_per_level"], _mobs["life_extra_per_level_late"], _mobs["life_extra_per_level_after_60"])
HIT_SLOPE = _mobs["damage_extra_per_level"]
ROLES = _mobs["roles"]
SWING = ROLES["chaser"]["attack_interval"]
HARD_PACK = RULES["hard_pack"]
UNHIT, UNHIT_REGEN = RULES["life"]["unhit_seconds"], RULES["life"]["regen_unhit_multiplier"]
REFILL_AFTER, REFILL = (RULES["defences"][k] for k in ("mana_barrier_unhit_seconds", "mana_barrier_refill_seconds"))
REGEN = RULES["life"]["regen_pct_per_second"] / 100
ATTACKERS = {act: row["attackers"] for act, row in RULES["acts"].items()}
ELEMENTAL = {act: row["elemental_share_pct"] / 100 for act, row in RULES["acts"].items()}
_kill, _boss_kill = (RULES["targets"][k] for k in ("normal_time_to_kill_seconds", "boss_time_to_kill_seconds"))
BANDS = {act: tuple(_kill[act] + _boss_kill[act]) for act in RULES["acts"]}
