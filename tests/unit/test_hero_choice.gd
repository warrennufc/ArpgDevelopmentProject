extends "res://tests/test_case.gd"
## The choice of hero (#249): man or woman is drawn and heard, and no rule knows of it. The
## same fight is played with both and compared tick by tick, and a body changed in play
## leaves nothing of the old one behind.

const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const RATES: Array[int] = [60, 120]
const BODIES: Array[String] = [HeroKind.MALE, HeroKind.FEMALE]
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const PARTS: Array[String] = [
	"AnimationSoundBridge", "HeroVoice", "StepCompany", "HeroLight", "HeroAnimator", "BladeTrail"
]
const ON_SKELETON: Array[String] = [
	"HitReactions", "HeldAxe", "JointHelpers", "ClothRig", "WornGear"
]
## Two fights are the same when they differ by less than this, in metres and m/s.
const SAME := 0.0005

var stage: CombatStage


func after_each() -> void:
	SandboxControls.choose_body(HeroKind.MALE)
	await CombatStage.close(stage)
	stage = null


func test_a_fight_goes_the_same_for_both_on_every_tick() -> void:
	for hz in RATES:
		for data in SandboxControls.DODGES:
			var his := await _fight(HeroKind.MALE, hz, data)
			var hers := await _fight(HeroKind.FEMALE, hz, data)
			var label := "%s at %d Hz" % [data.kind, hz]
			assert_eq(hers["body"], his["body"], label + ": capsule and layers")
			assert_eq(hers["events"], his["events"], label + ": what happened on which tick")
			var events: Array[String] = ["swing", "contact", "hit", "dodge", "hurt"]
			if data.kind != &"leap":  # which only takes the edge off a blow
				events.append("safe")
			for event in events:
				var happened: Array = his["events"].filter(
					func(line: String) -> bool: return line.begins_with(event)
				)
				var least := 2 if event == "hurt" else 1  # the chaser's, and the last one
				assert_true(happened.size() >= least, "%s: no %s to compare" % [label, event])
			assert_eq(_first_difference(his["ticks"], hers["ticks"]), "", label)


func test_both_reach_exactly_as_far() -> void:
	for body in BODIES:
		await _open(body, 120)
		var player := stage.player
		var dummy := stage.spawn(DUMMY, Vector3(0, 0, -3))
		stage.aim_at(Vector3(0, 0, -3))
		await stage.settle()
		var reach := player.attack.data.attack_range
		var radius := MeleeAim.radius_of(dummy)
		for off: float in [-0.01, 0.01]:
			dummy.global_position = (
				player.global_position + Vector3.FORWARD * (reach + radius + off)
			)
			var struck: Array[Dictionary] = []
			var note := func(event: Dictionary) -> void: struck.append(event)
			player.attack.hit_landed.connect(note)
			await stage.tap(&"attack_primary")
			await stage.seconds(player.attack.data.total_time() + 0.05)
			player.attack.hit_landed.disconnect(note)
			assert_eq(struck.size(), 1 if off < 0.0 else 0, "%s, %.2f m off" % [body, off])


func test_each_body_has_its_own_clips_voice_settings_and_hits() -> void:
	for body in BODIES:
		await _open(body, 60)
		_check_figure(body, "spawned %s" % body)
		for data in SandboxControls.DODGES:
			var player := stage.player
			player.dodge_data = data
			player.dodge.reset()
			assert_true(player.start_dodge(Vector3.FORWARD, 1.0 / 60.0), body)
			var clip := player.dodge.clips[0]
			assert_eq(
				clip, HeroModel.library(body).clip(clip.name), "%s's own %s" % [body, clip.name]
			)
			assert_eq(player.model.animator.dodge.clip.animation, clip.animation)
			await stage.seconds(1.0)


## Against the files themselves: a wrong line in HeroKind would fool every other test here.
func test_her_moves_are_those_of_her_own_files() -> void:
	const FILES := "res://assets/animation/%s_%s.glb"
	for who: Array in [[HeroKind.MALE, "hero"], [HeroKind.FEMALE, "shieldmaiden"]]:
		for file: Array in [["dodges", &"dash"], ["locomotion", &"run_fast"], ["axe", &"axe_cut"]]:
			var made := ClipLibrary.open(FILES % [who[1], file[0]]).clip(file[1])
			var played := HeroModel.library(who[0]).clip(file[1])
			for part in 5:
				var at := made.length * part / 5.0
				var track: int = made.tracks["Hips:position"]
				var hips := made.animation.position_track_interpolate(track, at)
				track = played.tracks["Hips:position"]
				var shown := played.animation.position_track_interpolate(track, at)
				assert_almost_eq(shown, hips, 0.001, "%s's %s" % [who[1], file[1]])
	assert_eq(HeroKind.of(HeroKind.FEMALE)["voice"], &"woman")
	assert_true("shieldmaiden" in HeroKind.of(HeroKind.FEMALE)["model"])


