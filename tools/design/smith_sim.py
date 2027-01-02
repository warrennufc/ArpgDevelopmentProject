#!/usr/bin/env python3
"""What the town smith does to the wait for an upgrade, and to the hero's strength (spec 0012).

    python3 tools/design/smith_sim.py           prints the table
    python3 tools/design/smith_sim.py --write   puts it into the spec
    python3 tools/design/smith_sim.py --check   fails when the spec's table is out of date
    python3 tools/design/smith_sim.py --seed 7  the table with other dice
    python3 tools/design/smith_sim.py --try patient deals.renew.silver=30 tiers_below_finds=2
                                                one kind of player with other numbers, for trying things out

It lets the heroes of loot_sim.py play and sends them to the smith with the silver of what they broke up and the gold they
found. What the specs leave open is an ASSUMPTION and stands in ASSUMED. Players differ, so there are four kinds:

    none     never goes to the smith: the hero of spec 0010
    patient  goes when he has found nothing better for a while, and buys the deal that helps him most
    simple   goes as often, and always has his oldest piece renewed, without thinking about it
    eager    spends whatever he has at every visit
"""
import json
import random
import statistics
import sys
from concurrent.futures import ProcessPoolExecutor
from math import ceil, log
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_pace as pace
import loot_sim as sim

ITEMS = sim.ROOT / "data" / "items"
SPEC = sim.ROOT / "docs" / "design" / "specs" / "0012-the-town-smith.md"
MARK = ("<!-- smith:start -->", "<!-- smith:end -->")
RULES = json.loads((ITEMS / "smith.json").read_text())
GOLD = json.loads((ITEMS / "gold.json").read_text())
PILES = {row["level"]: row for row in GOLD["levels"]}
TIERS = json.loads((ITEMS / "gear_mods.json").read_text())["tier_item_levels"]
HEROES = 40  # of each class and kind of player
KINDS = ("none", "patient", "simple", "eager")
UPGRADE = log(sim.ASSUMED["upgrade"])
PILE_ROLL = (0.5, 1.5)  # of the average pile, spec 0005; gold.json holds the rounded ends
FROM = 5  # Ballywrack lies behind the first zone (ASSUMED level)
ASSUMED = {
    "minutes_between_visits": 10.0,  # one zone as built so far; each has a waypoint, and a waypoint leads to town
    "patience_minutes": 20.0,  # without an upgrade, until a patient or simple player goes
    "guesses": 8,  # outcomes a player pictures before he pays
    "worth_it": 0.01,  # an eager player pays for 1% on average, a patient one for a real upgrade
}


def price(deal, item_level, slot):
    """What a deal costs for an item of this level. Weapons cost more: they carry most of his damage."""
    row, base = RULES["deals"][deal], RULES["base_price"]
    times = RULES["weapon_times"].get(slot, 1)
    return {"gold": ceil(times * row["base_prices"] * (base["flat"] + base["per_item_level"] * item_level)),
            "silver": ceil(times * row["silver"])}


def smiths_level(item_level):
    """The item level his mods are rolled at, so that his best tier lies below the best that can be found."""
    unlocked = [t for t in TIERS if t <= item_level]
    return unlocked[max(len(unlocked) - 1 - RULES["tiers_below_finds"], 0)]


