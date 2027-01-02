#!/usr/bin/env python3
"""What a hero earns, what the town's traders and cooks take, and how much stronger buying makes him (spec 0016).

    python3 tools/design/gold_sim.py           prints the tables
    python3 tools/design/gold_sim.py --write   puts them into the spec
    python3 tools/design/gold_sim.py --check   fails when the spec's tables are out of date
    python3 tools/design/gold_sim.py --seed 7  the tables with other dice
    python3 tools/design/gold_sim.py --heroes 120   the tables from so many heroes of each class, for a closer look
    python3 tools/design/gold_sim.py --try spender lining.base_prices=14 shelf.magic=7
                                               one kind of player with other numbers, for trying things out

The heroes of loot_sim.py play the story's planned kills, sell or break up what they find, and go to the smith of
smith_sim.py and to the trader of vendors.json. Every one of them uses the smith as spec 0012's patient player does, so
what differs between them is the shop alone. What the specs leave open is an ASSUMPTION and stands in ASSUMED:

    none      never buys: the patient player of spec 0012
    average   looks at each new shelf, lines the armour he has worn for a while, always eats
    hoarder   sells every common item and buys nothing until late, then whatever he can
    spender   buys whatever he can from the start (only with --try)
"""
import json
import random
import statistics
import sys
from concurrent.futures import ProcessPoolExecutor
from math import ceil, floor, log
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim as sim
import smith_sim as smith

SPEC = sim.ROOT / "docs" / "design" / "specs" / "0016-gold-and-vendors.md"
MARK = ("<!-- gold:start -->", "<!-- gold:end -->")
RULES = json.loads((smith.ITEMS / "vendors.json").read_text())
HEROES = 20  # of each class and kind of player
KINDS = ("none", "average", "hoarder")
ACTS = [(name, *row["levels"]) for name, row in sim.RULES["acts"].items()]
LAST = sim.RULES["levelling"]["story_end_level"]
ASSUMED = {
    "sells_commons": {"none": 0.0, "average": 0.25, "spender": 0.25, "hoarder": 1.0},  # share of them he carries to town
    "lines_after_minutes": {"average": 20.0, "spender": 0.0, "hoarder": 0.0},  # he wears a piece that long before he pays for it
    "keeps_base_prices": 8,  # gold he keeps back after a lining: one piece renewed at the smith
    "hoards_to_level": 50,
    "moving_hero_avoids": 0.5,  # of the blows, as in doc 04's table of life regen
    "cook_from_level": 10,  # the first cook has to be rescued first
}
LINES = {}  # the bases of one kind and material, oldest band first
for _base in sorted((b for b in sim.BASES if "band" in b), key=lambda b: b["band"]):
    LINES.setdefault((_base["slot"], _base.get("material")), []).append(_base)


# --- Prices -------------------------------------------------------------------------------------
def base_price(item_level):
    return smith.RULES["base_price"]["flat"] + smith.RULES["base_price"]["per_item_level"] * item_level


def buy_price(rarity, item_level):
    """Spec 0005: what the trader takes for a piece on his shelf."""
    return ceil(RULES["price_times"][rarity] * base_price(item_level))


def sell_price(rarity, item_level):
    """Spec 0005: a fifth of that, rounded down, and never less than 1."""
    rarity = RULES["unique_sells_as"] if rarity == "unique" else rarity
    return max(floor(RULES["sell_share"] * buy_price(rarity, item_level) + 1e-9), 1)


def lining_price(level):
    """Counted from the trader's level, so an old piece is no cheaper."""
    return ceil(RULES["lining"]["base_prices"] * base_price(level))


def food_price(level):
    return ceil(RULES["food"]["base_prices"] * base_price(level))


def respec_price(points, level):
    """Decision 0001: 5 + 2 x level for each point. Not charged now."""
    return points * (5 + 2 * level)


def best_loop(level):
    """The most gold to be made by buying at this level and selling again, with the smith's help or without. Below 0: none."""
    smith_gold = {deal: smith.price(deal, level, "head")["gold"] for deal in smith.RULES["deals"]}
    magic, rare = smith_gold["raise_to_magic"], smith_gold["raise_to_rare"]
    costs = [("common", buy_price("common", level)), ("magic", buy_price("magic", level)), ("rare", buy_price("rare", level)),
             ("magic", buy_price("common", level) + magic), ("rare", buy_price("common", level) + magic + rare),
             ("rare", buy_price("magic", level) + rare)]
    # The cheapest way round: a level 1 piece, renewed up to this level.
    costs += [(r, buy_price(r, 1) + smith_gold["renew"]) for r in RULES["price_times"]]
    return max(sell_price(rarity, level) - cost for rarity, cost in costs)


