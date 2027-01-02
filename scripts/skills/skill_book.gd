class_name SkillBook
extends RefCounted
## The three skill trees of one class and the points a hero put in them
## (docs/design/skills/README.md). Data: data/skills/trees.json.

signal changed

const DATA := "res://data/skills/trees.json"
const SLOTS := 5

static var _data := {}

var hero_class: String
var trees: Array = []
var skills := {}
## Points spent, by skill id. The core skill costs none and is not in here.
var points := {}
## Skill ids on the five slots of the bar, &"" for an empty one.
var bar: Array[StringName] = [&"", &"", &"", &"", &""]
var level := 1


func _init(for_class: String, at_level := 1) -> void:
	hero_class = for_class
	level = at_level
	var mine: Dictionary = data()["classes"][for_class]
	trees = mine["trees"]
	for skill: Dictionary in mine["skills"]:
		skills[StringName(skill["id"])] = skill
	bar[0] = core()["id"]


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


## The name of a tree by its id, empty for none.
static func tree_name(tree: String) -> String:
	for hero: String in data()["classes"]:
		for one: Dictionary in data()["classes"][hero]["trees"]:
			if one["id"] == tree:
				return one["name"]
	return ""


func core() -> Dictionary:
	return skills.values()[0]


## The skills of a tree, in the order they open.
func of_tree(tree: String) -> Array:
	return skills.values().filter(func(skill: Dictionary) -> bool: return skill["tree"] == tree)


func rank(id: StringName) -> int:
	if skills[id]["kind"] == "core":
		var reached := 0
		for needed: float in data()["core_rank_levels"]:
			reached += int(level >= needed)
		return reached
	return points.get(id, 0)


func points_in(tree: String) -> int:
	var sum := 0
	for skill: Dictionary in of_tree(tree):
		sum += int(points.get(StringName(skill["id"]), 0))
	return sum


## One point for every level after the first.
func points_left() -> int:
	var spent := 0
	for id: StringName in points:
		spent += int(points[id])
	return level - 1 - spent


## He reached this level: each one brings a point, some lift the core skill.
func reach_level(new_level: int) -> void:
	level = new_level
	changed.emit()


func points_to_open(tier: int) -> int:
	return int(data()["tier_points"][tier - 1])


## Why no point can go in, in the player's words; empty when one can.
func refusal(id: StringName) -> String:
	var skill: Dictionary = skills[id]
	if skill["kind"] == "core":
		return "Grows by itself at levels 10, 20, 30 and 40"
	if rank(id) >= int(skill["ranks"]):
		return "Full"
	var missing := points_to_open(int(skill["tier"])) - points_in(skill["tree"])
	if missing > 0:
		return "Needs %d more point%s in this tree" % [missing, "" if missing == 1 else "s"]
	if skill["kind"] == "capstone" and level < int(data()["capstone_level"]):
		return "Needs level %d" % int(data()["capstone_level"])
	if points_left() <= 0:
		return "No points left"
	return ""


func is_open(id: StringName) -> bool:
	return refusal(id) in ["", "No points left", "Full"] or skills[id]["kind"] == "core"


func spend(id: StringName) -> bool:
	if refusal(id) != "":
		return false
	points[id] = rank(id) + 1
	if can_go_on_bar(id) and id not in bar:
		var free := bar.find(&"")
		if free >= 0:
			bar[free] = id
	changed.emit()
	return true


func can_go_on_bar(id: StringName) -> bool:
	return skills[id]["kind"] != "passive" and rank(id) > 0


## Puts a skill on a slot; one already on the bar changes places.
func put_on_bar(id: StringName, place: int) -> bool:
	if not can_go_on_bar(id):
		return false
	var before := bar.find(id)
	if before >= 0:
		bar[before] = bar[place]
	bar[place] = id
	changed.emit()
	return true


## The skill's own words with the numbers of a rank (at least rank 1) in them.
func line(id: StringName, at_rank := 0) -> String:
	var skill: Dictionary = skills[id]
	var ranks := int(skill["ranks"])
	var now := clampi(at_rank if at_rank > 0 else rank(id), 1, ranks)
	var text: String = skill["line"]
	for token: String in ["damage", "over_time"]:
		if skill.has(token):
			var at := _along(skill[token][0], skill[token][1], now, ranks)
			text = text.replace("{%s}" % ("d" if token == "damage" else "t"), at)
	while "{" in text:
		var from := text.find("{")
		var inside := text.substr(from + 1, text.find("}", from) - from - 1)
		var value: String
		if "/" in inside:
			value = inside.get_slice("/", now - 1)
		else:
			value = _along(
				float(inside.get_slice("-", 0)), float(inside.get_slice("-", 1)), now, ranks
			)
		text = text.replace("{%s}" % inside, value)
	return text


static func _along(first: float, last: float, now: int, ranks: int) -> String:
	return "%d" % roundi(lerpf(first, last, (now - 1.0) / maxf(ranks - 1.0, 1.0)))