# --- The deals ----------------------------------------------------------------------------------
class Smith:
    """The deals of spec 0012. Each gives a new item and leaves the old one alone."""

    def __init__(self, hero_class, rng):
        self.cls, self.rng, self.shop = hero_class, rng, sim.Shop(hero_class, rng)

    def _forged(self, item, **changes):
        new = {**item, **changes}
        return {**new, "stats": sim.item_stats(new["base"], new["mods"], self.rng)}

    def _draw(self, item, taken, kinds, rarity):
        """One new mod by spec 0005's odds, as (name, value). None when nothing fits."""
        level, found = smiths_level(item["item_level"]), {}
        pools = self.shop.pool(item["base"], level, self.cls, rarity)
        for kind in kinds:
            found |= {name: weight for name, weight in zip(*pools[kind]) if name not in taken and name not in RULES["never_makes"]}
        if not found:
            return None
        name = self.rng.choices(list(found), list(found.values()))[0]
        return name, self.shop.roll(name, item["base"]["slot"], level)[0]

    def raised(self, item):
        """Common to magic, magic to rare: what it has stays, and new mods come until it has as many as such a find."""
        rarity = {"common": "magic", "magic": "rare"}[item["rarity"]]
        mods, most = dict(item["mods"]), sim.MOST_OF_A_KIND[rarity]
        for _ in range(self.rng.choices(*sim.MOD_COUNTS[rarity])[0] - len(mods)):
            used = [sim.MODS[m]["type"] for m in mods]
            new = self._draw(item, mods, [k for k in ("prefix", "suffix") if used.count(k) < most], rarity)
            if new is None:
                break
            mods[new[0]] = new[1]
        return self._forged(item, mods=mods, rarity=rarity)

    def offers(self, item, line):
        """Rework one line: the items he may choose instead of the one he has. Each remembers its one reworked line."""
        others, out = {k: v for k, v in item["mods"].items() if k != line}, []
        for _ in range(RULES["deals"]["rework"]["choices"]):
            taken = {**others, **{o["worked"]: 0 for o in out}}
            new = self._draw(item, taken, [sim.MODS[line]["type"]], item["rarity"])
            if new:
                out.append(self._forged(item, mods={**others, new[0]: new[1]}, worked=new[0]))
        return out

    def _climbed(self, name, value, slot, item_level):
        """A mod one tier higher, at the same place in its range, if the smith can make that tier."""
        level = smiths_level(item_level)
        if sim.MODS[name]["tiers"][0]["item_level"] > level or name in RULES["never_makes"]:
            return value
        self.shop.roll(name, slot, level)  # fills the shop's table of tiers
        twice = 2 if name == "spell_damage_pct" and slot == "staff" else 1  # as Shop.roll() does
        tiers = [t for t, _ in self.shop.tiers[(name, slot, level)][0]]
        at = next((i for i, t in enumerate(tiers) if value / twice <= t["max"] + 1e-9), len(tiers))
        if at + 1 >= len(tiers):
            return value
        old, new = tiers[at], tiers[at + 1]
        share = (value / twice - old["min"]) / ((old["max"] - old["min"]) or 1)
        return twice * (new["min"] + share * (new["max"] - new["min"]))

    def renewed(self, item, level):
        """The same item brought up to this level: the newest base of its line, each mod one tier up. None: no gain."""
        base, level = item["base"], max(item["item_level"], level)
        if "band" in base:
            line = [b for b in sim.BASES if (b["slot"], b.get("material")) == (base["slot"], base.get("material")) and
                    b["level_req"] <= level]
            top = max(line, key=lambda b: b["band"])
            if top["band"] > base["band"]:
                base = sim.rolled_base(top, self.rng)
        mods = {name: self._climbed(name, value, base["slot"], level) for name, value in item["mods"].items()}
        if base is item["base"] and mods == item["mods"]:
            return None
        return self._forged(item, base=base, mods=mods, item_level=level)


# --- The players --------------------------------------------------------------------------------
class Customer(sim.Hero):
    """A hero who knows what the things he wears are made of."""

    def __init__(self, hero_class):
        super().__init__(hero_class)
        self.items, self.strength, self.silver = {}, {}, 0

    def look_at(self, item):
        """He breaks up what he doesn't wear: the find, or the old piece it replaces. What he can't wear yet he keeps."""
        before, left = dict(self.worn), None if item["need"] > self.level else item
        super().look_at(item)
        for place, stats in self.worn.items():
            if before.get(place) is not stats:
                left, self.items[place] = self.items.get(place), item
        if left:
            self.silver += RULES["silver_from_breaking"][left["rarity"]]

    def level_up(self):
        super().level_up()
        t = self.totals()
        lasts = self.lasts(t)
        self.strength[self.level] = {"damage": self.score(t) / lasts, "lasts": lasts}

    def gain(self, place, item, now):
        """How much better he is with it: 0.03 is 3%. Never below 0, for he may leave it off."""
        return max(log(self.score(self.totals((place, item["stats"]))) / now), 0.0)


