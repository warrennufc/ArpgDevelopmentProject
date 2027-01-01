extends Node3D
## Clicks the real hero along a zone's way, both ways, and prints where he sticks
## (World & Levels tool, not shipped).
##
## Click to move walks in a straight line (#138), so a post, a pool's rim or the mouth of a
## bridge can pin him, and tests that walk the path's corners never notice. Run this after a
## change to a zone's walls, crossings or walking map. Headless, about 50 s a zone when four
## shares run side by side:
##
##   for i in 0 1 2 3; do godot --headless --path . --fixed-fps 60 \
##       res://tools/world/levels/way_clicks.tscn -- act3/doirewood $i 4 & done; wait
##
## The two numbers are this share and how many there are. Add --follow to send him to the
## next corner of the path on the walking map ten times a second: what still pins him then
## is a fault of the zone. "Straight" clicks have nothing between him and the goal; for
## "corner" ones the walk bends.

const HERO := preload("res://scenes/player/player.tscn")
## Metres of the way from one place he clicks from to the next.
const EVERY := 2
## How far along the way he clicks, in metres, and how far beside it he stands.
const AHEAD: Array[int] = [5, 9]
const BESIDE: Array[float] = [-2.4, -1.2, 0.0, 1.2, 2.4]
## Heroes walking at the same time. They don't touch each other.
const AT_ONCE := 40
## A walk this much longer than the straight line is a corner: share, and metres.
const BEND := 1.01
const BEND_METRES := 0.05
## Ticks: to land, to hear the click, standing still before he counts as stuck, longest walk.
const LAND := 8
const HEARD := 12
const STUCK := 40
const LONGEST := 500
## Within this of the goal he has arrived, and a path corner nearer than NEXT is behind him.
const ARRIVED := 0.7
const NEXT := 0.3
const LOOK_AGAIN := 6

var _map: RID
var _follow := false
var _idle: Array[Player] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_follow = args.has("--follow")
	if _follow:
		args.remove_at(args.find("--follow"))
	if args.size() != 3:
		push_error("usage: -- <act/zone> <share> <shares> [--follow]")
		get_tree().quit(1)
		return
	_click_along.call_deferred(args[0], int(args[1]), int(args[2]))


func _click_along(id: String, share: int, shares: int) -> void:
	var zone := (load("res://scenes/zones/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	_strip(zone)
	add_child(zone)
	_map = get_world_3d().navigation_map
	var from := (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to := (zone.get_node("Markers/Exit") as Node3D).global_position
	while NavigationServer3D.map_get_path(_map, from, to, true).size() < 2:
		await get_tree().physics_frame
	var clicks := _clicks(ZoneRoute.stations(_map, from, to, 1.0))
	var left: Array[Dictionary] = []
	for k in range(share, clicks.size(), shares):
		left.append(clicks[k])
	var tried := {true: 0, false: 0}
	var stuck := {true: 0, false: 0}
	var walks: Array[Dictionary] = []
	while not left.is_empty() or not walks.is_empty():
		while walks.size() < AT_ONCE and not left.is_empty():
			var click: Dictionary = left.pop_back()
			tried[click.straight] += 1
			walks.append(_set_off(click))
		await get_tree().physics_frame
		for walk: Dictionary in walks.duplicate():
			if not _walk_on(walk):
				continue
			if walk.gap >= ARRIVED:
				stuck[walk.click.straight] += 1
				_report(walk)
			_idle.append(walk.hero)
			walks.erase(walk)
	for straight: bool in [true, false]:
		var kind := "straight" if straight else "corner"
		print("CLICKS %s %s: %d, stuck %d" % [id, kind, tried[straight], stuck[straight]])
	get_tree().quit()


## Every click of the zone: from, to, and whether nothing stands between the two.
func _clicks(way: PackedVector3Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, way.size() - 1, EVERY):
		var along := way[i + 1] - way[i - 1]
		var side := Vector3(-along.z, 0, along.x).normalized()
		for turn: int in [1, -1]:
			for ahead in AHEAD:
				var j := i + turn * ahead
				if j < 0 or j >= way.size():
					continue
				for off in BESIDE:
					var spot := way[i] + side * off
					var start := NavigationServer3D.map_get_closest_point(_map, spot)
					if start.distance_to(spot) > 0.5:
						continue
					var line := start.distance_to(way[j])
					var walk := ZoneRoute.walk(_map, start, way[j])
					var straight := walk <= line * BEND + BEND_METRES
					out.append({"from": start, "to": way[j], "straight": straight})
	return out


func _set_off(click: Dictionary) -> Dictionary:
	var hero: Player = _idle.pop_back() if not _idle.is_empty() else _new_hero()
	hero.global_position = click.from + Vector3.UP * 0.05
	hero.velocity = Vector3.ZERO
	hero.set_move_target(click.from)
	return {"hero": hero, "click": click, "ticks": 0, "still": 0, "at": click.from, "gap": INF}


## One tick of a walk. True when it is over: he arrived, or he won't.
func _walk_on(walk: Dictionary) -> bool:
	walk.ticks += 1
	var hero: Player = walk.hero
	var goal: Vector3 = walk.click.to
	if walk.ticks == LAND:
		hero.set_move_target(goal)
	if _follow and walk.ticks >= LAND and walk.ticks % LOOK_AGAIN == 0:
		var here := hero.global_position
		for corner in NavigationServer3D.map_get_path(_map, here, goal, true):
			if _flat(corner - here) > NEXT:
				hero.set_move_target(corner)
				break
	if walk.ticks < HEARD:
		return false
	var moved := _flat(hero.global_position - walk.at)
	walk.at = hero.global_position
	walk.still = walk.still + 1 if moved < 0.003 else 0
	walk.gap = _flat(goal - hero.global_position)
	return walk.gap < ARRIVED or walk.still >= STUCK or walk.ticks >= LONGEST


func _report(walk: Dictionary) -> void:
	var places: Array[String] = []
	for at: Vector3 in [walk.at, walk.click.from, walk.click.to]:
		places.append("(%.1f, %.1f)" % [at.x, -at.z])
	var kind := "straight" if walk.click.straight else "corner"
	print("STUCK at %s from %s to %s, %s" % (places + [kind]))


func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()


func _new_hero() -> Player:
	var hero := HERO.instantiate() as Player
	hero.control_scheme = Player.ControlScheme.CLICK_TO_MOVE
	hero.collision_layer = 0
	add_child(hero)
	hero.model.process_mode = Node.PROCESS_MODE_DISABLED  # the drawn body only watches
	return hero


## Leaves the zone its floor, walls and walking map: nothing here is looked at.
func _strip(node: Node) -> void:
	for child in node.get_children():
		_strip(child)
		var seen := child is VisualInstance3D or child is AnimationMixer
		if seen and child.get_child_count() == 0:
			child.free()
