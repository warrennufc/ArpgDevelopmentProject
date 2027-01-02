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
    average   looks at each new shelf, lines the armour he has worn for a while, moves linings to better pieces, always eats
    hoarder   sells every common item and buys nothing until late, then whatever he can (only with --try)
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
KINDS = ("none", "average")
ACTS = [(name, *row["levels"]) for name, row in sim.RULES["acts"].items()]
LAST = sim.RULES["levelling"]["story_end_level"]
ASSUMED = {
    "sells_commons": {"none": 0.0, "average": 0.25, "spender": 0.25, "hoarder": 1.0},  # share of them he carries to town
    "lines_after_minutes": {"average": 20.0, "spender": 0.0, "hoarder": 0.0},  # he wears a piece that long before he pays for it
    "keeps_base_prices": 8,  # gold he keeps back after a lining: one piece renewed at the smith
    "hoards_to_level": 50,
    "cook_from_level": 10,  # the first cook has to be rescued first
}
# The share of blows a hero of this class avoids while he moves (fundamentals.json, itself an assumption). By it he picks his
# linings and his meals. What he puts on he still judges standing still, like every hero of loot_sim.py.
AVOIDS = {c: pct / 100 for c, pct in sim.RULES["hard_pack"]["moving_hero"]["swings_avoided_pct"].items()}
SHARES = (0.0, 0.5, 0.7)
CHECKED = (15, 30, 45, 60)  # the end of each act
STEADY = 900  # heroes, all classes together (--heroes 300), before the average hero is held to the limits
LIMITS = {0.5: 5.0, 0.7: 8.0}  # the most power that buying may give, in % at this share avoided; half a point more is luck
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


def move_price(level):
    return ceil(RULES["lining"]["move_base_prices"] * base_price(level))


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

    def __init__(self, hero_class):
        super().__init__(hero_class)
        self.avoids, self.bare, self.spare = AVOIDS[hero_class], False, {}  # spare: linings of pieces he no longer wears

    def totals(self, swap=None):
        t = super().totals(swap)
        for place, item in self.items.items():
            if item.get("lining") and not self.bare and not (swap and swap[0] == place):
                t = added(t, RULES["lining"]["kinds"][item["lining"]])
        return t

    def gain(self, place, item, now):
        """As smith_sim has it, with the lining the piece itself has: the smith's work keeps it, a find has none."""
        t = self.totals((place, item["stats"]))
        if item.get("lining") and not self.bare:
            t = added(t, RULES["lining"]["kinds"][item["lining"]])
        return max(log(self.score(t) / now), 0.0)

    def took_off(self, place, old):
        """The piece a better one replaced is broken up. Its lining he keeps for the trader to move."""
        if old.get("lining"):
            self.spare[place] = old["lining"]
        if not old.get("bought"):
            self.silver += smith.RULES["silver_from_breaking"][old["rarity"]]

    def look_at(self, item):
        before, silver, old = dict(self.worn), self.silver, dict(self.items)
        self.bare = not RULES["lining"]["finds_compared_with_it"]
        super().look_at(item)
        self.bare = False
        for place, stats in self.worn.items():
            if before.get(place) is not stats and place in old:
                self.silver = silver
                self.took_off(place, old[place])

    def level_up(self):
        super().level_up()
        t = self.totals()
        self.strength[self.level] |= {share: self.lasts(t, share) for share in (*SHARES, self.avoids)}


