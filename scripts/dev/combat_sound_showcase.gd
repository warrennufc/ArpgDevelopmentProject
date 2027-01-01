extends Node3D
## Plays a rig's clips at game speed with their sounds, for before and after
## renders and to measure how close each sound is to its marker. Dev tool, not
## part of the game. tools/audio/render_sync.sh renders it to a video.
##
## The clips glb is too big for the repo, so its path comes in after "--":
##   godot scenes/dev/combat_sound_showcase.tscn -- --glb=/path/hero.glb
##     --rig=castaway        table in data/audio/sound_events
##     --mode=after|before   markers, or the PR 52 placeholder set on code timers
##     --clips=walk@sand,sword_combo@stone   instead of the rig's script below
##     --wetness=1           soaks the ground
##     --ticks=120           physics ticks a second (issue #107 plans 120)
##     --scale=0.6           3D resolution, for slow software rendering
##
## Prints one line per sound: physics tick, game time, clip, event, marker time
## and how late the sound started after the marker.

const SURFACES := {
	&"stone": Color(0.52, 0.53, 0.55),
	&"wet_stone": Color(0.22, 0.25, 0.3),
	&"sand": Color(0.72, 0.62, 0.45),
	&"mud": Color(0.3, 0.22, 0.16),
	&"grass": Color(0.33, 0.42, 0.22),
	&"wood": Color(0.45, 0.33, 0.2),
	&"shingle": Color(0.5, 0.45, 0.4),
	&"snow": Color(0.85, 0.88, 0.92),
	&"earth": Color(0.4, 0.31, 0.22),
}
const PATCH := Vector2(6.0, 24.0)
const GRID := preload("res://scenes/world/test_floor_grid.gdshader")
## Ground speed that keeps the feet from sliding, measured by Animation.
const NATIVE_SPEED := {"walk": 1.16, "run_jog_100style": 1.955}
const SCRIPTS := {
	"castaway":
	[
		"walk@stone",
		"walk@sand",
		"walk@wet_stone",
		"walk@mud",
		"walk@grass",
		"run_jog_100style@stone",
		"run_jog_100style@sand",
		"run_jog_100style@wet_stone",
		"run_jog_100style@mud",
		"run_jog_100style@grass",
		"run_heavy@stone",
		"sword_combo@stone",
		"sword_a_heavy@sand",
		"shield_bash@stone",
		"skean_jab@stone",
		"skean_slash@stone",
		"skean_thrust@stone",
		"bow_shot@grass",
		"spell_cast_wand@stone",
		"roll@sand",
		"leap_start@stone",
		"leap_land@stone",
		"dash_sword@wet_stone",
		"blink_out@stone",
		"blink_in@stone",
		"death@mud",
	],
	"warrior":
	[
		"walk_heavy_carry@stone",
		"run_heavy_carry@stone",
		"run_heavy_carry@mud",
		"twohand_cut@stone",
		"twohand_rising@stone",
		"twohand_chop@stone",
		"twohand_jab@stone",
	],
}
## Clip prefix to [weapon, weapon nodes shown, hit weight, dummy distance in m,
## placeholder swing]. First match wins.
const KIT := [
	["sword_", &"axe", ["MainHand_BeardedAxe"], &"medium", 2.0, &"axe_swing"],
	["dash_", &"axe", ["MainHand_BeardedAxe"], &"medium", 4.3, &"dodge_dash"],
	["shield_", &"targe", ["OffHand_Targe"], &"medium", 0.85, &"axe_swing"],
	["skean_", &"skean", ["MainHand_Skean", "OffHand_Skean"], &"light", 1.15, &"axe_swing"],
	["twohand_jab", &"targe", ["MainHand_Sparth"], &"medium", 2.1, &"axe_swing"],
	["twohand_", &"sparth", ["MainHand_Sparth"], &"heavy", 2.1, &"axe_swing"],
	["bow_", &"bow", [], &"medium", 5.0, &"bow_release"],
	["spell_", &"wand", ["MainHand_Wand", "OffHand_Focus"], &"medium", 5.0, &"staff_cast"],
	["leap_start", &"axe", ["MainHand_BeardedAxe"], &"medium", 0.0, &"dodge_leap"],
	["blink_out", &"wand", ["MainHand_Wand"], &"medium", 0.0, &"dodge_blink"],
	["roll", &"axe", ["MainHand_BeardedAxe"], &"medium", 0.0, &"dodge_dash"],
	["run_heavy_carry", &"sparth", ["MainHand_Sparth"], &"medium", 0.0, &""],
	["walk_heavy_carry", &"sparth", ["MainHand_Sparth"], &"medium", 0.0, &""],
	["", &"axe", ["MainHand_BeardedAxe"], &"medium", 0.0, &""],
]
## Cuts and moves that join two clips into one action: [seconds, forward m/s].
const PARTIAL := {"leap_start": [0.45, 6.0], "blink_out": [0.1667, 0.0]}
const FOLLOWS := {"leap_land": "leap_start", "blink_in": "blink_out"}
const BLINK_DISTANCE := 3.0
const LOOP_SECONDS := 2.75
const REST_BEFORE := 0.25
const REST_AFTER := 0.35
## Spec 0002 windup, the code timer an attack uses today.
const TIMER_WINDUP := 0.4
const SHOT_SPEED := 35.0

