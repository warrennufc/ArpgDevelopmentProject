extends "res://tests/test_case.gd"
## What the hero's blows look like (spec 0008, #11), with the real hero on real ticks:
## everything starts on the contact tick, sized by the table and never piling up.

const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"

var stage: CombatStage
var show: HitFeedback
var t: Dictionary


func before_each() -> void:
	t = JSON.parse_string(FileAccess.get_file_as_string(HitTable.PATH))


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_real_swing_shows_all_of_it_on_the_contact_tick() -> void:
	for hz: int in [60, 120]:
		await _open(hz)
		var mobs := _ring_of(DUMMY, 3)
		await stage.ticks(2)
		var landed: Array[Dictionary] = []
		stage.player.attack.hit_landed.connect(landed.append)
		stage.aim_at(Vector3(0, 0, -4))
		await stage.tap(&"attack_primary")
		for i in hz:
			if not landed.is_empty():
				break
			assert_true(show.numbers.shown().is_empty(), "nothing before the blow")
			await stage.ticks(1)
		var label := "%d Hz" % hz
		assert_eq(landed.size(), 3, label)
		var heavy: Dictionary = t["weights"]["heavy"]
		for mob in mobs:
			assert_almost_eq(_white(mob), heavy["flash"], 0.001, label + ": flash")
		assert_eq(show.numbers.shown().size(), 3, label + ": one number each")
		assert_eq(show.numbers.shown()[0].text, "18", label)
		assert_eq(show.spray.started, 3 * int(heavy["particles"] + heavy["dust"]), label)
		assert_almost_eq(show.kick.offset().length(), heavy["kick_px"], 0.001, label + ": one kick")
		assert_eq(Engine.time_scale, 1.0, "hit-stop is 0 ms")
		await after_each()


func test_the_flash_is_as_strong_as_the_blow() -> void:
	await _open(120)
	var dummy := stage.spawn(DUMMY, Vector3(0, 0, -1.4))
	await stage.ticks(2)
	for weight: String in ["light", "medium", "heavy"]:
		show.show_hit(_hit(dummy, {"weight": StringName(weight)}))
		assert_almost_eq(_white(dummy), t["weights"][weight]["flash"], 0.001, weight)
	await stage.seconds(0.2)
	assert_almost_eq(_white(dummy), 0.0, 0.001, "and it is over")


func test_a_crowd_keeps_to_four_full_sprays_and_one_kick() -> void:
	await _open(120)
	for mob in _ring_of(CHASER, 7):
		show.show_hit(_hit(mob, {}))
	await stage.ticks(1)
	var each: float = t["weights"]["heavy"]["particles"] + t["weights"]["heavy"]["dust"]
	assert_eq(show.spray.started, int(4 * each + 3 * each / 2), "four in full, three half")
	assert_almost_eq(show.kick.offset().length(), 4.0, 0.001)
	assert_eq(show.numbers.shown().size(), 7)


func test_the_nearest_get_the_full_spray_and_nothing_passes_the_limit() -> void:
	var shares := HitFeedback.spray_shares([26.0, 26.0, 26.0, 26.0, 26.0])
	assert_eq(shares, [1.0, 1.0, 1.0, 1.0, 0.5] as Array[float])
	var many := []
	many.resize(30)
	many.fill(74.0)
	var total := 0.0
	for share in HitFeedback.spray_shares(many):
		total += share * 74.0
	assert_almost_eq(total, t["limits"]["particles_max"], 0.01, "all thinned alike")


func test_the_far_ones_are_thinned_whatever_order_they_were_hit_in() -> void:
	await _open(120)
	var far := stage.spawn(DUMMY, Vector3(0, 0, -2.6))
	var near: Array[Node3D] = []
	for i in 4:
		near.append(stage.spawn(DUMMY, Vector3(i - 1.5, 0, -1.2)))
	await stage.ticks(2)
	show.show_hit(_hit(far, {"weight": &"light"}))
	for dummy in near:
		show.show_hit(_hit(dummy, {}))
	await stage.ticks(1)
	assert_eq(show.spray.started, 4 * 26 + 8 / 2)


