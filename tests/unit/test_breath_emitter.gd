extends "res://tests/test_case.gd"
## BreathEmitter: puffs only in cold air, from the right place, in world space.

## One render frame at 60 fps: breath runs in _process, not on the physics tick.
const FRAME_DT := 1.0 / 60.0

var _nodes: Array[Node] = []


func after_each() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _emitter(temp: float) -> BreathEmitter:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	_nodes.append(holder)
	var emitter := BreathEmitter.new()
	emitter.climate_override = ClimateProfile.new()
	emitter.climate_override.temperature_c = temp
	holder.add_child(emitter)
	return emitter


func _run(emitter: BreathEmitter, seconds: float) -> int:
	var most := 0
	for i in int(seconds / FRAME_DT):
		emitter.tick(FRAME_DT)
		most = maxi(most, emitter.puff_count())
	return most


func test_no_breath_in_warm_air() -> void:
	var emitter := _emitter(20.0)
	assert_eq(_run(emitter, 10.0), 0, "no puffs at 20 C")


func test_breath_shows_in_cold_air_once_per_out_breath() -> void:
	var emitter := _emitter(-5.0)
	var count := [0]
	emitter.cycle.exhale_started.connect(func(_m: bool, _d: float) -> void: count[0] += 1)
	assert_true(_run(emitter, 10.0) > 0, "puffs at -5 C")
	assert_true(count[0] >= 2, "at least two resting breaths in 10 s")
	assert_false(emitter.cycle.through_mouth, "a still hero breathes through the nose")


func test_puffs_clear_between_resting_breaths() -> void:
	var emitter := _emitter(-5.0)
	emitter.cycle.phase = emitter.cycle.exhale_start() + 0.01
	var seen := false
	var cleared := false
	for i in int(6.0 / FRAME_DT):
		emitter.tick(FRAME_DT)
		if emitter.puff_count() > 0:
			seen = true
		elif seen:
			cleared = true
			break
	assert_true(cleared, "each resting breath fades before the next one")


func test_puffs_stay_behind_in_world_space() -> void:
	var emitter := _emitter(-5.0)
	var holder := emitter.get_parent() as Node3D
	emitter.cycle.phase = emitter.cycle.exhale_start() + 0.05
	for i in 60:
		emitter.tick(FRAME_DT)
		if emitter.puff_count() > 0:
			break
	assert_true(emitter.puff_count() > 0, "a puff is out")
	holder.position = Vector3(5, 0, 0)
	var puffs := emitter.get_node("BreathPuffs") as MultiMeshInstance3D
	assert_almost_eq(puffs.global_position, Vector3.ZERO, 0.001, "puff mesh does not follow")
	assert_true(puffs.multimesh.visible_instance_count > 0, "puffs are drawn")


func test_nose_breath_leaves_downward_and_forward() -> void:
	var emitter := _emitter(-5.0)
	emitter.cycle.phase = emitter.cycle.exhale_start() + 0.1
	for i in 60:
		emitter.tick(FRAME_DT)
		if emitter.puff_count() > 0:
			break
	for i in 10:
		emitter.tick(FRAME_DT)
	assert_true(emitter.puff_count() > 0, "a puff is out")
	if emitter.puff_count() == 0:
		return
	var first := emitter.puff_positions()[0]
	assert_true(first.z < -0.02, "breath goes the way the face looks (-Z)")
	assert_true(first.y < 0.0, "nose breath goes down at first")


func test_breath_fades_within_about_ten_centimetres() -> void:
	# M, 2026-12-20: "come out naturally and fade after about 10 centimeters".
	var emitter := _emitter(-5.0)
	emitter.climate_override.wind = Vector3.ZERO
	var farthest := 0.0
	for i in int(10.0 / FRAME_DT):
		emitter.tick(FRAME_DT)
		for pos in emitter.puff_positions():
			farthest = maxf(farthest, pos.length())
	assert_true(farthest > 0.03, "breath should leave the nose, got %.3f m" % farthest)
	assert_true(farthest <= 0.13, "breath should be gone by ~10 cm, got %.3f m" % farthest)
	emitter.cycle.exertion = 1.0
	emitter.cycle.through_mouth = true
	farthest = 0.0
	for i in int(5.0 / FRAME_DT):
		emitter.tick(FRAME_DT)
		for pos in emitter.puff_positions():
			farthest = maxf(farthest, pos.length())
	assert_true(farthest <= 0.16, "even hard mouth breaths fade by ~15 cm, got %.3f m" % farthest)


func test_player_scene_has_breath_and_main_scene_has_climate_layer() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	tree.root.add_child(main)
	_nodes.append(main)
	var breath := main.get_node_or_null("Player/BreathEmitter") as BreathEmitter
	assert_not_null(breath, "player carries a BreathEmitter")
	assert_not_null(main.get_node_or_null("Climate/ZoneClimate"), "main has a zone climate")
	var pocket := main.get_node_or_null("Climate/ColdPocket") as ClimateZone
	assert_not_null(pocket, "main has a cold pocket to walk into")
	if pocket:
		assert_eq(ClimateZone.profile_at(tree, pocket.global_position).id, &"frost")