var _options := {
	"glb": "",
	"rig": "castaway",
	"mode": "after",
	"clips": "",
	"wetness": "0",
	"ticks": "60",
	"scale": "1",
}
var _segments := PackedStringArray()
var _table: SoundEventTable
var _hero: Node3D
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _bridge: AnimationSoundBridge
var _hits: HitAudio
var _dummy: MeshInstance3D
var _dummy_material: StandardMaterial3D
var _shot: MeshInstance3D
var _camera: Camera3D
var _caption: Label

var _index := -1
var _clip := ""
var _kit: Array = KIT[-1]
var _clock := 0.0
var _segment_time := 0.0
var _segment_length := 0.0
var _forward := 0.0
var _started := false
var _timer_hit := INF
var _knock := 0.0
var _flash := 0.0
## [event, clip, marker time, late] of the marker being handled.
var _marker: Array = []
var _errors := PackedFloat64Array()


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2 and _options.has(pair[0]):
			_options[pair[0]] = pair[1]
	Engine.physics_ticks_per_second = maxi(int(_options["ticks"]), 1)
	get_viewport().scaling_3d_scale = clampf(float(_options["scale"]), 0.25, 1.0)
	_build_stage()
	if not _load_hero(_options["glb"]):
		printerr("combat_sound_showcase: give a clips glb with -- --glb=/path/to/hero.glb")
		get_tree().quit(1)
		set_physics_process(false)
		return
	_build_audio()
	_segments = PackedStringArray(SCRIPTS.get(_options["rig"], ["walk@stone"]))
	if _options["clips"] != "":
		_segments = _options["clips"].split(",")
	print("mode %s, rig %s, %d clips" % [_options["mode"], _options["rig"], _segments.size()])
	_next_segment()


func _physics_process(delta: float) -> void:
	_clock += delta
	_segment_time += delta
	_move_shot(delta)
	_dummy.position.z += _knock * delta
	_knock = move_toward(_knock, 0.0, 30.0 * delta)
	_flash = move_toward(_flash, 0.0, delta * 8.0)
	_dummy_material.emission_energy_multiplier = _flash
	if not _started and _segment_time >= _rest_before():
		_start_clip()
	if _started:
		_hero.position.z += _forward * delta
		if _clip == "leap_start":
			var progress := (_segment_time - _rest_before()) / float(PARTIAL["leap_start"][0])
			_hero.position.y = 0.5 * sin(PI * clampf(progress, 0.0, 1.0))
		if _segment_time - _rest_before() >= _timer_hit:
			_timer_hit = INF
			_hit({}, "code timer")
	_follow_camera(1.0 - exp(-10.0 * delta))
	if _segment_time >= _segment_length:
		_next_segment()