func test_a_kill_sprays_and_counts_but_does_not_flash() -> void:
	await _open(120)
	var chaser := stage.spawn(CHASER, Vector3(0, 0, -1.4)) as MeleeChaser
	await stage.ticks(2)
	chaser.health.take_damage(chaser.health.life - 1.0)
	stage.player.attack.swing.contact.emit(Vector3.FORWARD)
	await stage.ticks(1)
	assert_false(chaser.has_meta(&"flash"))
	assert_eq(show.numbers.shown().size(), 1)
	assert_eq(show.spray.started, 26 + int(t["events"]["kill"]["particles"]))
	assert_eq(show.impact.alight(), 1, "the blow itself still flashes")


func test_a_crit_adds_pieces_a_harder_kick_and_a_bigger_yellow_number() -> void:
	await _open(120)
	var dummy := stage.spawn(DUMMY, Vector3(0, 0, -1.4))
	await stage.ticks(2)
	show.show_hit(_hit(dummy, {}))
	show.show_hit(_hit(dummy, {"crit": true, "damage": 27.0}))
	await stage.ticks(1)
	assert_eq(show.spray.started, 26 + 26 + 8)
	assert_almost_eq(show.kick.offset().length(), 6.0, 0.001, "the harder one of the tick")
	var numbers := show.numbers.shown()
	assert_almost_eq(numbers[1].pixel_size, 1.5 * numbers[0].pixel_size)
	assert_true(numbers[1].modulate.b < 0.5, "yellow")


## Spec 0008, rule 2: a heavy blow only, smaller on a body in its wind-up, and gone
## long before the next swing can land.
func test_a_heavy_blow_flashes_where_it_bites() -> void:
	await _open(120)
	var chaser := stage.spawn(CHASER, Vector3(0, 0, -1.4)) as MeleeChaser
	await stage.ticks(2)
	show.show_hit(_hit(chaser, {"weight": &"medium"}))
	await stage.ticks(1)
	assert_eq(show.impact.alight(), 0, "a medium blow does not")
	for more: Dictionary in [{}, {"crit": true}]:
		show.show_hit(_hit(chaser, more))
		await stage.ticks(1)
	chaser.brain.state = ChaserBrain.State.WINDUP
	show.show_hit(_hit(chaser, {}))
	await stage.ticks(1)
	assert_eq(show.impact.alight(), 3)
	var sizes := show.impact.metres_of
	var usual: float = t["weights"]["heavy"]["impact_m"]
	assert_almost_eq(sizes[0], usual, 0.01)
	assert_almost_eq(sizes[1], usual * t["crit"]["impact_multiplier"], 0.01, "a crit is bigger")
	assert_almost_eq(sizes[2], usual * t["impact"]["windup_share"], 0.01, "the wind-up shows")
	await stage.seconds(0.25)
	assert_eq(show.impact.alight(), 0)
	assert_eq(show.impact.multimesh.visible_instance_count, 0, "nothing left to draw")
	chaser.brain.state = ChaserBrain.State.CHASE
	for i in 3:
		show.show_hit(_hit(chaser, {}))
	await stage.ticks(1)
	var rest: float = usual * t["impact"]["rest_share"]
	sizes = show.impact.metres_of
	assert_almost_eq(sizes[0], usual, 0.01, "one blow through three: one big flash")
	assert_almost_eq(sizes[1], rest, 0.01, "and two smaller ones")
	assert_almost_eq(sizes[2], rest, 0.01)


## Spec 0008, rule 9: only what comes apart bursts, and living people stay whole.
func test_a_person_never_bursts() -> void:
	await _open(60)
	var chaser := stage.spawn(CHASER, Vector3(0, 0, -1.4)) as MeleeChaser
	var far_too_much := chaser.health.max_life * 2.0
	assert_true(HitFeedback.is_overkill(chaser, far_too_much), "a sluagh comes apart")
	chaser.made_of = &"person"
	assert_false(HitFeedback.is_overkill(chaser, far_too_much), "a person does not")


func test_the_flash_is_drawn_under_the_red_circles() -> void:
	await _open(60)
	var paint := show.impact.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	assert_true(paint.render_priority < 0, "the rings start at 0")