# --- The trader ---------------------------------------------------------------------------------
class Trader:
    """Everything he sells is for the hero's class, on the newest base, its mods a step behind the finds, and no weapon."""

    def __init__(self, hero_class, rng):
        self.rng, self.smith = rng, smith.Smith(hero_class, rng)
        shop = self.smith.shop
        shop.kinds = tuple(s for s in sim.DROPS["base"]["slot_weights"] if s != "weapon")
        shop.weights = tuple(sim.DROPS["base"]["slot_weights"][s] for s in shop.kinds)

    def piece(self, level, rarity):
        """Kind and material come as spec 0005 draws them for a class, and the lines by the usual odds."""
        base = None
        while base is None:  # nothing of a kind may be open yet at the lowest levels
            base, _ = self.smith.shop.base(level, for_class=True)
        base = sim.rolled_base(max((b for b in LINES.get((base["slot"], base.get("material")), [base]) if b["drop_level"] <= level),
                                   key=lambda b: b.get("band", 0)), self.rng)
        item, most, mods = {"item_level": level, "base": base}, sim.MOST_OF_A_KIND.get(rarity, 0), {}
        for _ in range(self.rng.choices(*sim.MOD_COUNTS[rarity])[0] if most else 0):
            used = [sim.MODS[m]["type"] for m in mods]
            new = self.smith._draw(item, mods, [k for k in ("prefix", "suffix") if used.count(k) < most], rarity)
            if new is None:
                break
            mods[new[0]] = new[1]
        return {**item, "slot": base["slot"], "rarity": rarity, "need": base["level_req"], "mods": mods, "bought": True,
                "stats": sim.item_stats(base, mods, self.rng)}

    def shelf(self, level):
        """The pieces that lie out at this level."""
        return [self.piece(level, rarity) for rarity, count in RULES["shelf"].items() for _ in range(count)]


# --- The players --------------------------------------------------------------------------------
def added(totals, bonus):
    """The hero's totals with a lining or a meal on top."""
    out = dict(totals)
    for key, value in bonus.items():
        for name in sim.RESISTS if key == "all_res" else (key,):
            out[name] = out.get(name, 0.0) + value
    return out


class Customer(smith.Customer):
    """A hero whose pieces may be lined, and who knows which of them were bought: they give no silver (spec 0012)."""

    def totals(self, swap=None):
        t = super().totals(swap)
        for place, item in self.items.items():
            if item.get("lining") and not (swap and swap[0] == place):
                t = added(t, RULES["lining"]["kinds"][item["lining"]])
        return t

    def gain(self, place, item, now):
        """As smith_sim has it, with the lining the piece itself has: the smith's work keeps it, a find has none."""
        t = self.totals((place, item["stats"]))
        if item.get("lining"):
            t = added(t, RULES["lining"]["kinds"][item["lining"]])
        return max(log(self.score(t) / now), 0.0)

    def look_at(self, item):
        before, silver, old = dict(self.worn), self.silver, dict(self.items)
        super().look_at(item)
        for place, stats in self.worn.items():
            if before.get(place) is not stats and old.get(place, {}).get("bought"):
                self.silver = silver