func _next_segment() -> void:
	_index += 1
	if _index >= _segments.size():
		_print_summary()
		get_tree().quit()
		set_physics_process(false)
		return
	var previous := _clip
	var parts := _segments[_index].split("@")
	_clip = parts[0]
	var surface := StringName(parts[1]) if parts.size() > 1 else &"stone"
	if not _player.has_animation(_clip):
		printerr("no clip %s in the glb" % _clip)
		_next_segment()
		return
	var animation := _player.get_animation(_clip)
	var loops: bool = _table.clips.get(_clip, {}).get("loop", false)
	animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	_kit = KIT.filter(func(row: Array) -> bool: return _clip.begins_with(row[0]))[0]
	_bridge.weapon = _kit[1]
	_show_weapons()
	_started = false
	_timer_hit = INF
	_segment_time = 0.0
	_forward = 0.0
	var continues: bool = FOLLOWS.has(_clip) and FOLLOWS[_clip] == previous
	if loops:
		var measured: float = _table.clips[_clip].get("speed", 0.0)
		_forward = NATIVE_SPEED.get(_clip, measured)
		_segment_length = LOOP_SECONDS
	elif PARTIAL.has(_clip):
		_forward = PARTIAL[_clip][1]
		_segment_length = _rest_before() + PARTIAL[_clip][0]
	else:
		_segment_length = _rest_before() + animation.length + REST_AFTER
	if continues:
		_hero.position.y = 0.0
		if _clip == "blink_in":
			_hero.position.z += BLINK_DISTANCE
	else:
		var lane := SURFACES.keys().find(surface)
		_hero.position = Vector3(lane * PATCH.x, 0.0, -3.0)
		var distance: float = _kit[4]
		_dummy.visible = distance > 0.0
		_dummy.position = _hero.position + Vector3(0.0, 0.9, distance)
	_knock = 0.0
	_caption.text = (
		"%s   |   %s   |   %s   |   %s"
		% [_options["mode"].to_upper(), _clip, surface, _kit[1] if _kit[4] > 0.0 else "no strike"]
	)
	if _rest_before() == 0.0:
		_start_clip()
	else:
		_player.play(&"idle" if _player.has_animation(&"idle") else &"sword_idle_carry")
	if not continues:
		_follow_camera(1.0)


func _rest_before() -> float:
	var joined: bool = FOLLOWS.has(_clip) or _forward > 0.0 and not PARTIAL.has(_clip)
	return 0.0 if joined else REST_BEFORE


func _start_clip() -> void:
	_started = true
	_player.play(_clip)
	if _options["mode"] == "before":
		var swing: StringName = _kit[5]
		if swing != &"":
			_hits.play(swing, _hero.global_position)
			_print_line(swing, "code timer", _clip, 0.0, NAN)
		if _kit[4] > 0.0:
			_timer_hit = TIMER_WINDUP


func _on_event(event: StringName, clip: StringName, marker_time: float, late: float) -> void:
	_marker = [event, clip, marker_time, late]
	if event == &"contact" and _dummy.visible:
		_hit({"weapon": _kit[1]}, "contact")
	elif event in [&"bow:release", &"cast"] and _dummy.visible:
		_shot.visible = true
		_shot.global_position = _hero.global_position + Vector3(0.0, 1.4, 0.8)


func _on_sound(key: StringName, event: StringName) -> void:
	_print_line(key, event, _marker[1], _marker[2], _marker[3])


func _move_shot(delta: float) -> void:
	if not _shot.visible:
		return
	_shot.position.z += SHOT_SPEED * delta
	if _shot.position.z >= _dummy.position.z:
		_shot.visible = false
		_marker = []
		_hit({"weapon": &"arrow" if _kit[1] == &"bow" else &"wand_bolt"}, "projectile")


func _hit(extra: Dictionary, cause: String) -> void:
	var event := {"weight": _kit[3], "position": _dummy.global_position}
	event.merge(extra)
	_hits.on_hit_landed(event)
	_flash = 1.0
	_knock = 4.0
	var key := StringName("impact_%s" % extra.get("weapon", ""))
	if not _hits.sounds.has(key):
		key = StringName("hit_%s" % _kit[3])
	if cause == "contact":
		_print_line(key, cause, _marker[1], _marker[2], _marker[3])
	else:
		_print_line(key, cause, _clip, 0.0, NAN)


func _print_line(
	key: StringName, event: String, clip: String, marker_time: float, late: float
) -> void:
	var line := (
		"tick %5d  t=%7.3f  %-18s %-12s" % [Engine.get_physics_frames(), _clock, clip, event]
	)
	if is_nan(late):
		line += "  marker   -     error     -   "
	else:
		_errors.append(late * 1000.0)
		line += "  marker %.4f  error %5.2f ms" % [marker_time, late * 1000.0]
	print(line, "  ", key)