func test_changing_her_in_play_leaves_one_figure_and_no_orphans() -> void:
	await _open(HeroKind.MALE, 60)
	var model := stage.player.model
	_wear_all(model.gear)
	await _frames(3)
	var nodes := _count(model)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for body: String in ["female", "male", "female", "male"]:
		SandboxControls.choose_body(body)
		await _frames(3)
		_check_figure(body, "changed to %s" % body)
	assert_eq(_count(model), nodes, "nodes under the model")
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans, "orphans")


func test_a_change_mid_run_goes_on_in_the_same_step() -> void:
	for hz in RATES:
		await _open(HeroKind.MALE, hz)
		var model := stage.player.model
		Input.action_press(&"move_up")
		await stage.seconds(0.8)
		for swap in 6:
			await _change_by_hand(model, _other(model.body), "swap %d at %d Hz" % [swap, hz])
			await stage.seconds(0.11)
		Input.action_release(&"move_up")


func test_a_change_mid_dodge_ends_where_and_when_it_would_have() -> void:
	for data in SandboxControls.DODGES:
		var ends := []
		for swaps: bool in [false, true]:
			await _open(HeroKind.MALE, 120)
			var player := stage.player
			player.dodge_data = data
			var from := player.global_position
			assert_true(player.start_dodge(Vector3.LEFT, 1.0 / 120.0))
			await stage.ticks(20)
			if swaps:
				SandboxControls.choose_body(HeroKind.FEMALE)
				player.model._process(0.001)
				assert_eq(player.model.body, HeroKind.FEMALE)
				assert_eq(player.model.animator.state, HeroAnimator.State.DODGING, "she dodges on")
				var clip := player.model.animator.dodge.clip
				assert_eq(clip, HeroModel.library("female").clip(clip.name), "in her own clip")
				var due := player.dodge.drawn_seconds(Engine.get_physics_interpolation_fraction())
				assert_almost_eq(player.model.animator.dodge.seconds, due, 0.001, "same moment")
			while player.dodge.is_running():
				await stage.ticks(1)
			ends.append([player.dodge.tick, player.global_position - from])
		assert_eq(ends[1][0], ends[0][0], "%s: tick control returns" % data.kind)
		assert_almost_eq(ends[1][1], ends[0][1], SAME, "%s: metres" % data.kind)


func test_a_change_mid_swing_goes_on_with_the_blow() -> void:
	await _open(HeroKind.MALE, 120)
	var player := stage.player
	var ticks := [0, -1]
	player.attack.swing.contact.connect(func(_aim: Vector3) -> void: ticks[1] = ticks[0])
	stage.tap(&"attack_primary")
	await stage.seconds(0.12)
	var was := player.model.animator.swing
	SandboxControls.choose_body(HeroKind.FEMALE)
	player.model._process(0.001)
	var now := player.model.animator.swing
	assert_true(now != null and now != was, "she swings on")
	assert_eq(now.clip, HeroModel.library("female").clip(PlayerAttack.CLIP), "in her own clip")
	assert_true(now.seconds >= was.seconds and now.seconds < was.seconds + 0.05, "same moment")
	for i in 120:
		ticks[0] += 1
		await stage.ticks(1)
		if ticks[1] >= 0:
			break
	assert_true(ticks[1] > 0, "and the blow lands")


func test_a_change_keeps_a_stagger_a_death_and_the_light() -> void:
	await _open(HeroKind.MALE, 60)
	var player := stage.player
	player.model.light.set_process(false)
	player.model.light._shine(1.7)
	for blow: Array in [[1.0, &"stagger"], [10000.0, &"death"]]:
		player.take_hit(blow[0], player.global_position + Vector3.FORWARD, true)
		await stage.seconds(0.2)
		var was := player.model.reactions
		assert_eq(was.current_kind(), blow[1])
		var clip := was._clip
		var next := _other(player.model.body)
		var moment := was._time
		SandboxControls.choose_body(next)
		player.model._process(0.001)
		var now := player.model.reactions
		assert_true(now != was, "a new one")
		assert_eq([now._clip, now.current_kind()], [clip, blow[1]])
		assert_true(moment > 0.05 and now._time == moment, "at the same moment")
		for material in player.model.light._materials:
			assert_eq(material.get_shader_parameter(HeroLight.PARAMETER), 1.7)
		if blow[1] == &"stagger":
			await stage.seconds(1.5)
			assert_eq(now.current_kind(), &"", "the stagger ends")
	assert_true(player.vitals.is_down())