class Visit:
    def __init__(self, hero, smith, purse):
        self.hero, self.smith, self.purse, self.best, self.deals = hero, smith, purse, 0.0, []

    def can_pay(self, cost):
        return all(self.purse[k] >= v for k, v in cost.items())

    def choices(self):
        """Every deal he can pay for: (place, deal, cost, what gives the items he may then choose from)."""
        smith, level = self.smith, self.hero.level
        for place, item in list(self.hero.items.items()):
            if item["rarity"] == "unique":
                continue
            slot, now = item["slot"], item["item_level"]
            cost = price("renew", level, slot)
            if self.can_pay(cost):
                new = smith.renewed(item, level)
                if new:
                    yield place, "renew", cost, lambda new=new: [new]
            up = {"common": "raise_to_magic", "magic": "raise_to_rare"}.get(item["rarity"])
            if up and self.can_pay(price(up, now, slot)):
                yield place, up, price(up, now, slot), lambda item=item: [smith.raised(item)]
            if self.can_pay(price("rework", now, slot)):
                for line in [item["worked"]] if item.get("worked") else list(item["mods"]):
                    yield place, "rework", price("rework", now, slot), lambda item=item, line=line: smith.offers(item, line)

    def buy(self, place, deal, cost, outcome):
        now = self.hero.score(self.hero.totals())
        for k, v in cost.items():
            self.purse[k] -= v
        self.deals.append(deal)
        made = max(outcome(), key=lambda i: self.hero.gain(place, i, now), default=None)
        better = self.hero.gain(place, made, now) if made else 0.0
        if better > 0:
            self.hero.worn[place], self.hero.items[place] = made["stats"], made
        self.best = max(self.best, better)

    def patient(self):
        while self.best < UPGRADE and self.buy_best(UPGRADE, lambda cost: 1):
            pass

    def eager(self):
        while self.buy_best(ASSUMED["worth_it"], lambda cost: max(v / max(self.purse[k], 1) for k, v in cost.items())):
            pass

    def simple(self):
        renewals = [c for c in self.choices() if c[1] == "renew"]
        if renewals:
            self.buy(*min(renewals, key=lambda c: self.hero.items[c[0]]["item_level"]))

    def buy_best(self, least, weight):
        """Pictures what each deal may bring and buys the best for its weight. False when none brings enough."""
        now, best = self.hero.score(self.hero.totals()), None
        for choice in self.choices():
            place, deal, cost, outcome = choice
            sure = 1 if deal == "renew" else ASSUMED["guesses"]
            mean = statistics.mean(max((self.hero.gain(place, i, now) for i in outcome()), default=0.0) for _ in range(sure))
            if mean >= least and (best is None or mean / weight(cost) > best[0]):
                best = (mean / weight(cost), choice)
        if best:
            self.buy(*best[1])
        return best is not None


def watched(job):
    """One hero's life: his kills as loot_pace.py logs them, his deals, and his strength at each level."""
    hero_class, seed, kind = job
    ranks, a_minute = sim.RULES["mobs"]["ranks"], sim.RULES["levelling"]["campaign_kills_per_minute"]
    rng = random.Random(f"smith {hero_class} {seed}")  # his own dice: what drops is the same for every kind of player
    smith, purse = Smith(hero_class, rng), {"gold": 0.0, "silver": 0}
    hero, log_, deals, worn = Customer(hero_class), [], [], {}
    minutes = went = better_at = 0.0

    def watch(_, rank, items):
        nonlocal worn, minutes, went, better_at
        minutes += ranks[rank]["xp"] / a_minute
        pile = PILES[hero.level]
        if rank in GOLD["guaranteed"] or rng.random() < pile["chance"]:
            purse["gold"] += pile["pile_avg"] * GOLD["pile_multipliers"][rank] * rng.uniform(*PILE_ROLL)
        for _ in range(items.count(None)):
            # loot_sim doesn't say how rare an item he can't use was, so that is drawn by the same odds.
            odds = [w * (1 if name == "common" else sim.RANK_RARITY[rank]) for name, w in sim.RARITY.items()]
            purse["silver"] += RULES["silver_from_breaking"][rng.choices(list(sim.RARITY), odds)[0]]
        purse["silver"] += hero.silver + RULES["silver_from_first_kill"].get(rank, 0)
        hero.silver = 0
        found = bool(worn) and any(worn.get(place) is not stats for place, stats in hero.worn.items())
        if found:
            better_at = minutes
        bought = 0.0
        if kind != "none" and hero.level >= FROM and minutes - went >= ASSUMED["minutes_between_visits"]:
            went = minutes
            if kind == "eager" or minutes - better_at >= ASSUMED["patience_minutes"]:
                visit = Visit(hero, smith, purse)
                getattr(visit, kind)()
                deals.extend((hero.level, deal) for deal in visit.deals)
                bought = visit.best
                if bought >= UPGRADE:
                    better_at = minutes
        log_.append((minutes, hero.level, rank, len(items), [], found or bought >= UPGRADE, found))
        worn = dict(hero.worn)

    sim.play((hero_class, seed, sim.RULES["levelling"]["story_end_level"]), watch, lambda _: hero)
    return {"class": hero_class, "log": log_, "deals": deals, "strength": hero.strength, "purse": purse}


def run(pool, kind, heroes=HEROES):
    return list(pool.map(watched, [(c, i, kind) for c in sim.CLASSES for i in range(heroes)], chunksize=4))