class Visit:
    """One look into the trader's window."""

    def __init__(self, hero, trader, purse, state, spent):
        self.hero, self.trader, self.purse, self.state, self.spent, self.best = hero, trader, purse, state, spent, 0.0

    def wear(self, item, now):
        """Puts it where it helps most."""
        places = ("ring_1", "ring_2") if item["slot"] == "ring" else (item["slot"],)
        better, place = max((self.hero.gain(p, item, now), p) for p in places)
        if better >= smith.UPGRADE:
            self.hero.worn[place], self.hero.items[place] = item["stats"], item
            self.best = max(self.best, better)

    def gain(self, item, now):
        places = ("ring_1", "ring_2") if item["slot"] == "ring" else (item["slot"],)
        return max(self.hero.gain(p, item, now) for p in places)

    def pay(self, what, price):
        self.purse["gold"] -= price
        self.spent.append((self.hero.level, what, price))

    def look_at_shelf(self):
        level = self.hero.level
        if self.state["level"] != level:
            self.state.update(level=level, shelf=self.trader.shelf(level))
        while True:
            now = self.hero.score(self.hero.totals())
            can = [(self.gain(i, now), n) for n, i in enumerate(self.state["shelf"])
                   if buy_price(i["rarity"], i["item_level"]) <= self.purse["gold"]]
            gain, at = max(can, default=(0, 0))
            if gain < smith.UPGRADE:
                return
            item = self.state["shelf"].pop(at)
            self.pay("shelf", buy_price(item["rarity"], item["item_level"]))
            self.wear(item, now)

    def line(self, now, patience):
        """Lines the pieces he has worn for a while, the one that helps most first, and keeps some gold for the smith."""
        level, worn = self.hero.level, self.state["worn"]  # place: (base, since when), so a new base starts the wait again
        for place, item in self.hero.items.items():
            if worn.get(place, (None,))[0] is not item["base"]:
                worn[place] = (item["base"], now)
        price = lining_price(level)
        while price + ASSUMED["keeps_base_prices"] * base_price(level) <= self.purse["gold"]:
            score, best = self.hero.score(self.hero.totals()), None
            for place in RULES["lining"]["slots"]:
                item = self.hero.items.get(place)
                if item is None or item.get("lining") or now - worn[place][1] < patience:
                    continue
                for kind in RULES["lining"]["kinds"]:
                    lined = {**item, "lining": kind}
                    gain = self.hero.gain(place, lined, score)
                    if best is None or gain > best[0]:
                        best = gain, place, lined
            if best is None:
                return
            self.hero.items[best[1]] = best[2]
            self.pay("lining", price)


def with_dish(hero, dish, avoided):
    """% longer he lasts in his act's usual pack after this dish, avoiding this share of the blows."""
    plain = hero.totals()
    return 100 * (hero.lasts(added(plain, RULES["food"]["dishes"][dish]), avoided) / hero.lasts(plain, avoided) - 1)


def watched(job):
    """One hero's life, as smith_sim.watched() has it, with a trader beside the smith."""
    hero_class, seed, kind = job
    ranks, a_minute = sim.RULES["mobs"]["ranks"], sim.RULES["levelling"]["campaign_kills_per_minute"]
    rng = random.Random(f"smith {hero_class} {seed}")  # the smith's own dice, the same as in smith_sim.py
    dice = random.Random(f"trader {sim.SEED} {hero_class} {seed}")
    forge, trader = smith.Smith(hero_class, rng), Trader(hero_class, dice)
    purse, state = {"gold": 0.0, "silver": 0}, {"level": 0, "shelf": [], "worn": {}}
    hero, log, spent, income, worn, held, meals = Customer(hero_class), [], [], [], {}, {}, {}
    smithed = 0
    minutes = went = better_at = eaten = 0.0

    def rarity_of(rank):
        odds = [w * (1 if name == "common" else sim.RANK_RARITY[rank]) for name, w in sim.RARITY.items()]
        return rng.choices(list(sim.RARITY), odds)[0]

    def watch(_, rank, items):
        nonlocal worn, minutes, went, better_at, eaten, smithed
        minutes += ranks[rank]["xp"] / a_minute
        level, pile = hero.level, smith.PILES[hero.level]
        if rank in smith.GOLD["guaranteed"] or rng.random() < pile["chance"]:
            income.append((level, "piles", pile["pile_avg"] * smith.GOLD["pile_multipliers"][rank] * rng.uniform(0.5, 1.5)))
            purse["gold"] += income[-1][2]
        for item in items:
            rarity = item["rarity"] if item else rarity_of(rank)
            if not item:
                purse["silver"] += smith.RULES["silver_from_breaking"][rarity]
            if rarity == "common" and dice.random() < ASSUMED["sells_commons"][kind]:
                income.append((level, "sold", sell_price("common", level + sim.RANK_ITEM_LEVEL[rank])))
                purse["gold"] += income[-1][2]
        purse["silver"] += hero.silver + smith.RULES["silver_from_first_kill"].get(rank, 0)
        hero.silver = 0
        found = bool(worn) and any(worn.get(place) is not stats for place, stats in hero.worn.items())
        better_at = minutes if found else better_at
        bought = 0.0
        if level >= smith.FROM and minutes - went >= smith.ASSUMED["minutes_between_visits"]:
            went = minutes
            if minutes - better_at >= smith.ASSUMED["patience_minutes"]:
                before = purse["gold"]
                visit = smith.Visit(hero, forge, purse)
                visit.patient()
                bought, smithed = visit.best, smithed + len(visit.deals)
                if visit.deals:
                    spent.append((level, "smith", before - purse["gold"]))
            if bought >= smith.UPGRADE:
                better_at = minutes
            if kind != "none" and not (kind == "hoarder" and level < ASSUMED["hoards_to_level"]):
                visit = Visit(hero, trader, purse, state, spent)
                visit.look_at_shelf()
                visit.line(minutes, ASSUMED["lines_after_minutes"][kind])
                bought = max(bought, visit.best)
                if level >= ASSUMED["cook_from_level"] and minutes - eaten >= RULES["food"]["minutes"] and \
                        purse["gold"] >= food_price(level):
                    eaten = minutes
                    visit.pay("food", food_price(level))
            if bought >= smith.UPGRADE:
                better_at = minutes
        log.append((minutes, level, rank, len(items), [], found or bought >= smith.UPGRADE, found))
        worn = dict(hero.worn)
        held[level] = purse["gold"]
        if level in MEALS_AT and level not in meals:
            meals[level] = {dish: [with_dish(hero, dish, share) for share in (0.0, ASSUMED["moving_hero_avoids"])]
                            for dish in RULES["food"]["dishes"]}

    sim.play((hero_class, seed, LAST), watch, lambda _: hero)
    return {"class": hero_class, "log": log, "spent": spent, "income": income, "strength": hero.strength, "purse": purse,
            "held": held, "meals": meals, "smithed": smithed}