func test_armour_is_cut_for_the_body_and_follows_a_change() -> void:
	await _open(HeroKind.MALE, 60)
	var model := stage.player.model
	_wear_all(model.gear)
	for body: String in ["female", "male"]:
		SandboxControls.choose_body(body)
		await _frames(2)
		for place: String in ["head", "chest", "boots"]:
			assert_true(model.gear.is_wearing(Wardrobe.SLOTS[place]), "%s: %s" % [body, place])
		var cut: String = HeroKind.of(body)["gear"]
		var pieces := 0
		for mesh: MeshInstance3D in model.skeleton.find_children(
			"*", "MeshInstance3D", true, false
		):
			if "/gear/" in mesh.mesh.resource_path:
				pieces += 1
				assert_true(cut in mesh.mesh.resource_path, "%s wears %s" % [body, mesh.mesh])
				assert_eq(mesh.get_node(mesh.skeleton), model.skeleton)
		assert_true(pieces >= 3, "%s: only %d pieces" % [body, pieces])
		assert_eq(model.light.lift_per_strength, HeroLight.LIFT_IN_MAIL, "lit as in mail")


func test_a_piece_without_a_model_for_her_leaves_rags() -> void:
	await _open(HeroKind.FEMALE, 60)
	var gear := stage.player.model.gear
	Wardrobe.put(gear, "chest", "riveted_hauberk")
	assert_true(gear.is_wearing(WornGear.Slot.CHEST))
	Wardrobe.put(gear, "chest", "never_made")
	assert_false(gear.is_wearing(WornGear.Slot.CHEST), "rags, not the last piece")
	assert_eq(HeroKind.gear("female", "never_made"), "")
	var his: PackedScene = load(HeroKind.gear("male", "riveted_hauberk"))
	assert_false(WornGear.fits(his, stage.player.model.skeleton), "his never goes on her")


func test_the_choice_goes_with_the_hero_to_the_next_zone_and_the_test_key_makes_it() -> void:
	await _open(HeroKind.MALE, 60)
	var keys := SandboxControls.new()
	stage.add_child(keys)
	var event := InputEventKey.new()
	event.keycode = KEY_9
	event.pressed = true
	keys._unhandled_key_input(event)
	await _frames(2)
	assert_eq(stage.player.model.body, HeroKind.FEMALE)
	stage.player.dodge_data = SandboxControls.DODGES[2]
	await _frames(2)
	assert_eq(stage.player.model.body, HeroKind.FEMALE, "another dodge is no other person")
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, WASD, 60)
	assert_eq(stage.player.model.body, HeroKind.FEMALE, "in the next zone")


## Half a run, a swing at a post, a dodge, a chaser's blows and a heavy blow taken standing.
func _fight(body: String, hz: int, data: DodgeData) -> Dictionary:
	await _open(body, hz)
	var player := stage.player
	player.dodge_data = data
	var dummy := stage.spawn(DUMMY, Vector3(-3, 0, -3))  # up is up on the screen
	stage.aim_at(Vector3(-50, 0, -50))
	await stage.settle()
	# Every tick below is its own number, whatever the machine did before.
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	var seen := {"events": [], "ticks": []}
	var shape := player.get_node(^"CollisionShape3D") as CollisionShape3D
	var capsule := shape.shape as CapsuleShape3D
	seen["body"] = [
		capsule.radius,
		capsule.height,
		shape.transform,
		player.collision_layer,
		player.collision_mask,
		MeleeAim.radius_of(player)
	]
	var tick := [0]
	var note := func(what: String) -> void: seen["events"].append("%s %d" % [what, tick[0]])
	player.attack.swing.started.connect(func(_aim: Vector3) -> void: note.call("swing"))
	player.attack.swing.contact.connect(func(_aim: Vector3) -> void: note.call("contact"))
	player.attack.hit_landed.connect(func(e: Dictionary) -> void: note.call("hit %s" % e["damage"]))
	player.vitals.hurt.connect(
		func(cost: float, _from: Vector3) -> void: note.call("hurt %s" % cost)
	)
	var chaser: Node3D
	var safe := false
	for i in int(4.6 * hz):
		tick[0] = i
		_keys_at(float(i) / hz, 1.0 / hz)
		if i == int(0.9 * hz):
			chaser = stage.spawn(CHASER, player.global_position + Vector3(2.5, 0, 0))
		if i == int(4.0 * hz):
			chaser.free()
			player.take_hit(5.0, player.global_position + Vector3.RIGHT, true)
		await stage.ticks(1)
		if player.dodge.is_running() and player.dodge.tick == 1:
			note.call("dodge")
		if player.dodge.is_invulnerable() != safe:
			safe = not safe
			note.call("safe" if safe else "open")
		var at := [
			player.global_position, player.velocity, player.health.life, dummy.global_position
		]
		at.append(chaser.global_position if is_instance_valid(chaser) else Vector3.ZERO)
		seen["ticks"].append(at)
	return seen


