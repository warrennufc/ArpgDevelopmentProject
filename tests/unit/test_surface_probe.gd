extends "res://tests/test_case.gd"

const CONTRACT := [
	&"sand",
	&"wet_sand",
	&"shallow_water",
	&"stone",
	&"wet_stone",
	&"grass",
	&"brush",
	&"mud",
	&"wood",
	&"shingle",
	&"snow",
	&"earth",
]

var root: Node3D
var probe: SurfaceProbe


func before_each() -> void:
	root = Node3D.new()
	probe = SurfaceProbe.new()
	root.add_child(probe)
	tree.root.add_child(root)


func after_each() -> void:
	root.free()


func _ground(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	body.position = at + Vector3.DOWN * 0.5
	root.add_child(body)
	return body


func test_every_contract_surface_has_footsteps() -> void:
	var sfx := CombatSfx.new()
	for surface: StringName in CONTRACT:
		for wet: bool in [false, true]:
			var sound := SurfaceProbe.sound_surface(surface, wet)
			assert_true(
				sfx.rows.has(StringName("foot_%s_walk" % sound)), "%s: %s" % [surface, sound]
			)


func test_rain_soaks_stone_and_sand() -> void:
	assert_eq(SurfaceProbe.sound_surface(&"stone", true), &"wet_stone")
	assert_eq(SurfaceProbe.sound_surface(&"stone"), &"stone")
	assert_eq(SurfaceProbe.sound_surface(&"sand", true), &"wet_sand")
	assert_eq(SurfaceProbe.sound_surface(&"sand"), &"sand")
	assert_eq(SurfaceProbe.sound_surface(&"mud", true), &"mud")
	assert_eq(SurfaceProbe.sound_surface(&"lava"), &"stone", "unknown tag")


func test_probe_reads_the_material_then_the_body_then_defaults() -> void:
	var tagged := _ground(Vector3.ZERO)
	tagged.physics_material_override = PhysicsMaterial.new()
	tagged.physics_material_override.set_meta(&"surface", &"grass")
	tagged.set_meta(&"surface", &"mud")
	_ground(Vector3(5, 0, 0)).set_meta(&"surface", &"mud")
	_ground(Vector3(10, 0, 0))
	await tree.physics_frame
	await tree.physics_frame
	assert_eq(probe.surface_at(Vector3.ZERO), &"grass")
	assert_eq(probe.surface_at(Vector3(5, 0, 0)), &"mud")
	assert_eq(probe.surface_at(Vector3(10, 0, 0)), &"stone")
	assert_eq(probe.surface_at(Vector3(50, 0, 0)), &"stone", "no ground")


func test_the_test_floor_is_tagged_stone() -> void:
	var floor_scene: Node = load("res://scenes/world/test_floor.tscn").instantiate()
	var body: StaticBody3D = floor_scene.get_node("Floor")
	assert_not_null(body.physics_material_override)
	assert_eq(body.physics_material_override.get_meta(&"surface"), &"stone")
	floor_scene.free()


func test_the_ground_is_read_under_the_foot_that_steps() -> void:
	var skeleton := Skeleton3D.new()
	for bone: Array in [["Hips", 0.0], ["LeftFoot", 5.0], ["RightFoot", 0.0]]:
		var index := skeleton.add_bone(bone[0])
		skeleton.set_bone_pose_position(index, Vector3(bone[1], 0.1, 0.0))
	root.add_child(skeleton)
	var bridge := AnimationSoundBridge.new()
	bridge.skeleton = skeleton
	root.add_child(bridge)
	assert_almost_eq(bridge.position_of(&"foot:l"), Vector3(5, 0, 0))
	assert_almost_eq(bridge.position_of(&"foot:r"), Vector3.ZERO)
	assert_almost_eq(bridge.position_of(&"whoosh"), Vector3.ZERO)


func test_wet_ground_reaches_the_footstep() -> void:
	var bridge := AnimationSoundBridge.new()
	var played: Array[StringName] = []
	bridge.sound_started.connect(func(key: StringName, _e: StringName) -> void: played.append(key))
	root.add_child(bridge)
	bridge.sfx._streams.clear()
	bridge.world_audio.sounds = {
		&"foot_wet_stone_walk": AudioStreamWAV.new(), &"foot_grass_walk": AudioStreamWAV.new()
	}
	_ground(Vector3.ZERO).set_meta(&"surface", &"stone")
	_ground(Vector3(5, 0, 0)).set_meta(&"surface", &"brush")
	await tree.physics_frame
	await tree.physics_frame
	bridge.wetness = 1.0
	var steps := AnimationSoundBridge.Track.new()
	steps.events = [&"foot:l", &"foot:r"]
	steps.marked = [0.0, 0.0]
	steps.covered = [false, false]
	bridge._fire(steps, 0, &"walk", 0.0)
	bridge.global_position = Vector3(5, 0, 0)
	bridge._fire(steps, 1, &"walk", 0.0)
	assert_eq(played, [&"foot_wet_stone_walk", &"foot_grass_walk"] as Array[StringName])