class Visit:
    """One look into the trader's window."""

    def __init__(self, hero, trader, purse, state, spent):
        self.hero, self.trader, self.purse, self.state, self.spent, self.best = hero, trader, purse, state, spent, 0.0

    def gain(self, item):
        """(how much better he is with it, where). As the item page compares: without linings on either side."""
        hero = self.hero
        hero.bare = not RULES["lining"]["finds_compared_with_it"]
        now = hero.score(hero.totals())
        best = max((hero.gain(p, item, now), p) for p in (("ring_1", "ring_2") if item["slot"] == "ring" else (item["slot"],)))
        hero.bare = False
        return best

    def wear(self, item):
        better, place = self.gain(item)
        if place in self.hero.items:
            self.hero.took_off(place, self.hero.items[place])
        self.hero.worn[place], self.hero.items[place] = item["stats"], item
        self.best = max(self.best, better)

    def pay(self, what, price):
        self.purse["gold"] -= price
        self.spent.append((self.hero.level, what, price))

    def look_at_shelf(self):
        level = self.hero.level
        if self.state["level"] != level:
            self.state.update(level=level, shelf=self.trader.shelf(level))
        while True:
            can = [(self.gain(i)[0], n) for n, i in enumerate(self.state["shelf"])
                   if buy_price(i["rarity"], i["item_level"]) <= self.purse["gold"]]
            gain, at = max(can, default=(0, 0))
            if gain < smith.UPGRADE:
                return
            item = self.state["shelf"].pop(at)
            self.pay("shelf", buy_price(item["rarity"], item["item_level"]))
            self.wear(item)

    def can_keep(self, price):
        """Paid for, and the price of one piece renewed at the smith is still there."""
        return price + ASSUMED["keeps_base_prices"] * base_price(self.hero.level) <= self.purse["gold"]

    def move_linings(self):
        """Linings of pieces he took off go into what he wears there now."""
        for place, kind in list(self.hero.spare.items()):
            if self.can_keep(move_price(self.hero.level)):
                self.hero.items[place] = {**self.hero.items[place], "lining": kind}
                del self.hero.spare[place]
                self.pay("move", move_price(self.hero.level))

    def line(self, now, patience):
        """Lines the pieces he has worn for a while, the one that helps most first, and keeps some gold for the smith."""
        level, worn = self.hero.level, self.state["worn"]  # place: (base, since when), so a new base starts the wait again
        for place, item in self.hero.items.items():
            if worn.get(place, (None,))[0] is not item["base"]:
                worn[place] = (item["base"], now)
        price, hero = lining_price(level), self.hero
        waiting = hero.spare if move_price(level) < price else ()  # he doesn't buy what he can move for less
        while self.can_keep(price):
            before, best = hero.lasts(hero.totals(), hero.avoids), None
            for place in RULES["lining"]["slots"]:
                item = hero.items.get(place)
                if item is None or item.get("lining") or place in waiting or now - worn[place][1] < patience:
                    continue
                for kind, bonus in RULES["lining"]["kinds"].items():
                    gain = hero.lasts(added(hero.totals(), bonus), hero.avoids) / before
                    if best is None or gain > best[0]:
                        best = gain, place, kind
            if best is None:
                return
            hero.items[best[1]] = {**hero.items[best[1]], "lining": best[2]}
            hero.spare.pop(best[1], None)
            self.pay("lining", price)
            self.state["picks"].append((level, best[2]))


def probe(hero):
    """{(lining or dish, share of blows avoided): % longer he lasts} for five such linings, or the one dish. No others on him."""
    hero.bare = True
    plain, out = hero.totals(), {}
    hero.bare = False
    for things, times in ((RULES["lining"]["kinds"], len(RULES["lining"]["slots"])), (RULES["food"]["dishes"], 1)):
        for name, bonus in things.items():
            with_it = added(plain, {key: times * value for key, value in bonus.items()})
            for share in {*SHARES, hero.avoids}:
                out[name, share] = 100 * (hero.lasts(with_it, share) / hero.lasts(plain, share) - 1)
    return out


def watched(job):
    """One hero's life, as smith_sim.watched() has it, with a trader beside the smith."""
    hero_class, seed, kind = job
    ranks, a_minute = sim.RULES["mobs"]["ranks"], sim.RULES["levelling"]["campaign_kills_per_minute"]
    rng = random.Random(f"smith {hero_class} {seed}")  # the smith's own dice, the same as in smith_sim.py
    dice = random.Random(f"trader {sim.SEED} {hero_class} {seed}")
    forge, trader = smith.Smith(hero_class, rng), Trader(hero_class, dice)
    purse, state = {"gold": 0.0, "silver": 0}, {"level": 0, "shelf": [], "worn": {}, "picks": []}
    hero, log, spent, income, worn, held, probes = Customer(hero_class), [], [], [], {}, {}, {}
    smithed, kills_left, lined = 0, 0, {}
    minutes = went = better_at = 0.0

    def rarity_of(rank):
        odds = [w * (1 if name == "common" else sim.RANK_RARITY[rank]) for name, w in sim.RARITY.items()]
        return rng.choices(list(sim.RARITY), odds)[0]

    def watch(_, rank, items):
        nonlocal worn, minutes, went, better_at, kills_left, smithed
        kills_left -= 1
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
                visit.move_linings()
                visit.line(minutes, ASSUMED["lines_after_minutes"][kind])
                bought = max(bought, visit.best)
                if level >= ASSUMED["cook_from_level"] and kills_left <= 0 and purse["gold"] >= food_price(level):
                    kills_left = RULES["food"]["kills"]
                    visit.pay("food", food_price(level))
            if bought >= smith.UPGRADE:
                better_at = minutes
        log.append((minutes, level, rank, len(items), [], found or bought >= smith.UPGRADE, found))
        worn = dict(hero.worn)
        held[level], lined[level] = purse["gold"], sum("lining" in i for i in hero.items.values())
        if level + 1 in CHECKED and level + 1 not in probes:
            probes[level + 1] = probe(hero)

    sim.play((hero_class, seed, LAST), watch, lambda _: hero)
    return {"class": hero_class, "log": log, "spent": spent, "income": income, "strength": hero.strength, "purse": purse,
            "held": held, "probes": probes, "smithed": smithed, "picks": state["picks"], "lined": lined}


