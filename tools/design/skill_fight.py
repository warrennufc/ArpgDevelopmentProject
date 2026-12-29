"""The fight model behind skill_sim.py, which lists its assumptions."""

import heapq
import math

from skill_data import (BUFFS, BURST_REACH, FIXED, FOE_HIT, GREAT_BAND, GREAT_ROLLS, GREAT_WEAPON, GROUND,
                        HITS, LIGHT_CREDIT, NEEDS, OVERLOAD, POINT, SETUP, SHATTER, SHOT_TIME, SHOUTS, SIMULATED,
                        STAGGER_UP, WEAPON, WEAPON_HITS, WEAPON_ONLY, WINDOW, expected, scale)
from skill_rules import BOSS_TAKEN, CRIT_CAP, SPEED_CAP


class Target:
    def __init__(self, life):
        self.life = self.full = life
        self.dots, self.limit = {}, {}  # kind -> [rate, end, start, skill]; burst kind -> last time
        self.chill = self.shock = 0
        self.chill_end = self.shock_end = self.frozen = self.thaw = self.taken = self.sparks = self.ice = 0.0  # ice: seconds spent Frozen
        self.mark, self.hit_at, self.died, self.physical = None, -9.0, None, 1.0  # physical: share of Physical it takes


class Fight:
    """One build against n targets. life=None: they never die and the fight lasts `length` seconds.
    opts: at_most, the most enemies any attack hits; moving, the share of the time spent attacking; all_in, buffs and
    capstones in a fight that ends, as on a boss; no_capstone, none of those."""

    def __init__(self, data, build, gear="average", n=1, life=None, length=120.0, foe="", opts=(), boss=None):
        self.b, self.acts, self.n, self.foe, self.opts = build, data[build["class"]]["acts"], n, foe, dict(opts)
        self.cls, self.factor, self.base_w, self.base_t, self.spread = SETUP[build["setup"]]
        self.wand, self.finite, self.length = build["setup"] == "wand_focus", life is not None, length
        if "solo_basic" in self.opts:
            self.spread = (1,)
        level, self.points = build["level"], build["points"]
        self.boss = (n == 1 and life is None) if boss is None else boss
        self.core = min(5, 1 + level // 10)
        if gear == "great":
            weapon, attribute = WEAPON[build["setup"]][GREAT_BAND] * GREAT_WEAPON, GREAT_ROLLS + POINT["attribute"] * 59
        else:
            weapon = WEAPON[build["setup"]][0] * expected("weapon", level) * 1.04 ** (level - 1)
            attribute = expected("attribute", level)
        self.sp = weapon * self.factor
        spell = expected("spell", level) * self.opts.get("spell", 1) if self.cls == "mage" else 0
        self.inc = attribute * 0.5 + spell
        self.gear = {"crit_chance": expected("crit_chance", level), "speed": expected("speed", level),
                     "crit_damage": expected("crit_damage", level) - 100}
        self.targets = [Target(life if life else math.inf) for _ in range(n)]
        self.t, self.events, self.count, self.done, self.dealt = 0.0, [], 0, None, {}
        self.cd = {k: 0.0 for k in build["bar"]}
        self.win, self.presses = {}, {}  # skill -> end of its window, times pressed
        self.attacks = 0  # basics and skills that deal damage: life on hit heals once for each (#335)
        self.stacks = self.last_hit = self.basics = self.charge = self.spark = self.called = 0
        self.lit_until = self.lit_next = self.singing = self.refunded = 0.0  # Blood Up, the Song, Answering Thunder
        self.sung, self.touched = -1, {}  # last second of the Song answered; one-skill bonus -> damage it touched
        self.up = {k: 0.0 for k in WINDOW}
        self.effects = data[build["class"]]["effects"]
        self.rows = [r for r in self.effects if self.active(r)]

    def rank(self, k):
        return self.core if k in self.acts and self.acts[k]["tier"] == 0 else self.points.get(k, 0)

    def active(self, row):
        k = row["id"]
        if not self.rank(k) or k in SIMULATED or (k in self.acts and k not in self.b["bar"]):
            return False
        if any(k in ids and self.b["setup"] != w for w, ids in WEAPON_ONLY.items()):
            return False
        return k not in NEEDS or bool(NEEDS[k] & set(self.b["bar"]))

    def active_id(self, k):
        return any(r["id"] == k for r in self.rows)

    def passive(self, k, stat=None):
        """Value of a SIMULATED row at the rank taken, 0 when not learned or not usable with this weapon."""
        if not self.rank(k):
            return 0.0
        row = next(r for r in self.effects if r["id"] == k and stat in (None, r["stat"]))
        return scale(row["r1"], row["rmax"], self.rank(k), 5 if k in self.acts else 3)

    def on(self, k):
        return self.win.get(k, -1) > self.t

    def stat(self, stat, skill=None):
        total = 0.0
        for r in self.rows:
            if r["stat"] != stat or (r["id"] in WEAPON_HITS and skill and self.tag(skill) in ("trap", "self")):
                continue
            if r["id"] == "held_breath" and (skill == "basic" or self.tag(skill) not in ("melee", "ranged")):
                continue
            value = scale(r["r1"], r["rmax"], self.rank(r["id"]), 5 if r["id"] in self.acts else 3)
            if r["id"] == "beacon_arrow":  # only arrows; the crit damage grows with Steady Aim
                value *= self.on("beacon_arrow") * (self.aim() / 30 if stat == "crit_damage" else 1)
            elif r["id"] in WINDOW and stat not in ("dr", "heal"):
                value *= self.on(r["id"]) * (0.85 if r["id"] == "red_harvest" else 1)
            elif r["id"] == "no_quarter" and self.finite:
                value *= self.focus().life < 0.35 * self.focus().full
            elif r["id"] == "lone_tree" and self.finite:
                value *= 0.8 if self.n == 1 or sum(self.t - y.hit_at < 3 for y in self.targets) <= 1 and len(self.alive()) == 1 else 0
            else:
                value *= r["up_boss"] if self.n == 1 else r["up_pack"]
            total += value
        return total

    def tag(self, skill):
        return "melee" if skill == "basic" else self.acts[skill]["tag"].split("_")[0]

    def alive(self):
        """The enemies the hero can hit: all of them, or the first `at_most`."""
        return [x for x in self.targets if x.life > 0][:self.opts.get("at_most")]

    def focus(self):
        live = self.alive()
        return live[0] if live else self.targets[0]

    def aim(self):
        share = self.opts.get("aim", 1) * (0.7 if self.n == 1 else 0.5)
        return 30 * share * (min(1, self.t / 1.5) if self.finite else 1) if self.b["setup"] == "bow" else 0

    def speed(self):
        s = self.gear["speed"] + self.stat("speed") + 3 * self.momentum()
        if self.momentum(True):
            s += self.passive("the_heavy_road", "speed") * 0.9
        return 1 + min(SPEED_CAP, s) / 100

    def momentum(self, full=False):
        if self.cls != "warrior" or "no_momentum" in self.opts:
            return 0
        n = self.stacks if self.t - self.last_hit < 2 else 0
        return (n >= 5) if full else n * 0.9

    def crit(self, chance, skill):
        """Average damage factor of a crit chance, in points."""
        return 1 + min(100, chance) / 100 * (self.gear["crit_damage"] + self.stat("crit_damage", skill)) / 100

    def source(self, skill, dot=False, extra=0):
        """Everything on the hero's side: bonuses, multipliers and expected crit. Fixed at the press."""
        inc = self.inc + self.stat("inc_damage", skill) + self.stat("inc_skill:" + skill) + 4 * self.momentum()
        if self.momentum(True):
            inc += self.passive("the_heavy_road", "inc_damage") * 0.9
        inc += extra
        more = 1 + self.stat("more_damage", skill) / 100
        more *= 1 + self.stat("inc_dot") / 100 if dot else 1  # #149: multiplies the damage over time when it lands
        if sum(self.on(s) for s in SHOUTS) >= 2:
            more *= 1 + self.passive("two_voices") / 100
        crit = self.gear["crit_chance"] + self.aim() + self.stat("crit_chance", skill)
        if self.focus().dots.get("bleed", [0, 0])[1] > self.t:
            crit += self.passive("open_veins")
        return (1 + inc / 100) * more * (1 if dot else self.crit(min(CRIT_CAP, crit), skill))

    def one_skill(self, k):
        """Called Stroke and Blood Up: bonuses for one damaging skill, which uses them up."""
        found = {}
        if k == "basic" or not sum(self.amounts(k)):
            return found
        if self.called > self.t and k not in SHOUTS:
            found["called_stroke"], self.called = self.passive("called_stroke"), 0
        if self.lit_until > self.t and self.acts[k]["tier"] < 5:
            found["blood_up"], self.lit_until = self.passive("blood_up"), 0
        return found

    def victim(self, x, skill, element):
        """Everything on the target's side, read when the damage lands."""
        m, burn = 1.0, x.dots.get("ignite")
        lit = burn and burn[1] > self.t
        if lit and self.t - burn[2] >= 3:
            m *= 1 + self.passive("deep_burn") / 100
        if x.frozen > self.t or (x.chill >= 30 and x.chill_end > self.t):
            m *= 1 + self.passive("brittle") / 100
        if element in ("physical", "bleed"):
            m *= x.physical
        taken = 5 * x.shock if x.shock_end > self.t else 0
        taken += self.passive("fear_feeds") * (1 if self.on("keening") else STAGGER_UP)
        taken += self.passive("snare_trap", "taken") if x.taken > self.t else 0
        if self.foe == "resistant" and element == self.main_element():
            m *= 0.6
        return m * (1 + taken / 100)

    def main_element(self):
        if self.cls == "mage":
            return {"long_burn": "fire", "icebreaker": "frost", "flint_and_steel": "fire"}.get(self.b["build"], "lightning")
        return "fire"

    def hurt(self, x, amount, key):
        if self.foe == "boss":
            amount *= BOSS_TAKEN
        amount = min(amount, x.life) if self.finite else amount
        x.life -= amount
        self.dealt[key] = self.dealt.get(key, 0) + amount
        if self.finite and x.life <= 1e-6 and amount > 0:
            x.life, x.died = 0, self.t
            burn = x.dots.get("ignite")
            for y in self.alive():
                if burn and burn[1] > self.t and y.dots.get("ignite", [0, 0])[1] <= self.t:
                    y.dots["ignite"] = [burn[0], burn[1], self.t, burn[3]]
            if self.on("bloodrush"):
                for k in self.cd:
                    self.cd[k] -= k != "bloodrush"
            if not self.alive() and self.done is None:
                self.done = self.t

    def direct(self, x, pct, skill, mult, element, heavy, n=1):
        if self.foe == "armoured" and element == "physical":
            pct *= 1 - 0.9 * 4 / (4 + 5 * pct / n / 100)
        if self.foe == "nimble" and not heavy and skill not in GROUND:
            pct *= 0.8
        self.hurt(x, pct / 100 * self.sp * mult * self.victim(x, skill, element), skill)

    def dot(self, x, kind, pct, seconds, skill, mult):
        rate, old = pct / 100 * self.sp / seconds * mult, x.dots.get(kind)
        running = old and old[1] > self.t
        if not running or rate * seconds >= old[0] * (old[1] - self.t) * 0.999:  # most damage left wins
            x.dots[kind] = [rate, self.t + seconds, old[2] if running else self.t, skill]

    def advance(self, to):
        """Runs the damage over time and the scheduled hits up to `to`."""
        while self.t < to and self.done is None:
            nxt = min(to, self.events[0][0]) if self.events else to
            nxt = min(nxt, self.t + 0.25)
            step = nxt - self.t
            if step > 0:
                for x in self.alive():
                    for kind, d in list(x.dots.items()):
                        span = min(step, d[1] - self.t)
                        if span > 0:
                            el = {"ignite": "fire", "pyre": "fire", "sun": "fire", "wither": "chaos",
                                  "poison": "chaos"}.get(kind, "bleed")
                            self.hurt(x, d[0] * span * self.victim(x, d[3], el), "ignite" if kind == "ignite" else d[3])
                            if kind == "ignite" and self.on("second_sun"):
                                d[1] += step
                for k in self.up:
                    self.up[k] += step * self.on(k)
                self.t = nxt
            while self.events and self.events[0][0] <= self.t + 1e-9 and self.done is None:
                heapq.heappop(self.events)[2]()

    def at(self, delay, call):
        self.count += 1
        heapq.heappush(self.events, (self.t + delay, self.count, call))

    # --- Mage reactions -------------------------------------------------------------------------
    def burst(self, x, kind, pct, mult, element):
        live = self.alive()
        i = live.index(x) if x in live else 0
        for y in (live[i:] + live[:i])[: 1 if "solo_burst" in self.opts else BURST_REACH[kind]]:
            if self.t - y.limit.get(kind, -9) >= 2:
                y.limit[kind] = self.t
                self.hurt(y, pct / 100 * self.sp * mult * self.victim(y, kind, element), kind)

    def freeze(self, x, mult):
        if x.chill_end > self.t and x.chill >= 30 and x.frozen <= self.t:
            if self.t >= x.thaw:
                gap = 6 if self.boss else (1 if self.on("long_winter") else 3)
                x.frozen = self.t + (0.75 if gap == 6 else 1.5)
                x.thaw, x.chill = x.frozen + gap, 0
                x.ice += x.frozen - self.t
            elif self.rank("cold_patience") and self.t - x.limit.get("patience", -9) >= 2:
                x.limit["patience"] = self.t
                pct = self.passive("cold_patience")
                self.hurt(x, pct / 100 * self.sp * mult * self.victim(x, "patience", "frost"), "patience")

    def chance(self, skill):
        return self.gear["crit_chance"] + self.stat("crit_chance", skill)

    def react(self, x, skill, element, heavy, mult, cast):
        hit = False
        plain = mult / self.crit(self.chance(skill), skill)  # bursts do not crit
        if x.frozen > self.t and heavy:
            x.thaw -= x.frozen - self.t
            x.ice -= x.frozen - self.t
            x.frozen, hit = self.t, True
            x.mark = None
            self.shatter(x, 1, plain, mult)
        elif x.frozen > self.t and element == "lightning" and self.rank("black_ice") and not x.mark:
            x.mark = end = [x.frozen]
            self.at(x.frozen - self.t, lambda: self.late(x, end, plain, mult, skill, cast))
        burn = x.dots.get("ignite")
        lit = burn and burn[1] > self.t
        star = skill == "starfall" and x.shock >= 3 and x.shock_end > self.t
        if element == "lightning" and (lit or star) and self.t - x.limit.get("overload", -9) >= 2:
            hit = True
            if lit and not self.on("second_sun"):
                burn[1] = self.t
            self.burst(x, "overload", OVERLOAD, plain, "fire")
            if lit and self.rank("struck_flint"):
                for y in self.alive():
                    if y.dots.get("ignite", [0, 0])[1] <= self.t:
                        y.dots["ignite"] = [burn[0] * self.passive("struck_flint") / 100, self.t + 4, self.t, "ignite"]
        elif skill == "fireball" and lit and self.rank("whin_fire"):
            burn[1] = self.t if not self.on("second_sun") else burn[1]
            self.burst(x, "whin", self.passive("whin_fire"), plain, "fire")
        if hit:
            self.thunder(skill, cast)

    def late(self, x, end, plain, mult, skill, cast):
        if x.mark is end and x.life > 0:
            x.mark = None
            self.shatter(x, self.passive("black_ice") / 100, plain, mult)
            self.thunder(skill, cast)

    def shatter(self, x, share, plain, mult):
        self.burst(x, "shatter", SHATTER * share, plain, "frost")
        if self.on("long_winter"):
            others = [y for y in self.alive() if y is not x] or [x]
            for i in range(3):
                y = others[i % len(others)]
                self.at(0.2, lambda y=y: self.strike(y, 60, "long_winter", mult, 1, set(), 2, True, True))

    def thunder(self, skill, cast):
        if "thunder" not in cast and self.rank("answering_thunder"):
            cast.add("thunder")
            self.refunded += self.passive("answering_thunder")
            for k in self.cd:
                self.cd[k] -= self.passive("answering_thunder") * (k != skill)

    def strike(self, x, pct, skill, mult, n, cast, chill=0, freeze=False, shard=False):
        """One hit of a skill or basic on one enemy, with everything it sets off."""
        if x.life <= 0:
            return
        a = self.acts.get(skill, {"element": "physical", "weight": "light"})
        element, heavy = a["element"], a["weight"] == "heavy" and not shard
        if skill == "basic":
            element = "lightning" if self.spark else "physical"
            mult *= 1 + (self.passive("first_frost") / 100 if x.chill_end > self.t else 0)
        x.hit_at = self.t
        self.direct(x, pct, skill, mult, element, heavy, n)
        if self.cls != "mage":
            return
        self.react(x, skill, element, heavy, mult, cast)
        spell = self.passive("firebrand", "utility") if self.on("firebrand") else 0
        if element == "lightning":
            x.shock = 3 if skill == "static_field" else min(3, (x.shock if x.shock_end > self.t else 0) + 1)
            x.shock_end = self.t + 3
            x.sparks += self.chance(skill) / 100 if self.rank("struck_tinder") else 0
            if x.sparks >= 1:
                x.sparks -= 1
                self.dot(x, "ignite", self.passive("struck_tinder", "utility"), 4, "ignite", self.source("fireball", True))
        if spell and (skill != "basic" or self.rank("firebrand") >= 3):
            self.dot(x, "ignite", spell, 4, "ignite", self.source("fireball", True))
        if chill:
            top = 20 if skill == "basic" else 30
            x.chill = max(x.chill, min(top, (x.chill if x.chill_end > self.t else 0) + 10 * chill))
            x.chill_end = max(x.chill_end, self.t + (6 if skill == "basic" and self.rank("first_frost") >= 3 else 4))
        if freeze:
            self.freeze(x, mult / self.crit(self.chance(skill), skill))

    # --- Rotation -------------------------------------------------------------------------------
    def cast_time(self, k):
        a, fast = self.acts[k], self.speed() / (0.85 if self.wand else 1)
        total, fixed = a["windup"] + a["recovery"], FIXED.get(k, 0)
        wind = a["windup"] if k in FIXED and k != "hold_the_line" else a["windup"] / fast
        return wind, fixed + (total - fixed) / fast

    def reach(self, k):
        n = self.acts[k]["targets"] + 0.5 * (k == "sundering_strike" and self.rank(k) >= 3)  # its second circle
        return min(len(self.alive()), n * (0.9 if self.wand and n >= 3 else 1))

    def amounts(self, k):
        a, r = self.acts[k], self.rank(k)
        cut = LIGHT_CREDIT.get(a["tree"], 1) if "light" in self.opts else 1
        direct = scale(a["dmg_r1"], a["dmg_r5"], r, 5)
        return direct * cut, scale(a["dot_r1"], a["dot_r5"], r, 5) * cut

    def value(self, k):
        """Rough damage per second of casting, for the greedy choice only."""
        direct, dot = self.amounts(k)
        x, a = self.focus(), self.acts[k]
        kind = self.kind(k)
        if dot and x.dots.get(kind, [0, 0])[1] > self.t:
            dot *= 1 - min(1, (x.dots[kind][1] - self.t) / a["dot_s"])
        n = self.reach(k)
        worth = n * (direct + dot)
        wind, total = self.cast_time(k)
        if self.cls == "mage":
            burn = x.dots.get("ignite", [0, 0])[1] > self.t and self.t - x.limit.get("overload", -9) >= 2
            worth += len(self.alive()) * OVERLOAD * (a["element"] == "lightning" and burn)
            land = self.t + wind + (0.2 if k in ("fireball", "frost_shard") else 0)
            worth += len(self.alive()) * SHATTER * (a["weight"] == "heavy" and x.frozen > land)
        return worth / total

    def kind(self, k):
        poison = k == "caltrops" and self.rank("yew_dipped")
        return {"pyre": "pyre", "second_sun": "sun", "envenom": "wither", "caltrops": "poison" if poison else "bleed",
                "headlong": "bleed", "bloodrush": "bleed"}.get(k, "ignite")

    def choose(self):
        ready = [k for k in self.cd if self.cd[k] <= self.t + 1e-9]
        small = self.finite and not self.boss and "all_in" not in self.opts
        if small or "no_capstone" in self.opts:
            ready = [k for k in ready if self.acts[k]["tier"] < 5]
        if not small:
            for k in ready:
                if k in BUFFS and not (k in SHOUTS and self.on(k)):
                    return k
        best, top = "basic", 100 / self.factor * sum(self.spread[:len(self.alive())]) / self.base_t * self.speed()
        for k in ready:
            if sum(self.amounts(k)) and self.value(k) > top:
                best, top = k, self.value(k)
        return best

    def press(self, k):
        shares = [1.0] * 5
        self.presses[k] = self.presses.get(k, 0) + (k != "basic")
        if k == "basic":
            wind, total = self.base_w / self.speed(), self.base_t / self.speed()
            shares, direct, dot, hits = self.spread, 100 / self.factor, 0, (1, 0, 0)
        else:
            wind, total = self.cast_time(k)
            self.cd[k] = self.t + self.acts[k]["cd"] / (1 + min(40, self.stat("cdr")) / 100)
            n = self.reach(k)
            shares = [1.0] * int(n) + ([n - int(n)] if n % 1 > 1e-6 else [])
            direct, dot = self.amounts(k)
            if k == "hold_the_line" and self.n > 1:
                direct *= 320 / 250  # a pack fills all three blocks
            hits = HITS.get(k, (1, 0, 0))
        self.attacks += k == "basic" or (direct > 0 and self.tag(k) != "trap")
        far = 0.25 if k not in HITS and self.b["setup"] in ("bow", "staff", "wand_focus") else 0
        cast, singles = set(), self.one_skill(k)
        extra = sum(singles.values())
        mult = self.source(k, extra=extra)
        dot_mult = self.source(k, True, extra) if dot else 1
        for one in singles:
            full = (direct * mult + dot * dot_mult) * sum(shares) / 100 * self.sp
            self.touched[one] = self.touched.get(one, 0) + full
        if k == "song_of_the_fallen_legion":
            direct = 0  # its cuts come from the hits that follow
        for i in range(hits[0]):
            self.at(wind + far + hits[1] + i * hits[2],
                    lambda i=i: self.land(k, shares, direct / hits[0], dot if i == 0 else 0, mult, dot_mult, cast, hits[0], i))
        end = self.t + total
        self.advance(self.t + wind)
        if k in SHOUTS:
            if self.on("song_of_the_fallen_legion"):
                self.rank_of_axes()
            elif k == "song_of_the_fallen_legion":
                self.singing, self.sung = self.t, -1
            self.called = self.t + 4
            if self.rank("deep_lungs"):
                self.cd[k] -= self.passive("deep_lungs") * 5
        if k in WINDOW and k not in ("snare_trap",):
            longer = 2 if k == "battle_shout" and self.rank(k) >= 3 else 0
            self.win[k] = self.t + WINDOW[k] + longer + (0.3 if k == "beacon_arrow" else 0)
        if k == "blackpowder_keg" and self.active_id("fowlers_line"):  # its own arrow sets it off
            share = next(r["up_boss" if self.n == 1 else "up_pack"] for r in self.rows if r["id"] == "fowlers_line")
            end += SHOT_TIME * share / self.speed()
        if "cancel" in self.opts and k != "basic" and k not in HITS:
            end = min(end, max(self.t + 0.05, min([c for j, c in self.cd.items() if j != k and sum(self.amounts(j))] or [end])))
        self.advance(end)

    def land(self, k, shares, direct, dot, mult, dot_mult, cast, n, i):
        live = self.alive()
        if k in ("spark_lash", "ember_bolt"):  # Lash seeks fire, Ember Bolt what is not burning
            live.sort(key=lambda x: (x.dots.get("ignite", [0, 0])[1] > self.t) != (k == "spark_lash"))
        if not live:
            return
        if k == "basic":
            if self.charge and self.charge <= self.t:
                self.charge = self.basics = 0
            self.spark = self.charge > self.t and any(self.lit(x) or x.frozen > self.t for x, _ in zip(live, shares))
            if self.spark:
                self.charge = self.basics = 0
            elif self.rank("restless_glass") and not self.charge:
                self.basics += 1
                if self.basics >= round(self.passive("restless_glass")):
                    self.charge, self.basics = self.t + 6, 0
            for j in self.cd:
                self.cd[j] -= 0.25
        if self.cls == "warrior" and direct and k not in SHOUTS and k != "the_last_gate":
            self.gain(2 if k == "cleave" else 1)
            if self.stacks >= 5 and self.rank("blood_up") and self.t >= self.lit_next:
                self.lit_until, self.lit_next = self.t + 3, self.t + 8
            second = int(self.t - self.singing)
            if self.on("song_of_the_fallen_legion") and second > self.sung:
                self.sung = second
                self.at(0.4, self.rank_of_axes)
        if k == "fireball" and self.rank(k) >= 3 and (self.lit(live[0]) or live[0].frozen > self.t):
            n4 = min(len(live), 4 * (0.9 if self.wand else 1))
            shares = [1.0] * int(n4) + ([n4 - int(n4)] if n4 % 1 > 1e-6 else [])
        chill = {"frost_shard": 2, "hoar_ring": 2, "long_winter": 2}.get(k, 0)
        freeze = k == "hoar_ring" or (k == "frost_shard" and self.rank(k) >= 3)
        for j, (x, share) in enumerate(zip(live, shares)):
            old = x.dots.get("bleed")
            if k == "headlong" and self.rank(k) >= 3 and old and old[1] > self.t:
                self.hurt(x, old[0] * (old[1] - self.t) * self.victim(x, k, "bleed"), k)
                old[1] = self.t
            if direct:
                late = k == "hoar_ring"  # it Freezes on the way back, 0.4 s later
                cold = self.rank("first_frost") >= (1 if j == 0 else 2) if k == "basic" else chill
                self.strike(x, direct * share, k, mult, n, cast, cold, freeze and not late)
                if late:
                    self.at(0.4, lambda x=x: x.life > 0 and self.freeze(x, mult / self.crit(self.chance(k), k)))
            if dot and (k != "fireball" or j == 0):
                self.dot(x, self.kind(k), dot * share, self.acts[k]["dot_s"], k, dot_mult)
            if k == "snare_trap":
                x.taken = self.t + 5
        if k == "pyre":
            for step in range(1, 11):
                self.at(0.5 * step, self.share_fire)
        if k == "second_sun":
            for step in range(0, 10):
                self.at(step, lambda: [self.dot(x, "ignite", 40, 4, "ignite", dot_mult) for x in self.alive()
                                       if x.dots.get("ignite", [0, 0])[1] <= self.t])

    def lit(self, x):
        return x.dots.get("ignite", [0, 0])[1] > self.t

    def gain(self, stacks):
        self.stacks = min(5, (self.stacks if self.t - self.last_hit < 2 else 0) + stacks)
        self.last_hit = self.t

    def struck(self):
        """The hero is hit or blocks a hit: Rooted Oak."""
        self.gain(self.rank("rooted_oak") - 1)
        self.at(FOE_HIT["boss" if self.boss else "mob" if self.n == 1 else "pack"], self.struck)

    def rank_of_axes(self):
        """One cut of the Song, with the hero's bonuses as it lands."""
        k = "song_of_the_fallen_legion"
        mult = self.source(k)
        for x, _ in zip(self.alive(), range(int(self.acts[k]["targets"]))):
            self.strike(x, self.amounts(k)[0] / 10, k, mult, 1, set())

    def share_fire(self):
        lit = [x.dots["ignite"] for x in self.alive() if x.dots.get("ignite", [0, 0])[1] > self.t]
        for x in self.alive():
            if lit and x.dots.get("ignite", [0, 0])[1] <= self.t:
                best = max(lit)
                x.dots["ignite"] = [best[0], best[1], self.t, "ignite"]

    def run(self):
        if self.rank("rooted_oak") and self.cls == "warrior":
            self.at(1.0, self.struck)
        while self.done is None and self.t < (600 if self.finite else self.length):
            began = self.t
            self.press(self.choose())
            self.advance(self.t + (self.t - began) * (1 / self.opts.get("moving", 1) - 1))
        self.total = sum(self.dealt.values())
        self.dps = self.total / max(self.t, 1e-9) * (self.opts.get("walk", 1) if self.cls == "warrior" else 1)
        return self
