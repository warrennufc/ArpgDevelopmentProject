extends RefCounted
## Reference implementation of spec 0009: every status effect on one target,
## hero or enemy. Damage itself, Bleed, Ignite and Wither follow combat_math.gd.
## Numbers come from data/combat/status_effects.json (`s`) and
## data/balance/fundamentals.json (`f`). Gameplay ports this into scripts/.

const PATH := "res://data/combat/status_effects.json"
const Maths := preload("res://tools/design/fundamentals/combat_math.gd")
## A timer this close to its end has ended, so 1.5 s is 90 ticks and not 91.
const TINY := 0.0001

var s: Dictionary
var f: Dictionary
## The row of `targets` this body follows, and its name.
var row: Dictionary
var kind: String

var stagger_points := 0.0
var chill_steps := 0
var shock_stacks := 0
## What holds the target now: "", "freeze", "stagger" or "stun".
var helpless := ""
## The last hit would have Frozen the target but for a rest or another hold.
var freeze_denied := false

## Seconds left, by name.
var _left := {}
var _since_filled := 0.0


func _init(target_kind: String, status := {}, fundamentals := {}) -> void:
	s = status if not status.is_empty() else load_table()
	f = fundamentals if not fundamentals.is_empty() else Maths.load_tunables()
	kind = target_kind
	row = s["targets"][kind]


static func load_table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH))


## Whether a damage type is a big enough part of the hit to have its effect.
## parts is the attack's average damage, so luck with a roll never decides it.
static func counts(table: Dictionary, parts: Dictionary, type: String) -> bool:
	var total := 0.0
	for part: float in parts.values():
		total += part
	var share: float = table["type_counts_from_pct_of_average_hit"] / 100.0
	return parts.get(type, 0.0) > 0.0 and parts[type] >= total * share - TINY


func seconds_left(what: String) -> float:
	return _left.get(what, 0.0)


func is_free() -> bool:
	return helpless == ""


## One landed hit (not a dodged one, and not a damage over time tick).
##   parts: average damage per type, before the target's defences
##   weight: "light", "medium" or "heavy" (for an enemy's attack: tagged heavy)
##   ignited: the target burns. stagger_pct: from the weapon
##   freezes, staggers: the skill says so
##   stuns: a talent, item or skill makes this very hit Stun (as a rule, on its crit)
##   no_points: this cast has already filled this target's bar
##   hold_seconds, chill_seconds, chill_steps, chill_up_to, shock_stacks: a
##   skill's own number, if its card has one
## Returns what started, named as in hit_feedback.json, in order.
func hit(h: Dictionary) -> Array[String]:
	var events: Array[String] = []
	var parts: Dictionary = h["parts"]
	freeze_denied = false
	# 1. Reactions, with what was there before this hit.
	if kind != "hero":
		if helpless == "freeze" and h["weight"] == "heavy" and _ready("shatter"):
			_end_helpless()
			_burst("shatter", events)
		if h.get("ignited", false) and counts(s, parts, "lightning") and _ready("overload"):
			_burst("overload", events)
	# 2. What the hit leaves behind.
	var shocks: int = h.get("shock_stacks", 1 if counts(s, parts, "lightning") else 0)
	if shocks > 0:
		shock_stacks = mini(shock_stacks + shocks, int(f["status"]["shock_max_stacks"]))
		_left["shock"] = f["status"]["shock_duration_seconds"]
	if counts(s, parts, "chaos"):
		_left["blind"] = s["blind"]["seconds"]
	var chills: int = h.get("chill_steps", 1 if counts(s, parts, "frost") else 0)
	if chills > 0 and helpless != "freeze":
		var most: int = h.get("chill_up_to", int(s["chill"]["max_steps"]))
		chill_steps = maxi(chill_steps, mini(chill_steps + chills, most))
		_left["chill"] = maxf(seconds_left("chill"), h.get("chill_seconds", s["chill"]["seconds"]))
	var filled := _fill(h)
	# 3. At most one thing takes control, the longest first.
	if h.get("freezes", false) and chill_steps >= int(s["chill"]["max_steps"]):
		if _hold("freeze", h, events):
			chill_steps = 0
			_left.erase("chill")
		else:
			freeze_denied = true
	var bar: float = row["stagger_bar"]
	if filled and stagger_points >= bar and _hold("stagger", h, events):
		stagger_points = 0.0
	if h.get("stuns", false):
		_hold("stun", h, events)
	return events


## One physics tick, before the hits of that tick.
func tick(delta: float) -> void:
	for what: String in _left.keys():
		_left[what] -= delta
		if _left[what] <= TINY:
			_left.erase(what)
	if helpless != "" and not _left.has(helpless):
		_end_helpless()
	if not _left.has("chill"):
		chill_steps = 0
	if not _left.has("shock"):
		shock_stacks = 0
	var rules: Dictionary = s["stagger"]
	_since_filled += delta
	if helpless != "" or _left.has("rest_any") or _left.has("rest_stagger"):
		_since_filled = 0.0
	if _since_filled > rules["drain_after_seconds"] + TINY:
		var lost: float = row["stagger_bar"] * rules["drain_pct_per_second"] / 100.0 * delta
		stagger_points = maxf(0.0, stagger_points - lost)


## Percent to add to move, attack and cast speed. Never to a dodge or a cooldown.
func speed_pct() -> float:
	var slow: float = chill_steps * s["chill"]["slow_pct_per_step"]
	if kind == "boss":
		slow = minf(slow, f["status"]["boss_slow_cap_pct"])
	return -slow


## Another enemy's Shatter or Overload reaches this one. False when a burst of
## that kind hurt it less than 2 s ago: then it does nothing.
func take_burst(burst: String) -> bool:
	if _left.has("hurt_" + burst):
		return false
	_left["hurt_" + burst] = s["burst"]["same_kind_rest_seconds"]
	return true


func _fill(h: Dictionary) -> bool:
	if row["stagger_bar"] <= 0.0 or helpless != "" or h.get("no_points", false):
		return false
	var rules: Dictionary = s["stagger"]
	var points := 0.0
	if h.get("staggers", false):
		points = row["stagger_skill_points"]
	elif h["weight"] == "heavy" or counts(s, h["parts"], "physical"):
		points = rules["points"][h["weight"]] * (1.0 + h.get("stagger_pct", 0.0) / 100.0)
	if points <= 0.0:
		return false
	stagger_points = minf(stagger_points + points, row["stagger_bar"])
	_since_filled = 0.0
	return true


func _hold(what: String, h: Dictionary, events: Array[String]) -> bool:
	if helpless != "" or _left.has("rest_any") or _left.has("rest_" + what):
		return false
	if row["only_heavy_attacks_hold"] and h["weight"] != "heavy":
		return false
	helpless = what
	_left[what] = h.get("hold_seconds", row["seconds"][what])
	events.append(what)
	return true


func _end_helpless() -> void:
	_left["rest_any"] = row["any_rest"]
	_left["rest_" + helpless] = row["same_rest"][helpless]
	_left.erase(helpless)
	helpless = ""


func _ready(burst: String) -> bool:
	return not _left.has("rest_" + burst)


func _burst(burst: String, events: Array[String]) -> void:
	_left["rest_" + burst] = s["burst"]["same_kind_rest_seconds"]
	events.append(burst)
