extends SceneTree
## Fails when something in a fight makes the renderer build a pipeline the first time it
## is seen, which the player feels as a hitch (#422). Counts, so a software renderer
## does. It needs a screen; on a machine without one, put xvfb-run in front:
##
## godot --path . --rendering-driver vulkan --resolution 320x180 \
##     -s tools/perf/first_draw_check.gd [-- --zone=act1/ballywrack] [--without]
##
## --zone walks a zone instead of the fighting ground. --without leaves the warm-up out,
## to see what it saves. Milliseconds only compare rows of one run with each other.

const COUNTS: Array[Performance.Monitor] = [
	Performance.PIPELINE_COMPILATIONS_CANVAS,
	Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW,
	Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
]
## The last one is compiled beside the game, which draws on with a general one until it
## is done, so it holds up no frame and doesn't count against the check.
const HOLDING_UP := 4
const MAIN := "res://scenes/main/main.tscn"
const MOBS := "res://scenes/world/mobs"
const GEAR := "res://assets/models/gear/riveted_%s_soldier.glb"
const PIECES := {"hauberk": WornGear.Slot.CHEST, "coif": WornGear.Slot.HEAD}
const LEAP := preload("res://data/dodges/warrior_leap.tres")
## Frames without a new pipeline after which a scene counts as settled, and the most.
const QUIET := 12
const PATIENCE := 400

var _player: Player
var _bad := PackedStringArray()


## Every enemy there is: the scenes in the folder that are a body to fight.
static func all_mobs() -> Array[PackedScene]:
	var mobs: Array[PackedScene] = []
	for file in ResourceLoader.list_directory(MOBS):
		var scene := load(MOBS.path_join(file)) as PackedScene
		if scene != null and &"mobs" in scene.get_state().get_node_groups(0):
			mobs.append(scene)
	return mobs


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var zone := ""
	var without := false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--zone="):
			zone = argument.trim_prefix("--zone=")
		without = without or argument == "--without"
	if not FirstDraw.can_draw():
		printerr("first_draw_check draws nothing without a screen")
		quit(2)
		return
	var gear := {}
	for piece: String in PIECES:
		if ResourceLoader.exists(GEAR % piece):
			gear[piece] = load(GEAR % piece)
	var mobs := await _open(zone, without)
	print("%-42s canvas mesh surface draw | special | worst frame / usual" % "")
	await _step("nothing", func() -> void: pass)
	await _hurt_him()
	await _let_him_act()
	for mob in mobs:
		await _fight(mob)
	await _show_skill_effects()
	for piece: String in gear:
		if not without:
			var once := FirstDraw.warm_gear(gear[piece], _player)
			await _step("%s drops (warm-up, not counted)" % piece, func() -> void: pass, 20, false)
			assert(not is_instance_valid(once), "the warm-up is over")
		var wear: Callable = _player.model.gear.wear.bind(PIECES[piece], gear[piece])
		await _step("%s on" % piece, wear)
	for line in _bad:
		printerr("FAIL  ", line)
	print("first_draw_check: %s" % ("PASS" if _bad.is_empty() else "%d FAILED" % _bad.size()))
	quit(0 if _bad.is_empty() else 1)