def run(pool, kind, heroes=HEROES):
    return list(pool.map(watched, [(c, i, kind) for c in sim.CLASSES for i in range(heroes)], chunksize=4))


# --- The tables ---------------------------------------------------------------------------------
def share_left(found):
    """Of all the gold they took in, the share they still hold at the end."""
    return statistics.mean(h["purse"]["gold"] for h in found) / statistics.mean(sum(e[2] for e in h["income"]) for h in found)


def own_share(found, plain, level, avoided=None):
    """% longer he lasts than without a trader, avoiding this share of the blows, or what his class avoids."""
    return 100 * (statistics.geometric_mean(a["strength"][level][AVOIDS[a["class"]] if avoided is None else avoided] /
                                            b["strength"][level][AVOIDS[b["class"]] if avoided is None else avoided]
                                            for a, b in zip(found, plain)) - 1)


def power(found, plain, level, avoided=None):
    """% stronger than without a trader: the geometric mean of damage and time alive."""
    damage = 1 + smith.stronger(found, plain, level, "damage") / 100
    return 100 * ((damage * (1 + own_share(found, plain, level, avoided) / 100)) ** 0.5 - 1)


def rooted(longer):
    """Time alive as power: the damage doesn't change."""
    return 100 * ((1 + longer / 100) ** 0.5 - 1)


def probed(found, thing, level, avoided=None, hero_class=None):
    """Median % longer alive with this, of all heroes or of one class."""
    return statistics.median(h["probes"][level][thing, AVOIDS[h["class"]] if avoided is None else avoided]
                             for h in found if hero_class in (None, h["class"]))


def in_act(found, key, what, act):
    """(mean gold, mean number of times) of these entries while he was in the act's levels."""
    _, first, last = act
    rows = [[e[2] for e in h[key] if first <= e[0] < last and e[1] == what] for h in found]
    return statistics.mean(sum(r) for r in rows), statistics.mean(len(r) for r in rows)


NAMES = {"none": "Never buys (the patient player of 0012)", "average": "**Average**",
         "hoarder": "Hoarder: buys nothing before level 50", "spender": "Spender: buys at once"}
SPOKEN = {"sheepskin": "Sheepskin", "waxed_linen": "Waxed linen", "combed_wool": "Combed wool",
          "bone_broth": "Bone broth", "salt_mutton": "Salt mutton", "herb_bannock": "Herb bannock"}
SPENT = ("smith", "shelf", "lining", "move", "food")