MEALS_AT = (14, 29, 44, 59)


def run(pool, kind, heroes=HEROES):
    return list(pool.map(watched, [(c, i, kind) for c in sim.CLASSES for i in range(heroes)], chunksize=4))


# --- The tables ---------------------------------------------------------------------------------
def share_left(found):
    """Of all the gold they took in, the share they still hold at the end."""
    return statistics.mean(h["purse"]["gold"] for h in found) / statistics.mean(sum(e[2] for e in h["income"]) for h in found)


def power(found, plain, level):
    """% stronger than without a trader: the geometric mean of damage and time alive."""
    damage, lasts = (1 + smith.stronger(found, plain, level, key) / 100 for key in ("damage", "lasts"))
    return 100 * ((damage * lasts) ** 0.5 - 1)


def in_act(found, key, what, act):
    """(mean gold, mean number of times) of these entries while he was in the act's levels."""
    _, first, last = act
    rows = [[e[2] for e in h[key] if first <= e[0] < last and e[1] == what] for h in found]
    return statistics.mean(sum(r) for r in rows), statistics.mean(len(r) for r in rows)


NAMES = {"none": "Never buys (the patient player of 0012)", "average": "**Average: buys what is better, lines what he keeps, eats**",
         "hoarder": "Hoarder: sells all, buys nothing before level 50", "spender": "Spender: buys whatever he can"}
DISHES = {"bone_broth": "Bone broth", "salt_mutton": "Salt mutton", "herb_bannock": "Herb bannock"}