# --- The table ----------------------------------------------------------------------------------
def waits(found, first, last):
    """Longest wait for an upgrade in these levels: of the usual hero, and of the unluckiest 1 in 10."""
    out = []
    for hero in found:
        part = [e for e in hero["log"] if first <= e[1] < last]
        out.append(pace.longest_wait(hero["log"], part[0][0], part[-1][0]))
    return statistics.median(out), statistics.quantiles(out, n=10)[-1]


def an_hour(found, first, last):
    """Upgrades an hour in these levels: (from the floor, from the floor and the smith)."""
    rates = []
    for hero in found:
        part = [e for e in hero["log"] if first <= e[1] < last]
        hours = (part[-1][0] - part[0][0]) / 60
        rates.append((sum(e[6] for e in part) / hours, sum(e[5] for e in part) / hours))
    return tuple(statistics.mean(r[i] for r in rates) for i in (0, 1))


def stronger(found, plain, level, key):
    """% more of this than the same hero who never goes to the smith."""
    return 100 * (statistics.geometric_mean(a["strength"][level][key] / b["strength"][level][key] for a, b in zip(found, plain)) - 1)


NAMES = {"none": "Never goes to the smith", "patient": "**Goes when he has found nothing for 20 minutes, picks the best deal**",
         "simple": "Goes as often, always renews his oldest piece", "eager": "Spends all he has at every visit"}


def table(found):
    plain = found["none"]
    lines = [f"_Generated by `tools/design/smith_sim.py` from {len(plain)} simulated heroes of each kind. Do not edit by hand._", "",
             "| The player | Longest wait for an upgrade: usual hero | Unluckiest 1 in 10 | Upgrades an hour, act 2 / 3 / 4 "
             "| Of them from the floor | Deals an hour |", "| --- | --- | --- | --- | --- | --- |"]
    acts = [pace.ACTS[act] for act in ("2", "3", "4")]
    for kind in found:
        usual, unlucky = waits(found[kind], FROM, pace.STORY[1])
        rates = [an_hour(found[kind], *act) for act in acts]
        hours = statistics.mean(h["log"][-1][0] - next(e[0] for e in h["log"] if e[1] >= FROM) for h in found[kind]) / 60
        deals = statistics.mean(len(h["deals"]) for h in found[kind]) / hours
        lines.append(f"| {NAMES[kind]} | {usual:.0f} min | {unlucky:.0f} min | " + " / ".join(f"{r[1]:.1f}" for r in rates) + " | " +
                     " / ".join(f"{r[0]:.1f}" for r in rates) + f" | {deals:.1f} |")
    lines += ["", "How much stronger he is than the same hero without a smith (damage / seconds he lasts in his act's usual pack):", "",
              "| The player | " + " | ".join(f"Level {lv}" for _, lv in pace.ACTS.values()) + " |", "| --- | --- | --- | --- | --- |"]
    for kind in list(found)[1:]:
        cells = [" / ".join(f"{stronger(found[kind], plain, lv, k):+.0f}%" for k in ("damage", "lasts")) for _, lv in pace.ACTS.values()]
        lines.append(f"| {NAMES[kind].strip('*')} | " + " | ".join(cells) + " |")
    if "patient" in found:
        kinds = [d for h in found["patient"] for _, d in h["deals"]]
        shares = ", ".join(f"{100 * kinds.count(d) / len(kinds):.0f}% {d.replace('_', ' ')}" for d in RULES["deals"])
        gold = statistics.mean(h["purse"]["gold"] for h in found["patient"]) / statistics.mean(h["purse"]["gold"] for h in plain)
        lines += ["", f"The patient player's deals: {shares}. Of all the gold he found, {100 * gold:.0f}% is left at level 60."]
    return "\n".join(lines)


def changed(top, changes):
    """Other numbers for --try: deals.renew.silver=30."""
    for change in changes:
        path, value = change.split("=")
        *way, last = path.split(".")
        rules = top
        for key in way:
            rules = rules[key]
        rules[last] = type(rules[last])(value)


def main():
    kinds = KINDS
    if "--seed" in sys.argv:
        sim.SEED = int(sys.argv[sys.argv.index("--seed") + 1])
    if "--try" in sys.argv:
        kinds = ("none", sys.argv[2])
        changed(RULES, sys.argv[3:])  # before the pool starts, so that its processes have them too
    with ProcessPoolExecutor() as pool:
        text = table({kind: run(pool, kind) for kind in kinds})
    if not {"--write", "--check"} & set(sys.argv):
        print(text)
        return
    old = SPEC.read_text()
    before, rest = old.split(MARK[0])
    new = before + MARK[0] + "\n" + text + "\n" + MARK[1] + rest.split(MARK[1])[1]
    if "--write" in sys.argv:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0012's table is out of date. Run tools/design/smith_sim.py --write")


if __name__ == "__main__":
    main()