## The red circle alone is half a warning: an oar that goes up beside the struck one must
## be seen too.
func test_the_flash_does_not_hide_the_enemy_next_door() -> void:
	await _open(60)
	var struck := stage.spawn(CHASER, Vector3(0, 0, -1.4)) as MeleeChaser
	var beside := stage.spawn(CHASER, Vector3(1.5, 0, -1.4)) as MeleeChaser
	await stage.ticks(2)
	var usual: float = t["weights"]["heavy"]["impact_m"]
	var half: float = usual * t["impact"]["windup_share"]
	for case: Array in [[1.5, half, "near"], [usual + 1.0, usual, "out of its reach"]]:
		beside.global_position.x = case[0]
		beside.brain.state = ChaserBrain.State.WINDUP
		struck.brain.state = ChaserBrain.State.CHASE
		show.impact.clear()
		show.impact._next = 0
		show.show_hit(_hit(struck, {}))
		await stage.ticks(1)
		assert_almost_eq(show.impact.metres_of[0], case[1], 0.01, case[2])


func test_only_a_heavy_blow_kicks_and_the_camera_comes_back() -> void:
	await _open(120)
	var dummy := stage.spawn(DUMMY, Vector3(0, 0, -1.4))
	await stage.ticks(2)
	show.show_hit(_hit(dummy, {"weight": &"medium"}))
	await stage.ticks(1)
	assert_eq(show.kick.offset(), Vector2.ZERO)
	for i in 3:
		show.kick.push(Vector3.RIGHT, 6.0, 0.12)
	assert_almost_eq(show.kick.offset().length(), 8.0, 0.001, "however many come at once")
	await stage.get_tree().process_frame
	await stage.get_tree().process_frame
	assert_true(stage.camera.h_offset < 0.0, "the picture jumps right, along the blow")
	await stage.seconds(0.3)
	assert_eq(Vector2(stage.camera.h_offset, stage.camera.v_offset), Vector2.ZERO)


## A long fight must not run out of numbers, or keep pieces alive between blows.
func test_numbers_and_pieces_come_from_a_fixed_pool() -> void:
	await _open(120)
	var dummy := stage.spawn(DUMMY, Vector3(0, 0, -1.4))
	await stage.ticks(2)
	var nodes := stage.get_tree().get_node_count()
	for i in 40:
		show.show_hit(_hit(dummy, {}))
	await stage.ticks(1)
	assert_eq(stage.get_tree().get_node_count(), nodes, "a hit makes no node")
	assert_eq(show.numbers.shown().size(), int(t["number"]["pool"]))
	assert_true(show.spray.started <= t["limits"]["particles_max"], "%d" % show.spray.started)
	await stage.seconds(0.8)
	assert_true(show.numbers.shown().is_empty())
	assert_eq(show.spray.multimesh.visible_instance_count, 0, "nothing left to draw")


func test_every_mob_names_a_material_with_a_colour() -> void:
	for path: String in DirAccess.get_files_at("res://scenes/world/mobs"):
		var mob := (load("res://scenes/world/mobs/" + path) as PackedScene).instantiate()
		if mob.is_in_group(&"mobs"):
			assert_true(mob.get(&"made_of") != null, path)
			assert_true(t["materials"].has(String(mob.get(&"made_of"))), path)
		mob.free()
	for key: String in t["materials"]:
		for part: String in ["spray", "chips"]:
			var named: String = t["materials"][key][part]
			assert_true(named == "" or t["colors"].has(named), "%s has no colour" % named)


func _open(hz: int) -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	show = stage.player.get_node(^"Feedback") as HitFeedback


## Mobs in the axe's reach, side by side in front of him.
func _ring_of(path: String, count: int) -> Array[Node3D]:
	var mobs: Array[Node3D] = []
	for i in count:
		var angle := deg_to_rad(120.0 * (float(i) / (count - 1) - 0.5))
		mobs.append(stage.spawn(path, Vector3.FORWARD.rotated(Vector3.UP, angle) * 2.2))
	return mobs


func _hit(mob: Node3D, more: Dictionary) -> Dictionary:
	var hit := {
		"target": mob,
		"damage": 18.0,
		"weight": &"heavy",
		"from": Vector3.ZERO,
		"way": Vector3.FORWARD,
		"position": mob.global_position + Vector3.UP,
		"kill": false,
	}
	hit.merge(more, true)
	return hit


## How white the body is right now.
func _white(mob: Node3D) -> float:
	var body: MeshInstance3D = mob.find_child("Body", true, false)
	var paint := body.material_overlay as StandardMaterial3D
	return paint.albedo_color.a if paint != null else 0.0
