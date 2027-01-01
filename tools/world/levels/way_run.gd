extends "res://tools/world/levels/mob_contrast.gd"
## Runs the hero along a zone's way and measures how well he stands out while he runs
## (World & Levels tool, not shipped).
##
## mob_contrast.gd --hero stands him still and lets his own light settle first. A player
## runs in, and that light (hero_light.gd) needs a moment to answer new ground: a dark
## gate between two lit places can lose him just there. So this plays the run on the
## game's clock, stops it every LOOK_GAP seconds and reads him against the ground.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##       --rendering-driver vulkan --fixed-fps 60 --resolution 960x540 \
##       res://tools/world/levels/way_run.tscn -- \
##       res://scenes/zones/act3/kilfarrow.tscn out.json 20 60 [--mail] [--back]
##
## The two numbers are metres along the way, from and to; --back runs it the other way.
## Prints one line a look: seconds, metres, place on the plan, step, colour and light.

## Seconds of play between two looks.
const LOOK_GAP := 0.2
## How far ahead of him he is sent, in stations of a metre: he never slows to arrive.
const AHEAD := 3
## A corner nearer than this, in metres, is behind him already.
const CORNER := 0.15
## Frames drawn from the moment his light wants to look until its answer is in.
const ANSWER := 4
const TICK := 1.0 / 60.0
## Longest run, in seconds: he sticks somewhere if it takes longer.
const LONGEST := 60.0

var _back := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_back = args.has("--back")
	if _back:
		args.remove_at(args.find("--back"))
	_mail = args.has("--mail")
	if _mail:
		args.remove_at(args.find("--mail"))
	if args.size() < 4:
		push_error("usage: -- <zone.tscn> <out.json> <from m> <to m> [--mail] [--back]")
		get_tree().quit(1)
		return
	_run.call_deferred(args, true)


func _run(args: PackedStringArray, _is_hero: bool) -> void:
	_lit = true
	_open(args[0], true)
	var from: Vector3 = (_zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to: Vector3 = (_zone.get_node("Markers/Exit") as Node3D).global_position
	var map := get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map, from) == Vector3.ZERO:
		await get_tree().physics_frame
	var whole := ZoneRoute.stations(map, from, to, 1.0)
	var way := whole.slice(int(args[2]), int(args[3]) + 1)
	if _back:
		way.reverse()
	var looks := await _run_along(way, int(args[3]) if _back else int(args[2]))
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify({"zone": args[0], "mail": _mail, "looks": looks}, "  ") + "\n")
	f.close()
	get_tree().quit()


func _run_along(way: PackedVector3Array, start: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# His light settles while he stands at the start, before the clock runs.
	var ahead := way[1] - way[0]
	await _stand_hero(way[0], roundi(rad_to_deg(atan2(ahead.x, ahead.z))))
	Engine.time_scale = 1.0
	_rig.set("_target", _hero)
	_light.set_process(true)
	var draw := 0
	var at := 0
	var seconds := 0.0
	var next_look := 0.0
	while at < way.size() - 1 and seconds < LONGEST:
		# Drawn only while his light wants to see, which is what takes the time here.
		draw = ANSWER if _light._until_look <= TICK else draw - 1
		RenderingServer.render_loop_enabled = draw > 0
		await get_tree().process_frame
		seconds += TICK
		at = _reached(way, at)
		var on := _straight_on(way[mini(at + AHEAD, way.size() - 1)])
		_hero.set_move_target(on)
		# Kept as it is: moved onto the nearest walkable ground it can lie round the corner.
		_hero.set("_move_target", on)
		if seconds >= next_look:
			next_look += LOOK_GAP
			out.append(await _look_at_him(seconds, start + (-at if _back else at)))
	return out


## A place as far ahead as `goal`, but towards the next corner of the walkable ground: aimed
## straight at it he runs against the water where a bank turns onto a bridge, for good.
func _straight_on(goal: Vector3) -> Vector3:
	var here := _hero.global_position
	var map := get_world_3d().navigation_map
	for corner in NavigationServer3D.map_get_path(map, here, goal, true):
		if _flat_gap(corner) > CORNER:
			var ahead := (corner - here) * Vector3(1, 0, 1)
			return here + ahead.normalized() * maxf(ahead.length(), _flat_gap(goal))
	return goal


## The last station he has come to. He cuts corners, so it may not be the next one.
func _reached(way: PackedVector3Array, at: int) -> int:
	for i in range(mini(at + AHEAD, way.size() - 1), at - 1, -1):
		if _flat_gap(way[i]) < 1.0:
			return mini(i + 1, way.size() - 1)
	return at


func _flat_gap(to: Vector3) -> float:
	var gap := to - _hero.global_position
	return Vector2(gap.x, gap.z).length()


## Stops the clock, reads him, and lets him run on as if nothing had happened.
func _look_at_him(seconds: float, metres: int) -> Dictionary:
	var place := _hero.global_position
	Engine.time_scale = 0.0
	_light.set_process(false)
	RenderingServer.render_loop_enabled = true
	var look := await _read()
	# One more picture of him in his own clothes: his light may be waiting to read the last.
	_wear(null)
	await RenderingServer.frame_post_draw
	_light.set_process(true)
	Engine.time_scale = 1.0
	look["seconds"] = snappedf(seconds, 0.01)
	look["metres"] = metres
	look["at"] = [snappedf(place.x, 0.1), snappedf(-place.z, 0.1)]
	look["light"] = snappedf(_light.strength, 0.01)
	print(
		(
			"RUN %5.2f s %3d m (%.1f, %.1f) step %5.1f shown %.2f colour %4.1f ground %4.1f light %.2f"
			% [
				seconds,
				metres,
				place.x,
				-place.z,
				look["step"],
				look["shown"],
				look["colour"],
				look["ground"],
				look["light"]
			]
		)
	)
	return look