func _print_summary() -> void:
	if _errors.is_empty():
		print("no sound came from a marker")
		return
	_errors.sort()
	var total := 0.0
	for error in _errors:
		total += error
	print(
		(
			"%d marker sounds, error mean %.2f ms, median %.2f ms, worst %.2f ms (one tick is %.2f ms)"
			% [
				_errors.size(),
				total / _errors.size(),
				_errors[_errors.size() / 2],
				_errors[-1],
				1000.0 / Engine.physics_ticks_per_second,
			]
		)
	)


func _load_hero(path: String) -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if path == "" or document.append_from_file(path, state) != OK:
		return false
	_hero = document.generate_scene(state) as Node3D
	add_child(_hero)
	_player = _hero.find_children("*", "AnimationPlayer")[0]
	_skeleton = _hero.find_children("*", "Skeleton3D")[0]
	_table = SoundEventTable.load_rig(_options["rig"])
	print("installed %d markers" % _table.install(_player))
	return true


func _show_weapons() -> void:
	for hand in ["MainHand_*", "OffHand_*"]:
		for weapon: Node in _hero.find_children(hand, "Node3D", true, false):
			var used: bool = _kit[2].any(func(n: String) -> bool: return weapon.name.begins_with(n))
			(weapon as Node3D).visible = used


func _build_audio() -> void:
	var sfx := CombatSfx.new()
	_hits = HitAudio.new()
	_hits.sounds = sfx.sounds_for_bus(AudioMix.COMBAT)
	var placeholders := SfxLibrary.load_all()
	for key: StringName in placeholders:
		if not _hits.sounds.has(key) or _options["mode"] == "before":
			_hits.sounds[key] = AudioMix.make_randomizer(placeholders[key])
	add_child(_hits)
	_hits.prewarm()
	_bridge = AnimationSoundBridge.new()
	_bridge.sfx = sfx
	_bridge.combat_audio = _hits
	_bridge.wetness = float(_options["wetness"])
	_bridge.animation_player = _player
	_bridge.skeleton = _skeleton
	_bridge.event_fired.connect(_on_event)
	_bridge.sound_started.connect(_on_sound)
	_hero.add_child(_bridge)
	_bridge.set_physics_process(_options["mode"] != "before")


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.12, 0.13, 0.15)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -20.0, 0.0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	# One split: each one draws the whole hero again.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	for i in SURFACES.size():
		_add_patch(SURFACES.keys()[i], i * PATCH.x)

	_dummy = MeshInstance3D.new()
	_dummy.mesh = CylinderMesh.new()
	_dummy.mesh.top_radius = 0.22
	_dummy.mesh.bottom_radius = 0.28
	_dummy.mesh.height = 1.8
	_dummy_material = StandardMaterial3D.new()
	_dummy_material.albedo_color = Color(0.55, 0.47, 0.38)
	_dummy_material.emission_enabled = true
	_dummy_material.emission = Color(1.0, 0.95, 0.85)
	_dummy.material_override = _dummy_material
	add_child(_dummy)
	_shot = MeshInstance3D.new()
	_shot.mesh = BoxMesh.new()
	_shot.mesh.size = Vector3(0.04, 0.04, 0.7)
	_shot.visible = false
	add_child(_shot)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 5.0
	# The game's tilt, with the hero crossing the screen so nothing hides him.
	_camera.rotation_degrees = Vector3(-35.264, -70.0, 0.0)
	add_child(_camera)
	_camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	_caption = Label.new()
	_caption.position = Vector2(20.0, 14.0)
	_caption.add_theme_font_size_override("font_size", 28)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_caption)


func _add_patch(surface: StringName, x: float) -> void:
	var body := StaticBody3D.new()
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.set_meta(SurfaceProbe.META, surface)
	body.position = Vector3(x, -0.5, 0.0)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(PATCH.x, 1.0, PATCH.y)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = shape.shape.size
	var material := ShaderMaterial.new()
	material.shader = GRID
	var colour: Color = SURFACES[surface]
	material.set_shader_parameter("base_color", colour)
	material.set_shader_parameter("line_color", colour.darkened(0.25))
	mesh.material_override = material
	body.add_child(mesh)
	add_child(body)


## Keeps the hips in the middle, also in clips that travel by themselves.
func _follow_camera(share: float) -> void:
	var hips := _skeleton.get_bone_global_pose(_skeleton.find_bone("Hips")).origin
	var target := _skeleton.global_transform * hips
	target.y = 0.9
	var goal := target + _camera.basis.z * 40.0
	_camera.position = _camera.position.lerp(goal, share)