func _keys_at(t: float, step: float) -> void:
	_hold(&"move_up", t < 0.5 or (t >= 2.4 and t < 2.7))
	_hold(&"move_right", t >= 2.4 and t < 2.7)
	_hold(&"attack_primary", t >= 0.6 and t < 0.6 + step * 1.5)
	_hold(&"dodge", t >= 2.6 and t < 2.6 + step * 1.5)


func _hold(action: StringName, down: bool) -> void:
	if down and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not down and Input.is_action_pressed(action):
		Input.action_release(action)


func _first_difference(his: Array, hers: Array) -> String:
	for i in maxi(his.size(), hers.size()):
		if i >= his.size() or i >= hers.size():
			return "one fight is longer"
		for k in his[i].size():
			var off: Variant = hers[i][k] - his[i][k]
			if (off.length() if off is Vector3 else absf(off)) > SAME:
				return "tick %d, entry %d: his %s, hers %s" % [i, k, his[i][k], hers[i][k]]
	return ""


## Changes the body on one drawn frame and looks at what that frame did to the run.
func _change_by_hand(model: HeroModel, to: String, label: String) -> void:
	await tree.process_frame
	var old := model.animator
	var root := model.global_position
	var phase := old.phase
	var feet := old.feet.map(
		func(foot: HeroFoot) -> Array: return [foot.mode, foot.position, foot.step_progress]
	)
	var yaw := old.hips_yaw
	model.set_process(false)
	model._become(to)
	SandboxControls.choose_body(to)
	var now := model.animator
	assert_eq(now.state, HeroAnimator.State.MOVING, label)
	var off := absf(wrapf(now.phase - phase, -0.5, 0.5))
	assert_true(off < 0.02, "%s: %.3f of a stride off" % [label, off])
	assert_true(absf(wrapf(now.hips_yaw - yaw, -PI, PI)) < 0.1, label + ": hips turn")
	assert_almost_eq(model.global_position, root, 0.0001, label + ": place")
	for side in 2:
		if feet[side][0] == HeroFoot.Mode.PLANTED and now.feet[side].mode == feet[side][0]:
			var slip: float = now.feet[side].position.distance_to(feet[side][1])
			assert_true(slip < 0.25, "%s: a planted foot jumps %.2f m" % [label, slip])
	model.set_process(true)


func _check_figure(body: String, label: String) -> void:
	var model := stage.player.model
	var kind := HeroKind.of(body)
	assert_eq(model.body, body, label)
	assert_eq(model.find_children("*", "Skeleton3D", true, false).size(), 1, label)
	for part in PARTS:
		assert_eq(_of_class(model, part), 1, "%s: %s" % [label, part])
	for part in ON_SKELETON:
		assert_eq(_of_class(model.skeleton, part), 1, "%s: %s" % [label, part])
	var hair := model.skeleton.find_bone("Hair1") >= 0
	assert_eq(hair, body == HeroKind.FEMALE, label + ": whose skeleton")
	assert_eq(model.voice.voice, kind["voice"], label)
	assert_eq(model.bridge.skeleton, model.skeleton, label)
	assert_eq(model.animator.settings.resource_path, kind["settings"], label)
	assert_eq(model.animator._library, HeroModel.library(body), label)
	assert_eq(model.reactions.clip_scene.resource_path, HeroKind.clips(body, "hits"), label)
	assert_eq(model.animator.foot_planted.get_connections().size(), 1, label)
	assert_eq(model.reactions.marker_reached.get_connections().size(), 1, label)
	assert_eq(model.gear.changed.get_connections().size(), 1, label)
	assert_eq(model.voice.cried.get_connections().size(), 1, label)


func _open(body: String, hz: int) -> void:
	await CombatStage.close(stage)
	SandboxControls.choose_body(body)
	stage = CombatStage.create(tree, WASD, hz)
	stage.aim_at(Vector3(0, 0, -8))
	await stage.settle()


func _other(body: String) -> String:
	return BODIES[1 - BODIES.find(body)]


func _wear_all(gear: WornGear) -> void:
	Wardrobe.put(gear, "head", "riveted_coif")
	Wardrobe.put(gear, "chest", "riveted_hauberk")
	Wardrobe.put(gear, "boots", "riveted_greaves")


func _frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func _count(node: Node) -> int:
	return node.find_children("*", "", true, false).size()


func _of_class(node: Node, part: String) -> int:
	var found := 0
	for child in node.get_children():
		var script := child.get_script() as Script
		if script != null and script.get_global_name() == part:
			found += 1
	return found