## Opens the scene with none of its enemies out yet, and gives back who may come.
func _open(zone: String, without: bool) -> Array[PackedScene]:
	var scene: Node3D
	var mobs: Array[PackedScene] = []
	if zone.is_empty():
		mobs = all_mobs()
		scene = (load(MAIN) as PackedScene).instantiate()
		for spawner: MobSpawner in scene.find_children("*", "MobSpawner", true, false):
			# It has one already, so it puts none out.
			spawner.mob = scene
		(scene.get_node(^"FirstDraw") as FirstDraw).also = mobs
	else:
		var walk := ZoneWalk.new()
		walk.zone_path = TestMenu.zone_scene(zone)
		scene = walk
	var began := Time.get_ticks_usec()
	root.add_child(scene)
	current_scene = scene
	var first := scene.get_node(^"FirstDraw") as FirstDraw
	if mobs.is_empty():
		mobs = FirstDraw.mobs_in(self)
		mobs.append_array(first.also)
	_player = get_first_node_in_group(&"player") as Player
	if without:
		first.free()
		for i in 3:
			await process_frame
	else:
		await first.finished
		print("cover up for %.0f ms" % first.took_ms)
	print("scene open after %.0f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	_player.health.base_life = 1e6
	_player.health.restore_full()
	return mobs


func _hurt_him() -> void:
	var from := _player.global_position + Vector3(2, 0, 0)
	await _step("small blow on him: red edge", func() -> void: _player.take_hit(1.0, from))
	await _step("big blow on him: blood", func() -> void: _player.take_hit(1.0, from, true))


## His swing and dodge, and his breath in the cold.
func _let_him_act() -> void:
	for action: StringName in [&"attack_primary", &"dodge"]:
		await _step("he does: %s" % action, Input.action_press.bind(action), 40)
		Input.action_release(action)
	await _let_him_leap()
	var breath := _player.get_node(^"BreathEmitter") as BreathEmitter
	breath.climate_override = load("res://data/climate/frost.tres")
	await _step("he breathes in the cold", func() -> void: pass, 100)


## His Leap from the press until its landing has been seen.
func _let_him_leap() -> void:
	_player.dodge_data = LEAP
	_player.dodge.reset()
	var off := [false]
	var goes := func(_data: DodgeData) -> void: off[0] = true
	_player.dodged.connect(goes)
	var landed := func() -> bool: return off[0] and not _player.dodge.is_running()
	await _step("he leaps and lands", Input.action_press.bind(&"dodge"), 20, true, landed)
	Input.action_release(&"dodge")
	_player.dodged.disconnect(goes)
	if not landed.call():
		_bad.append("the Leap never landed, so its landing was not checked")


func _fight(scene: PackedScene) -> void:
	var kind := scene.resource_path.get_file().get_basename()
	var mob := scene.instantiate() as Node3D
	mob.position = _player.global_position - _player.global_basis.z * 1.4
	await _step("first %s" % kind, func() -> void: _player.get_parent().add_child(mob))
	var blow := func() -> void:
		_player.attack.swing.contact.emit(_player.global_position.direction_to(mob.global_position))
	await _step("  blow on it", blow)
	for ring: AttackRing in mob.find_children("*", "AttackRing", true, false):
		var at := mob.global_position
		await _step("  its warning", ring.warn.bind(at, at, 1.0, 1.0))
	if mob is TrainingDummy:
		mob.free()
		return
	var kill := func() -> void: mob.call(&"take_hit", 1e9, _player.global_position, true)
	await _step("  its death", kill, 60)
	# Until it has crumbled and gone.
	await _step("  its end", func() -> void: Engine.time_scale = 4.0, 60)
	Engine.time_scale = 1.0
	if is_instance_valid(mob):
		mob.free()


func _show_skill_effects() -> void:
	var on := _player.get_parent()
	var at := _player.global_position
	var looks := {
		"glowing bits": FxFactory.particles.bind(on, at, Color.RED, {"additive": true}),
		"dark bits": FxFactory.particles.bind(on, at, Color.RED, {"additive": false}),
		"glow": FxFactory.glow.bind(on, at, Color.RED, 0.5),
		"flash of light": FxFactory.flash_light.bind(on, at, Color.RED, 2.0),
		"ring": FxFactory.ring.bind(on, at, Color.RED, 1.0),
		"mark on the floor": FxFactory.floor_mark.bind(on, at, Color.RED, 1.0),
		"number": FxFactory.damage_number.bind(on, at, 12),
	}
	for look: String in looks:
		await _step("skills: %s" % look, looks[look])


func _now() -> Array[int]:
	var now: Array[int] = []
	for count in COUNTS:
		now.append(int(Performance.get_monitor(count)))
	return now


## Does one thing that happens for the first time and counts the new pipelines for so
## many frames, which begin once [param seen] is true where it is given.
func _step(what: String, act: Callable, frames := 20, counts := true, seen := Callable()) -> void:
	var quiet := 0
	var last := _now()
	for i in PATIENCE:
		await process_frame
		quiet = quiet + 1 if _now() == last else 0
		last = _now()
		if quiet >= QUIET:
			break
	var before := _now()
	var times: Array[float] = []
	var clock := Time.get_ticks_usec()
	act.call()
	var left := frames
	while left > 0 and times.size() < PATIENCE * 4:
		await process_frame
		times.append((Time.get_ticks_usec() - clock) / 1000.0)
		clock = Time.get_ticks_usec()
		if not seen.is_valid() or seen.call():
			left -= 1
	var worst: float = times.max()
	times.sort()
	var usual := times[times.size() / 2]
	var new: Array[int] = []
	for i in COUNTS.size():
		new.append(_now()[i] - before[i])
	var row := [what] + new + [worst, usual, worst / usual]
	print("%-42s %6d %4d %7d %4d | %7d | %5.0f / %3.0f ms = %.1f" % row)
	if counts and new.slice(0, HOLDING_UP).any(func(count: int) -> bool: return count > 0):
		_bad.append("%s: new pipelines %s" % [what, new.slice(0, HOLDING_UP)])