def table(found):
    plain, buyer = found["none"], next(k for k in found if k != "none")
    heroes, kinds, dishes = found[buyer], list(RULES["lining"]["kinds"]), list(RULES["food"]["dishes"])
    lines = [f"_Generated by `tools/design/gold_sim.py` from {len(plain)} simulated heroes of each kind. Do not edit by hand._", "",
             f"The {buyer} hero's gold (and how often he pays):", "",
             "| Act | Found | Sold | Smith | Shelf | New linings | Linings moved | Meals | Purse at its end |", "| --- " * 9 + "|"]
    for act in [*ACTS, ("Story", 1, LAST)]:
        cells = [f"{in_act(heroes, 'income', w, act)[0]:,.0f}" for w in ("piles", "sold")]
        cells += [f"{g:,.0f}" + (f" ({n:.1f})" if w != "smith" else "") for w in SPENT for g, n in [in_act(heroes, "spent", w, act)]]
        lines.append(f"| {act[0]} | " + " | ".join(cells) + f" | {statistics.mean(h['held'][act[2] - 1] for h in heroes):,.0f} |")
    lines += ["", "| The player | Gold left | Upgrades an hour from the floor, act 2 / 3 / 4 "
              "| Longest wait for an upgrade: usual / unluckiest 1 in 10 |", "| --- " * 4 + "|"]
    for kind, those in found.items():
        floors = [smith.an_hour(those, *act[1:])[0] for act in ACTS[1:]]
        usual, unlucky = smith.waits(those, smith.FROM, LAST)
        lines.append(f"| {NAMES[kind]} | {share_left(those):.0%} | " + " / ".join(f"{f:.1f}" for f in floors) +
                     f" | {usual:.0f} / {unlucky:.0f} min |")
    lines += ["", "Power against the hero who never buys: damage and time alive in his act's usual pack as one number, the root of "
              "their product. No meal.", "", "| The player | Blows he avoids | Level 15 | 30 | 45 | 60 |", "| --- " * 6 + "|"]
    for kind in [k for k in found if k != "none"]:
        for share in (*SHARES, None):
            label = "as his class does" if share is None else f"{share:.0%}"
            cells = [f"{power(found[kind], plain, lv, share):+.1f}%" for lv in CHECKED]
            lines.append(f"| {NAMES[kind]} | {label} | " + " | ".join(cells) + " |")
    lines += ["", "What five linings of one kind, or one dish, are worth in power at 0 / 50 / 70% of blows avoided (median):", "",
              "| | Level 15 | 30 | 45 | 60 |", "| --- " * 5 + "|"]
    for thing in (*kinds, *dishes):
        cells = [" / ".join(f"{rooted(probed(heroes, thing, lv, s)):.1f}" for s in SHARES) for lv in CHECKED]
        lines.append(f"| {SPOKEN[thing]} | " + " | ".join(cells) + " |")
    lines += ["", "The best lining, and the best dish, for each class at the share it avoids:", "",
              "| Class | Level 15 | 30 | 45 | 60 |", "| --- " * 5 + "|"]
    for cls in sim.CLASSES:
        cells = [", ".join(SPOKEN[max(things, key=lambda t: probed(heroes, t, lv, None, cls))] for things in (kinds, dishes))
                 for lv in CHECKED]
        lines.append(f"| {cls.capitalize()} ({AVOIDS[cls]:.0%}) | " + " | ".join(cells) + " |")
    picks = [k for h in heroes for _, k in h["picks"]]
    lines += ["", "Linings bought: " + ", ".join(f"{SPOKEN[k]} {picks.count(k) / max(len(picks), 1):.0%}" for k in kinds) +
              f". Of his {len(RULES['lining']['slots'])} places, lined at level 15 / 30 / 45 / 60: " +
              " / ".join(f"{statistics.mean(h['lined'][lv - 1] for h in heroes):.1f}" for lv in CHECKED) + ".", "",
              "Unlearning every skill point at decision 0001's rate (not charged now):", "",
              "| Level | One point | All of them | Average purse |", "| --- " * 4 + "|"]
    for level in (10, 20, 30, 40, 50, 59):
        lines.append(f"| {level} | {respec_price(1, level)} | {respec_price(level - 1, level):,} "
                     f"| {statistics.mean(h['held'][level] for h in heroes):,.0f} |")
    return "\n".join(lines)


def over_limits(found):
    """What makes a hero stronger than the spec allows: five linings of a kind, and the average hero's shopping."""
    out = []
    for share, most in LIMITS.items():
        for level in CHECKED:
            worth = {kind: rooted(probed(found["average"], kind, level, share)) for kind in RULES["lining"]["kinds"]}
            if len(found["average"]) >= STEADY:  # two groups of other heroes: with fewer, luck alone moves this by 2 points
                worth["the average hero"] = power(found["average"], found["none"], level, share)
            out += [f"{what} {value:+.1f}% at level {level}, {share:.0%} avoided" for what, value in worth.items() if value > most + 0.5]
    return out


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
    if over_limits(found):
        raise SystemExit("Too strong for spec 0016: " + "; ".join(over_limits(found)))
    old = SPEC.read_text()
    before, rest = old.split(MARK[0])
    new = before + MARK[0] + "\n" + text + "\n" + MARK[1] + rest.split(MARK[1])[1]
    if "--write" in args:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0016's tables are out of date. Run tools/design/gold_sim.py --write")


if __name__ == "__main__":
    main()