def table(found):
    plain, buyer = found["none"], next(k for k in found if k != "none")
    lines = [f"_Generated by `tools/design/gold_sim.py` from {len(plain)} simulated heroes of each kind. Do not edit by hand._", "",
             f"What the {buyer} hero takes in and spends, in gold (how often):", "",
             "| Act | From mobs | Sold | Smith's deals | Shelf | Linings | Meals | In his purse at its end |",
             "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    sums = [0.0] * 6
    for act in ACTS:
        cells = [in_act(found[buyer], "income", w, act)[0] for w in ("piles", "sold")]
        bought = [in_act(found[buyer], "spent", w, act) for w in ("smith", "shelf", "lining", "food")]
        sums = [a + b for a, b in zip(sums, cells + [b[0] for b in bought])]
        purse = statistics.mean(h["held"][act[2] - 1] for h in found[buyer])
        lines.append(f"| {act[0]} | " + " | ".join(f"{c:,.0f}" for c in cells) + f" | {bought[0][0]:,.0f} | " +
                     " | ".join(f"{g:,.0f} ({n:.1f})" for g, n in bought[1:]) + f" | {purse:,.0f} |")
    lines.append("| Story | " + " | ".join(f"{s:,.0f}" for s in sums) + f" | {statistics.mean(h['purse']['gold'] for h in found[buyer]):,.0f} |")
    lines += ["", "Stronger is damage / seconds he lasts in his act's usual pack, against the hero who never buys, without meals:", "",
              "| The player | Gold left at level 60 | Smith's deals in the story | Longest wait for an upgrade: usual / unluckiest 1 in 10 "
              "| Stronger at level 15 | 30 | 45 | 60 |", "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for kind, heroes in found.items():
        usual, unlucky = smith.waits(heroes, smith.FROM, LAST)
        cells = ["-"] * 4 if kind == "none" else [" / ".join(f"{smith.stronger(heroes, plain, lv, k):+.0f}%" for k in ("damage", "lasts"))
                                                  for lv in (15, 30, 45, 60)]
        lines.append(f"| {NAMES[kind]} | {share_left(heroes):.0%} | {statistics.mean(h['smithed'] for h in heroes):.0f} "
                     f"| {usual:.0f} / {unlucky:.0f} min | " + " | ".join(cells) + " |")
    for kind in [k for k in found if k != "none"]:
        both = [power(found[kind], plain, lv) for lv in (15, 30, 45, 60)]
        fed = [100 * ((1 + p / 100) * (1 + statistics.median(h["meals"][lv]["salt_mutton"][0] for h in found[kind]) / 100) ** 0.5 - 1)
               for p, lv in zip(both, MEALS_AT)]
        lines += ["", f"Power of the {kind} hero, damage and time alive as one number (the root of their product), at level 15 / 30 / 45 / 60: "
                  + " / ".join(f"{p:+.1f}%" for p in both) + "; with salt mutton in him " + " / ".join(f"{p:+.1f}%" for p in fed) + "."]
    lines += ["", "How much longer a meal keeps him alive in his act's usual pack, standing still / avoiding half the blows (median):", "",
              "| Dish | Act 1 | Act 2 | Act 3 | Act 4 |", "| --- | --- | --- | --- | --- |"]
    for dish in RULES["food"]["dishes"]:
        cells = [" / ".join(f"+{statistics.median(h['meals'][lv][dish][i] for h in found[buyer]):.1f}%" for i in (0, 1)) for lv in MEALS_AT]
        lines.append(f"| {DISHES[dish]} | " + " | ".join(cells) + " |")
    lines += ["", "What unlearning every skill point would cost by decision 0001 (not charged now), against the average purse then:", "",
              "| Level | Points | One point | All of them | In his purse | All of them, of his purse |", "| --- | --- | --- | --- | --- | --- |"]
    for level in (10, 20, 30, 40, 50, 59):
        price, purse = respec_price(level - 1, level), statistics.mean(h["held"][level] for h in found[buyer])
        lines.append(f"| {level} | {level - 1} | {respec_price(1, level)} | {price:,} | {purse:,.0f} | {price / purse:.0%} |")
    return "\n".join(lines)


def main():
    kinds, heroes, args = KINDS, HEROES, sys.argv
    if "--seed" in args:
        sim.SEED = int(args[args.index("--seed") + 1])
    if "--heroes" in args:
        heroes = int(args[args.index("--heroes") + 1])
    if "--try" in args:
        kinds = ("none", args[args.index("--try") + 1])
        smith.changed(RULES, [a for a in args if "=" in a])  # before the pool starts, so that its processes have them too
    with ProcessPoolExecutor() as pool:
        found = {kind: run(pool, kind, heroes) for kind in kinds}
    text = table(found)
    if not {"--write", "--check"} & set(args):
        print(text)
        return
    old = SPEC.read_text()
    before, rest = old.split(MARK[0])
    new = before + MARK[0] + "\n" + text + "\n" + MARK[1] + rest.split(MARK[1])[1]
    if "--write" in args:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0016's tables are out of date. Run tools/design/gold_sim.py --write")


if __name__ == "__main__":
    main()
